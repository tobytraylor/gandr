#!/usr/bin/env python3
"""B099 server-only record constructor boundary proof."""
from pathlib import Path
import json
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / "scripts/gsxc"
SUPPORT = ROOT / "examples/server_functions/capabilities.goose"

def compile_project(root, app, functions, server, out):
    env = dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT), GANDR_REPO_ROOT=str(ROOT))
    return subprocess.run([
        str(COMPILER), str(app), "--async-view", "--functions", str(functions),
        "--server-functions", str(server), "--support", str(SUPPORT),
        "--namespace", "private_record_constructor_test", "--diagnostics", "json", "--out", str(out),
    ], cwd=ROOT, env=env, text=True, capture_output=True)

with tempfile.TemporaryDirectory(prefix="gandr-private-record-constructor-", dir=ROOT / "build") as raw:
    root = Path(raw)
    (root / "public").mkdir()
    (root / "secret").mkdir()
    (root / "public" / "public.goose").write_text(
        "namespace public;\nenum Mode { cold, warm }\nstruct Profile { count:i64, label:u8[..16] }\n"
    )
    (root / "secret" / "secret.goose").write_text(
        "namespace secret;\nenum Mode { cold, warm }\nstruct Profile { count:i64, label:u8[..16] }\nfn hidden(value:i64)->i64{return value+9000;}\n"
    )
    (root / "Server.gsx").write_text(
        'import secret from "./secret";\nserver async fn public(value:i64)->i64{return secret::hidden(value);}\n'
    )
    (root / "Functions.gsx").write_text(
        'import public from "./public";\nasync fn load(value:i64)->i64{let mode=public::Mode.cold;return public(value);}\n'
    )
    out = root / "public-out"
    app = root / "PublicApp.gsx"
    app.write_text(
        'import public from "./public";\nfn App(){signal result=load(1);let mode=public::Mode.warm;let shown=public::Profile{count:1,label:"public"};return <p>{result}{shown.count}</p>; }\n'
    )
    accepted = compile_project(root, app, root / "Functions.gsx", root / "Server.gsx", out)
    assert accepted.returncode == 0, accepted.stdout + accepted.stderr
    COMPILER = ROOT / "build/gsxc"
    browser_check = subprocess.run(
        [str(ROOT / "scripts/goose"), "check", str(out / "client.goose")],
        cwd=ROOT, text=True, capture_output=True,
    )
    assert browser_check.returncode == 0, browser_check.stdout + browser_check.stderr
    before = {p.relative_to(out): p.read_bytes() for p in out.rglob("*") if p.is_file()}
    assert before and "client.goose" in {p.name for p in out.iterdir()}

    private_field = root / "PrivateField.gsx"
    private_field.write_text(
        'import public from "./public";\n'
        'struct PrivateRecord { mode: secret::Mode }\n'
        'fn App(){signal result=load(1);let shown=public::Profile{count:1,label:"public"};return <p>{result}{shown.count}</p>; }\n'
    )
    private_field_result = compile_project(root, private_field, root / "Functions.gsx", root / "Server.gsx", out)
    assert private_field_result.returncode != 0 and not private_field_result.stderr, private_field_result.stdout + private_field_result.stderr
    private_field_diagnostic = json.loads(private_field_result.stdout)
    message = private_field_diagnostic["message"].lower()
    assert "private" in message and "enum" in message and ("field" in message or "component" in message), private_field_diagnostic
    assert private_field_diagnostic["location"]["file"] == str(private_field), private_field_diagnostic
    assert {p.relative_to(out): p.read_bytes() for p in out.rglob("*") if p.is_file()} == before

    def rejected_without_changes(document, expected, token, error_file=None):
        rejected = compile_project(root, document, root / "Functions.gsx", root / "Server.gsx", out)
        assert rejected.returncode != 0 and not rejected.stderr, rejected.stdout + rejected.stderr
        diagnostic = json.loads(rejected.stdout)
        assert expected in diagnostic["message"], diagnostic
        assert "shared functions input" in diagnostic["message"], diagnostic
        error_file = error_file or document
        assert diagnostic["location"]["file"] == str(error_file), diagnostic
        line = error_file.read_text().splitlines()[diagnostic["location"]["line"] - 1]
        assert diagnostic["location"]["column"] == line.index(token) + 1, diagnostic
        assert {p.relative_to(out): p.read_bytes() for p in out.rglob("*") if p.is_file()} == before

    for name, expression, expected, token in (
        ("PrivateRecord", 'secret::Profile{count:1,label:"private"}', "cannot construct a private server record", "Profile"),
        ("PrivateEnum", "secret::Mode.cold", "cannot read a private server enum", "secret"),
    ):
        private_app = root / (name + ".gsx")
        private_app.write_text('fn App(){signal result=load(1);let hidden=' + expression + ';return <p>{result}</p>;}\n')
        rejected_without_changes(private_app, expected, token)

    shared = root / "Functions.gsx"
    shared_before = shared.read_bytes()
    shared.write_text('import public from "./public";\nasync fn load(value:i64)->i64{let mode=secret::Mode.cold;return public(value);}\n')
    rejected_without_changes(app, "client/shared functions cannot read a private server enum", "secret", shared)
    shared.write_bytes(shared_before)

    # The private server implementation itself may construct its imported
    # record; the boundary is specifically component/shared browser code.
    server_private = root / "ServerPrivate.gsx"
    server_private.write_text(
        'import secret from "./secret";\nserver async fn public(value:i64)->i64{let mode=secret::Mode.warm;let p=secret::Profile{count:value,label:"server"};return p.count;}\n'
    )
    server_ok = compile_project(root, app, root / "Functions.gsx", server_private, root / "server-private-out")
    assert server_ok.returncode == 0, server_ok.stdout + server_ok.stderr

print("PASS public record constructor and server-private constructor boundary")
