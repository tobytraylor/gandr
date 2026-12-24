#!/usr/bin/env python3
"""Reject unsupported action prefixes before replacing existing output."""
from pathlib import Path
import hashlib
import json
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/dec23-release/B014/prefix-guards"
GEN = OUT / "generated"
OUT.mkdir(parents=True, exist_ok=True)
FUNCTIONS = ROOT / "examples/actions/OptimisticFunctions.gsx"
BASE = """fn App() {
    signal draft = 1;
    signal proposal = 0;
    signal confirmed = 0;
    signal later = 0;
    return (<main>
        <form onSubmit={() => {
            proposal = draft;
            confirmed = saveCount(draft);
        }}><button type="submit">Save</button></form>
        <p>{proposal}</p><p>{confirmed}</p><p>{isPending(confirmed)}</p>
    </main>);
}
"""


def compile_source(name, source, functions=FUNCTIONS):
    path = OUT / (name + ".gsx")
    path.write_text(source)
    command = [str(ROOT / "scripts/gsxc"), str(path), "--actions", "--root", "App",
               "--functions", str(functions), "--server-functions",
               str(ROOT / "examples/actions/OptimisticServer.gsx"), "--support",
               str(ROOT / "examples/actions/OptimisticBackend.goose"),
               "--namespace", "prefix_guard_model", "--diagnostics", "json",
               "--out", str(GEN)]
    result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True)
    (OUT / (name + ".log")).write_text(result.stdout + result.stderr)
    return path, result


def snapshot():
    return {str(p.relative_to(GEN)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in GEN.rglob("*") if p.is_file()}


# Pending reads and queued previews remain valid outside action prefixes.
control = BASE.replace("<p>{proposal}</p>",
    '<button onClick={() => proposal = isPending(confirmed) ? 1 : 0}>Helper</button>'
    '<button onClick={() => proposal = latest(draft)}>Preview</button><p>{proposal}</p>')
_, result = compile_source("valid", control)
assert result.returncode == 0, result.stdout + result.stderr
# Bounded string prefixes are a positive control. Restore the ordinary valid
# output afterward so all rejection cases preserve the same artifact snapshot.
text_control = BASE.replace("signal proposal = 0;", 'signal proposal = "";').replace(
    "proposal = draft;", 'proposal = "proposed";')
_, text_result = compile_source("text-control", text_control)
assert text_result.returncode == 0, text_result.stdout + text_result.stderr
_, result = compile_source("valid", control)
assert result.returncode == 0, result.stdout + result.stderr
# Include a nested prior artifact so preservation cannot silently skip directories.
(GEN / "prior" / "nested").mkdir(parents=True, exist_ok=True)
(GEN / "prior" / "nested" / "keep.bin").write_bytes(b"preserve\x00nested\xff")
before = snapshot()
checks = []


def reject(name, source, message, functions=FUNCTIONS):
    path, result = compile_source(name, source, functions)
    assert result.returncode != 0, name
    diagnostics = json.loads(result.stdout)
    if isinstance(diagnostics, dict):
        diagnostics = diagnostics.get("diagnostics", [diagnostics])
    diagnostic = next(d for d in diagnostics if d.get("message") == message)
    location = diagnostic["location"]
    assert Path(location["file"]).resolve() == path.resolve(), diagnostic
    final_call = source.index("saveCount(draft)")
    expected_line = source[:final_call].count("\n") + 1
    assert location["line"] == expected_line, diagnostic
    expected_column = len(source[:final_call].rsplit("\n", 1)[-1]) + 1
    assert location["column"] == expected_column, diagnostic
    assert snapshot() == before, name
    assert path.read_text() == source, name
    checks.append({"name": name, "message": message, "line": expected_line})


reject("pending-call", BASE.replace("proposal = draft;", "proposal = draft + (isPending(confirmed) ? 1 : 0);"),
       "server-action prefixes may not call helpers or resources")
reject("preview", BASE.replace("proposal = draft;", "proposal = latest(draft);"),
       "server-action prefixes may not use latest()")
record_functions = OUT / "record-functions.gsx"
record_functions.write_text("struct Profile { value: i64 }\n")
record_source = (BASE.replace(
    "signal later = 0;", "signal later = 0;\n    signal profile = Profile { value: 0 };"
).replace("proposal = draft;", "profile = Profile { value: draft };"))
reject("record", record_source,
       "server-action prefixes may assign only i64, bool or bounded string signals",
       record_functions)
reject("result", BASE.replace("proposal = draft;", "confirmed = draft;"),
       "server-action prefixes may not write an action result or pending signal")
reject("later-result", BASE.replace("proposal = draft;", "later = draft;")
       .replace("<p>{proposal}</p>",
                '<form onSubmit={() => later = saveCount(draft)}><button type="submit">Later</button></form><p>{proposal}</p>'),
       "server-action prefixes may not write an action result or pending signal")

(OUT / "checks.json").write_text(json.dumps({
    "checks": checks, "count": len(checks), "outputNamesAndBytesPreserved": True,
    "normalPendingAndPreviewControlsCompile": True, "boundedTextPrefixCompiles": True,
    "fullSuiteRun": False,
}, indent=2) + "\n")
print(f"PASS {len(checks)} action-prefix guards with exact locations and recursive output preservation")
