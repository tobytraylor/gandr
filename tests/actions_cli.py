#!/usr/bin/env python3
"""Small B016 compiler diagnostics for the event-triggered action profile.

These checks deliberately cover the normal profile boundary rather than a
large negative-test matrix. They compile into a scratch directory and keep a
sentinel when a rejected source is retried, so a diagnostic cannot publish a
partial replacement.
"""
from pathlib import Path
import json
import os
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/actions-cli"
OUT.mkdir(parents=True, exist_ok=True)
CAPABILITY = ROOT / "examples/actions/Backend.goose"
FUNCTIONS = ROOT / "examples/actions/Functions.gsx"

BASE = '''
fn App() {
    signal name = "Toby";
    signal plan = "pro";
    signal contact = "email";
    signal response = 0;
    return (<form onSubmit={() => response = savePreferences(name, plan, contact)}>
        <button type="submit" disabled={isPending(response)}>Save</button>
        <p>{response}</p>
    </form>);
}
'''


def compile_case(name, source, server="examples/actions/Server.gsx", diagnostics=False):
    entry = OUT / (name + ".gsx")
    target = OUT / name
    entry.write_text(source)
    command = [str(ROOT / "scripts/gsxc"), str(entry), "--root", "App",
               "--actions", "--functions", str(FUNCTIONS),
               "--server-functions", str(ROOT / server),
               "--support", str(CAPABILITY), "--namespace", "action_cli_model",
               "--out", str(target)]
    if diagnostics:
        command.extend(["--diagnostics", "json"])
    result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True)
    (OUT / (name + ".log")).write_text(result.stdout + result.stderr)
    return result, target


def reject(name, source, diagnostic, server="examples/actions/Server.gsx", token=None):
    target = OUT / name
    target.mkdir(parents=True, exist_ok=True)
    sentinel = target / "sentinel"
    sentinel.write_text("preserve this output")
    result, _ = compile_case(name, source, server, diagnostics=token is not None)
    assert result.returncode != 0, (name, result.stdout, result.stderr)
    if token is None:
        assert diagnostic in result.stderr, (name, result.stderr)
    else:
        assert not result.stderr, (name, result.stderr)
        record = json.loads(result.stdout)
        assert record["message"] == diagnostic, (name, record)
        line = source.splitlines()[6]
        assert record["location"]["file"] == str(OUT / (name + ".gsx")), record
        assert record["location"]["line"] == 7 and record["location"]["column"] == line.index(token) + 1, record
        assert record["excerpt"]["text"] == line, record
    assert sentinel.read_text() == "preserve this output", name
    return name


def main():
    checks = []
    result, target = compile_case("valid", BASE)
    assert result.returncode == 0, result.stderr
    manifest = json.loads((target / "manifest.json").read_text())
    assert manifest["format"] == 18 and manifest["profile"] == "actions-v1"
    assert len(manifest.get("actions", [])) == 1
    checks.append("valid event-triggered action compiles with actions-v1 manifest")

    checks.append(reject(
        "reactive-call",
        BASE.replace("signal response = 0;", "signal response = savePreferences(name, plan, contact);"),
        "only be invoked from an event handler assignment"))
    checks.append(reject(
        "mismatched-argument",
        BASE.replace("savePreferences(name, plan, contact)", "savePreferences(1, plan, contact)"),
        "server action argument type does not match its declaration: savePreferences argument 1 expects string, received i64",
        token="1"))
    checks.append(reject(
        "mismatched-result",
        BASE.replace("signal response = 0;", "signal response = false;"),
        "server action result type must match its signal target: response expects bool, received i64",
        token="savePreferences"))
    checks.append(reject(
        "mismatched-arity",
        BASE.replace("savePreferences(name, plan, contact)", "savePreferences(name, plan)"),
        "function argument count does not match its declaration: savePreferences expects 3, received 2",
        token="savePreferences"))
    checks.append(reject(
        "orphan-pending",
        BASE.replace("<form onSubmit={() => response = savePreferences(name, plan, contact)}>", "<form>")
            .replace("<button type=\"submit\" disabled={isPending(response)}>Save</button>", "<button type=\"submit\">Save</button><p>{isPending(response)}</p>"),
        "no server-action submit handler"))

    literal_zero = BASE.replace("savePreferences(name, plan, contact)", "1 / 0")
    zero_target = OUT / "literal-zero"
    zero_target.mkdir(parents=True, exist_ok=True)
    (zero_target / "sentinel").write_text("preserve this output")
    zero_result, zero_target = compile_case("literal-zero", literal_zero)
    assert zero_result.returncode != 0, zero_result.stderr
    assert "division or remainder by literal zero is not supported" in zero_result.stderr, zero_result.stderr
    zero_line = literal_zero.splitlines()[6]
    zero_column = zero_line.index("1 / 0") + len("1 / ") + 1
    zero_entry = OUT / "literal-zero.gsx"
    assert f"{zero_entry}:{7}:{zero_column}" in zero_result.stderr, zero_result.stderr
    assert (zero_target / "sentinel").read_text() == "preserve this output"
    checks.append("literal-zero action arithmetic is rejected with source location")

    private_server = OUT / "private-read.gsx"
    private_server.write_text('''
extern fn persistPreferences(name: string, plan: string, contact: string) -> i64;
server async fn readPreferences(name: string, plan: string, contact: string) -> i64 {
    return persistPreferences(name, plan, contact);
}
server action fn savePreferences(name: string, plan: string, contact: string) -> i64 {
    return persistPreferences(name, plan, contact);
}
''')
    checks.append(reject(
        "private-capability-from-read",
        BASE,
        "synchronous mutation capabilities may only be called by a server action",
        "build/actions-cli/private-read.gsx"))

    report = {"checks": checks, "count": len(checks), "fullSuiteRun": False,
              "scope": "B016 focused action compiler diagnostics", "scratch": str(OUT)}
    (OUT / "checks.json").write_text(json.dumps(report, indent=2) + "\n")
    print(len(checks), "action compiler checks passed")


if __name__ == "__main__":
    main()
