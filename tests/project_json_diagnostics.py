#!/usr/bin/env python3
"""Project-root JSON checking preserves compiler records and checks native code."""
from pathlib import Path
import hashlib
import json
import os
import shlex
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_JSON_CHECK_OUT", ROOT / "build/project-json-diagnostics")).resolve()
OUT.mkdir(parents=True, exist_ok=True)
SDK = Path(os.environ["GANDR_JSON_CHECK_SDK"]).resolve() if os.environ.get("GANDR_JSON_CHECK_SDK") else None
CLI = Path(os.environ.get("GANDR_JSON_CHECK_CLI", SDK / "gandr" if SDK else ROOT / "scripts/gandr")).resolve()
BIN = SDK / "bin/gandr" if SDK else ROOT / "build/gandr"
BASE = SDK / "framework" if SDK else ROOT
GOOSE = SDK / "toolchains/goose/goose" if SDK else ROOT / ".tools/goose-v2026.6-linux-x64/goose"
STDLIB = SDK / "toolchains/goose/stdlib" if SDK else ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"

with tempfile.TemporaryDirectory(prefix="projects-", dir=OUT) as raw:
    work = Path(raw)
    project = work / "app 'quoted' $()"
    created = subprocess.run([str(CLI), "new", str(project)], cwd=ROOT, capture_output=True, text=True, timeout=120)
    assert created.returncode == 0, created.stdout + created.stderr
    public_command = [str(CLI), "check", "--diagnostics", "json"]
    if SDK is None:
        public_command = ["bash", "-x", *public_command]
    public = subprocess.run(public_command, cwd=project,
                            capture_output=True, text=True, timeout=120)
    assert public.returncode == 0 and not public.stdout, public.stdout + public.stderr
    if SDK is None:
        (OUT / "contributor-check.trace").write_text(public.stderr)
        assert f"{ROOT}/scripts/gsxc --help" in public.stderr
        for tool in ("gsroutes", "gsitebuild", "gmodulecheck"):
            assert f"{ROOT}/scripts/{tool} --help" not in public.stderr, tool
    sentinel = project / "build/gandr/retained-artifact"
    sentinel.write_text("keep existing output\n")
    app = project / "src/App.gsx"
    helper = project / "src/helpers/math.goose"
    original_app = app.read_bytes()
    original_helper = helper.read_bytes()
    environment = dict(os.environ, GANDR_PROJECT_ROOT=str(project), GANDR_REPO_ROOT=str(BASE),
                       GOOSE_HOME=str(work / "goose-home"),
                       GANDR_GSXC=str(SDK / "bin/gsxc" if SDK else ROOT / "build/gsxc"),
                       GANDR_GOOSE=str(GOOSE), GANDR_NATIVE_STDLIB=str(STDLIB),
                       GANDR_BROWSER_BINDINGS=str(BASE / "bindings/generated" if SDK else ROOT / "build/browser-bindings"),
                       GANDR_CHECK_DIAGNOSTICS="json")

    def check():
        command = [str(CLI), "check", "--diagnostics", "json"] if SDK else [str(BIN), "check"]
        return subprocess.run(command, cwd=project, env=environment,
                              capture_output=True, text=True, timeout=60)

    messages = {
        "component-prop": "component prop type does not match its declaration: Card.active expects bool, received i64",
        "member-write": "direct member writes are not supported in event handlers; for record state use update(source) { draft => ... } on its writable owner where supported; props and derived values are read-only",
        "value-call": "prop seed is a value, not a signal getter",
        "record-initializer": "record field initializer type mismatch: Profile.active expects bool, received i64",
        "unary-type": "! requires bool, received i64",
    }
    records = {}
    for name, text, code in [
        ("called-signal", 'fn App() { signal count=0; return <p>{count()}</p>; }', "GANDR-R001"),
        ("unknown-component", 'fn App() { return <Missing />; }', "GSX001"),
        ("helper-type", 'import math from "./helpers"; fn App() { return <p>{math::double(true)}</p>; }', "GANDR-M023"),
        ("component-prop", 'fn Card(active:bool) { return <p>{active}</p>; } fn App() { return <Card active={1}/>; }', None),
        ("member-write", 'struct Profile { count:i64 } fn App() { signal profile=Profile { count:1 }; return <button onClick={() => profile.count = 2}>Edit</button>; }', None),
        ("value-call", 'fn Child(seed:i64) { return <p>{seed()}</p>; } fn App() { return <Child seed={1}/>; }', None),
        ("record-initializer", 'struct Profile { active:bool } fn App() { signal profile=Profile { active:1 }; return <p>{profile.active}</p>; }', None),
        ("unary-type", 'fn App() { return <p>{!1}</p>; }', None),
    ]:
        app.write_text(text)
        result = check()
        assert result.returncode == 1, result.stdout + result.stderr
        record = json.loads(result.stdout)
        assert record["format"] == 1 and record["severity"] == "error" and record["code"] == code, record
        assert record["location"]["file"] == str(app), record
        assert record["excerpt"]["text"] == text, record
        if code is not None:
            assert record["help"]["path"] == f"docs/diagnostics/{code}.md", record
        else:
            assert record["message"] == messages[name], record
        assert app.read_text() == text and sentinel.read_text() == "keep existing output\n"
        records[name] = record

    # Goose helper-body checking still runs after valid GSX generation.
    app.write_bytes(original_app)
    helper.write_text("namespace math; fn double(value:i64)->i64 { return missing_name; }\n")
    native = check()
    assert native.returncode == 1, native.stdout + native.stderr
    native_record = json.loads(native.stdout)
    assert "generated Goose check failed" in native_record["message"] and "missing_name" in native_record["message"], native_record
    assert native_record["code"] is None
    assert native_record["location"] == {
        "file": str(helper), "line": 1, "column": 1,
        "columnUnit": "unicode-codepoint",
    }, native_record
    assert "does not provide a token column" in native_record["hint"], native_record
    assert native_record["excerpt"] == {
        "text": "namespace math; fn double(value:i64)->i64 { return missing_name; }",
        "caretColumn": 1, "columnUnit": "unicode-codepoint",
    }, native_record
    assert sentinel.read_text() == "keep existing output\n"
    records["native-helper"] = native_record
    helper.write_bytes(original_helper)
    fixed = check()
    assert fixed.returncode == 0 and not fixed.stdout, fixed.stdout + fixed.stderr

    build_definition = project / "build.goose"
    original_build = build_definition.read_bytes()
    for name, replacement, needle in [
        ("configuration-compile", "missing_configuration_symbol;", "missing_configuration_symbol"),
        ("configuration-run", "assert(false);", "goose runtime error: assert failed"),
    ]:
        text = original_build.decode().replace("fn main() {", "fn main() { " + replacement)
        assert text.encode() != original_build
        build_definition.write_text(text)
        failed_configuration = check()
        (OUT / (name + ".stdout")).write_text(failed_configuration.stdout)
        (OUT / (name + ".stderr")).write_text(failed_configuration.stderr)
        assert failed_configuration.returncode == 1, failed_configuration.stdout + failed_configuration.stderr
        configuration_record = json.loads(failed_configuration.stdout)
        assert needle in configuration_record["message"], configuration_record
        assert configuration_record["location"] is None and configuration_record["code"] is None
        assert sentinel.read_text() == "keep existing output\n"
        records[name] = configuration_record
        build_definition.write_bytes(original_build)
    assert check().returncode == 0

    # A bounded native excerpt must not split a UTF-8 character and corrupt
    # the enclosing JSON. The stub forwards real configuration compilation.
    long_log = work / "long-native.log"
    long_log.write_text("x" + "🪿" * 5000)
    noisy_goose = work / "noisy-goose"
    noisy_goose.write_text("#!/bin/sh\nif [ \"$1\" = check ]; then cat " + shlex.quote(str(long_log)) +
                           " >&2; exit 1; fi\nexec " + shlex.quote(str(GOOSE)) + " \"$@\"\n")
    noisy_goose.chmod(0o755)
    bounded = subprocess.run([str(BIN), "check"], cwd=project,
                             env=dict(environment, GANDR_GOOSE=str(noisy_goose)), capture_output=True, timeout=60)
    (OUT / "bounded-native.stdout").write_bytes(bounded.stdout)
    (OUT / "bounded-native.stderr").write_bytes(bounded.stderr)
    assert bounded.returncode == 1
    bounded_record = json.loads(bounded.stdout)
    assert bounded_record["message"].endswith("[truncated]"), (bounded_record, bounded.stderr.decode(errors="replace"))
    assert "\ufffd" not in bounded_record["message"]
    records["bounded-native-log"] = {"validUtf8Json": True, "truncated": True,
                                      "messageBytes": len(bounded_record["message"].encode())}

    text = subprocess.run([str(BIN), "check"], cwd=project,
                          env=dict(environment, GANDR_CHECK_DIAGNOSTICS="text"),
                          capture_output=True, text=True, timeout=60)
    assert text.returncode == 0 and "Gandr project is valid" in text.stdout, text.stdout + text.stderr

    site = work / "site 'quoted' $()"
    (site / "routes").mkdir(parents=True)
    shutil.copyfile(BASE / "templates/filesystem-site/build.goose", site / "build.goose")
    shared = site / "components.gsx"
    shared.write_text('fn SharedNote() { return <p>Shared</p>; }\n')
    (site / "routes/index.gsx").write_text('fn Page() { return <SharedNote />; }\n')
    (site / "routes/about.gsx").write_text('fn Page() { signal count=0; return <button onClick={() => count++}>{count}</button>; }\n')
    site_environment = environment | {
        "GANDR_PROJECT_ROOT": str(site),
        "GANDR_SITE_BUILD": str(SDK / "bin/site-build" if SDK else ROOT / "scripts/gsitebuild"),
        "GANDR_GSROUTES": str(SDK / "bin/gsroutes" if SDK else ROOT / "scripts/gsroutes"),
    }

    def check_site(public=False):
        return subprocess.run([str(CLI), "check", "--diagnostics", "json"] if public else [str(BIN), "check"],
                              cwd=site, env=site_environment, capture_output=True, text=True, timeout=120)

    site_control = check_site(public=True)
    assert site_control.returncode == 0 and not site_control.stdout, site_control.stdout + site_control.stderr
    retained = site / "build/gandr/retained-artifact"
    retained.write_text("keep published site\n")
    before = {str(p.relative_to(site / "build/gandr")): p.read_bytes()
              for p in (site / "build/gandr").rglob("*") if p.is_file()}
    invalid_shared = 'fn SharedNote() { signal value=0; return <p>{value()}</p>; }\n'
    shared.write_text(invalid_shared)
    site_error = check_site()
    assert site_error.returncode == 1, site_error.stdout + site_error.stderr
    site_record = json.loads(site_error.stdout)
    assert site_record["code"] == "GANDR-R001" and site_record["location"]["file"] == str(shared), site_record
    assert site_record["excerpt"]["text"] == invalid_shared.strip(), site_record
    assert site_record["help"]["path"] == "docs/diagnostics/GANDR-R001.md", site_record
    records["site-shared-source"] = site_record
    (site / "helpers").mkdir()
    (site / "helpers/math.goose").write_text('namespace math; fn double(value:i64)->i64 { return missing_site_name; }\n')
    shared.write_text('import math from "./helpers"; fn SharedNote() { return <p>{math::double(2)}</p>; }\n')
    site_native = check_site()
    assert site_native.returncode == 1, site_native.stdout + site_native.stderr
    native_record = json.loads(site_native.stdout)
    assert "missing_site_name" in native_record["message"], native_record
    assert native_record["location"] == {
        "file": str(site / "helpers/math.goose"), "line": 1, "column": 1,
        "columnUnit": "unicode-codepoint",
    }, native_record
    records["site-native-helper"] = native_record
    assert before == {str(p.relative_to(site / "build/gandr")): p.read_bytes()
                      for p in (site / "build/gandr").rglob("*") if p.is_file()}, "site check changed published artifacts"
    for arguments in [("check", "--diagnostics", "yaml"), ("build", "--diagnostics", "json"),
                      ("check", "--diagnostics", "json", "--diagnostics", "text")]:
        invalid = subprocess.run([str(BIN), "--parse-cli", *arguments], cwd=project, capture_output=True)
        assert invalid.returncode == 2, (arguments, invalid.stderr)

(OUT / "diagnostics.json").write_text(json.dumps(records, indent=2) + "\n")
print("PASS project-root JSON diagnostics, quiet success, native validation and retained output")
