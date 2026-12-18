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


def compile_case(name, source, server="examples/actions/Server.gsx"):
    entry = OUT / (name + ".gsx")
    target = OUT / name
    entry.write_text(source)
    command = [str(ROOT / "scripts/gsxc"), str(entry), "--root", "App",
               "--actions", "--functions", str(FUNCTIONS),
               "--server-functions", str(ROOT / server),
               "--support", str(CAPABILITY), "--namespace", "action_cli_model",
               "--out", str(target)]
    result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True)
    (OUT / (name + ".log")).write_text(result.stdout + result.stderr)
    return result, target


def reject(name, source, diagnostic, server="examples/actions/Server.gsx"):
    target = OUT / name
    target.mkdir(parents=True, exist_ok=True)
    sentinel = target / "sentinel"
    sentinel.write_text("preserve this output")
    result, _ = compile_case(name, source, server)
    assert result.returncode != 0, (name, result.stdout, result.stderr)
    assert diagnostic in result.stderr, (name, result.stderr)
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
        "argument type does not match"))
    checks.append(reject(
        "mismatched-result",
        BASE.replace("signal response = 0;", "signal response = false;"),
        "result type must match"))
    checks.append(reject(
        "orphan-pending",
        BASE.replace("<form onSubmit={() => response = savePreferences(name, plan, contact)}>", "<form>")
            .replace("<button type=\"submit\" disabled={isPending(response)}>Save</button>", "<button type=\"submit\">Save</button><p>{isPending(response)}</p>"),
        "no server-action submit handler"))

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
