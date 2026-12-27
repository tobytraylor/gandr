#!/usr/bin/env python3
"""Keep private server imports out of generated async browser closures."""
from pathlib import Path
import os
import json
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / "scripts" / "gsxc"
FIXTURE = ROOT / "tests" / "fixtures" / "async-imports" / "privacy"
SUPPORT = ROOT / "examples" / "server_functions" / "capabilities.goose"
ENV = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(FIXTURE)}


def compile_case(functions: Path, out: Path, source: Path = FIXTURE / "App.gsx", server: Path = FIXTURE / "Server.gsx", diagnostics: bool = False) -> subprocess.CompletedProcess[str]:
    command = [
            str(COMPILER), str(source), "--async-view",
            "--functions", str(functions), "--server-functions", str(server),
            "--support", str(SUPPORT), "--namespace", "privacy_model", "--out", str(out),
        ]
    if diagnostics: command += ["--diagnostics", "json"]
    return subprocess.run(command, cwd=ROOT, env=ENV, text=True, capture_output=True)


with tempfile.TemporaryDirectory(prefix="gandr-async-import-privacy-") as raw:
    tree = Path(raw)
    good = tree / "good"
    result = compile_case(FIXTURE / "Functions.gsx", good)
    assert result.returncode == 0, result.stderr
    COMPILER = ROOT / "build/gsxc"

    browser_files = (
        good / "privacy_model_browser.goose",
        good / "privacy_model_browser_tasks.goose",
        good / "client.goose",
    )
    for artifact in browser_files:
        text = artifact.read_text()
        assert "secret" not in text and "hidden" not in text, artifact

    # The generated native owner executes the server-only helper synchronously;
    # this is a native task-program proof, not a browser/Wasm execution claim.
    check = good / "native_check.goose"
    check.write_text(
        """import std;
import privacy_model_owner from \"__OUT__\";
import async_tasks from \"__TASKS__\";
import secret from \"__FIXTURE__\";

namespace q = async_tasks;
fn main() {
    var owner = privacy_model_owner::begin();
    assert(owner.has_view);
    assert(owner.published.v1 == 9007);
    print(\"PASS native public server helper result 9007\");
}
""".replace("__OUT__", str(good)).replace("__TASKS__", str(ROOT / "packages/runtime/tasks"))
        .replace("__FIXTURE__", str(FIXTURE))
    )
    binary = tree / "native_check"
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(check)], cwd=ROOT, env=ENV, check=True)
    native = subprocess.run([str(binary)], cwd=ROOT, env=ENV, text=True, capture_output=True, check=True)
    assert "PASS native public server helper result 9007" in native.stdout

    # A shared function may not import/call the private server helper directly.
    bad = compile_case(FIXTURE / "SharedDirect.gsx", tree / "bad")
    assert bad.returncode != 0
    assert "private server helper imports" in bad.stderr, bad.stderr

    # The privacy guard must also reject a shared body that relies on the
    # server preload implicitly; it must not resolve that name by parse order.
    implicit = compile_case(FIXTURE / "SharedImplicit.gsx", tree / "implicit")
    assert implicit.returncode != 0
    assert "private server helper imports" in implicit.stderr, implicit.stderr

    component = compile_case(FIXTURE / "Functions.gsx", tree / "component", FIXTURE / "ComponentImplicit.gsx")
    assert component.returncode != 0
    assert "component expressions cannot reference private server helper imports" in component.stderr, component.stderr

    # Inline server enums use the same privacy boundary as imported ones.
    inline_server = tree / "InlineServer.gsx"
    inline_server.write_text("enum Secret { hidden }\nserver async fn public(value:i64)->i64 { let mode:Secret=Secret.hidden; return value; }\n")
    inline_functions = tree / "InlineFunctions.gsx"
    inline_functions.write_text("enum PublicMode { off, on }\nasync fn load(value:i64)->i64 { let mode=PublicMode.on; return public(value); }\n")
    inline_good = tree / "inline-good"
    control = compile_case(inline_functions, inline_good, FIXTURE / "App.gsx", inline_server, diagnostics=True)
    assert control.returncode == 0, control.stdout + control.stderr
    before_inline = {str(p.relative_to(inline_good)): p.read_bytes() for p in inline_good.rglob("*") if p.is_file()}
    # The untyped initializer resolves after both inputs parse, reaching the
    # actual read guard instead of an earlier unknown type-annotation error.
    inline_functions.write_text("async fn load(value:i64)->i64 { let mode=Secret.hidden; return value; }\n")
    inline = compile_case(inline_functions, inline_good, FIXTURE / "App.gsx", inline_server, diagnostics=True)
    assert inline.returncode == 1 and not inline.stderr, inline.stdout + inline.stderr
    record = json.loads(inline.stdout)
    assert "client/shared functions cannot read a private server enum" in record["message"], record
    assert record["location"]["file"] == str(inline_functions), record
    assert {str(p.relative_to(inline_good)): p.read_bytes() for p in inline_good.rglob("*") if p.is_file()} == before_inline

    # Unknown-call feedback must not disclose private server-only declarations.
    private_server = tree / "PrivateServer.gsx"
    private_server.write_text("async fn hidden(value:i64) -> i64 { return value; }\nserver async fn public(value:i64) -> i64 { return value; }\n")
    unknown_functions = tree / "UnknownFunctions.gsx"
    unknown_functions.write_text("async fn load(value:i64) -> i64 { return missing(value); }\n")
    before_unknown = {str(p.relative_to(good)): p.read_bytes() for p in good.rglob("*") if p.is_file()}
    unknown = compile_case(unknown_functions, good, FIXTURE / "App.gsx", private_server, diagnostics=True)
    assert unknown.returncode == 1 and not unknown.stderr, unknown.stdout + unknown.stderr
    record = json.loads(unknown.stdout)
    assert record["message"] == "unknown async-profile function" and record["code"] is None, record
    assert {str(p.relative_to(good)): p.read_bytes() for p in good.rglob("*") if p.is_file()} == before_unknown
    assert record["hint"] == "declared callable functions: public", record
    assert "hidden" not in record["hint"] and "secret" not in record["hint"] and "load" not in record["hint"], record

print("PASS async imported-helper privacy: native public helper, browser exclusion, shared/component-call rejection")
