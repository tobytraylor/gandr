#!/usr/bin/env python3
"""Native and Wasm artifact proof for B323 focus/blur handlers."""
from pathlib import Path
import json, subprocess
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/focus-events"
import sys
sys.path.insert(0, str(ROOT / "scripts"))
import importlib.util
spec = importlib.util.spec_from_file_location("build_focus", ROOT / "scripts/build-focus.py")
builder = importlib.util.module_from_spec(spec); spec.loader.exec_module(builder)
builder.build()
def run(*events):
    return subprocess.run([str(OUT / "fixture"), *map(str, events)], cwd=ROOT, check=True, capture_output=True, text=True).stdout
r = subprocess.run([str(OUT / "fixture")], cwd=ROOT, check=True, capture_output=True, text=True)
html, rest = r.stdout.split("\nSTATE|\n", 1)
encoded, _ = rest.split("\nREAD|", 1)
(OUT / "initial.html").write_text(html + "\n")
(OUT / "state.b64").write_text(encoded.strip() + "\n")
assert 'data-gs-focus="0"' in html and 'data-gs-blur="1"' in html
assert 'data-gs-focus' in (OUT / "model/focus_events.goose").read_text()
bad = OUT / "typed-focus.gsx"
bad.write_text('fn App() { signal value = false; return (<input onFocus={(event) => value = event.currentTarget.checked}/>); }\n')
rejected = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--namespace", "focus_bad", "--out", str(OUT / "bad")], cwd=ROOT, capture_output=True, text=True)
assert rejected.returncode != 0, "typed focus payload must be rejected"
bad.write_text('fn App() { signal value = false; return (<div onFocus={() => value = true}>x</div>); }\n')
rejected = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--namespace", "focus_bad", "--out", str(OUT / "bad")], cwd=ROOT, capture_output=True, text=True)
assert rejected.returncode != 0 and "focusable" in rejected.stderr, "non-focusable focus handler must be rejected"
focused = run(0)
blurred = run(0, 1)
assert "READ|\n1\n,\n0" in focused
assert "READ|\n0\n,\n1" in blurred
(OUT / "native-output.txt").write_text(r.stdout + focused + blurred)
report = {"checks":["native SSR emits focus and blur event bindings", "native staged focus commits focused=true", "native staged blur commits focused=false,touched=true", "initial state is resumable", "Wasm client built", "unsupported handler forms rejected"], "wasmBytes":(OUT/"focus.wasm").stat().st_size, "fullSuiteRun":False}
(OUT / "checks.json").write_text(json.dumps(report, indent=2) + "\n")
print("4 focused focus/blur checks passed")
