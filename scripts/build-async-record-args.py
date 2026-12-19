#!/usr/bin/env python3
"""Focused native/Wasm proof for local async flat-record arguments."""
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/async_record_args"
OUT.mkdir(parents=True, exist_ok=True)
subprocess.run([
    str(ROOT / "scripts/gsxc"), str(ROOT / "examples/async_record_args/Component.gsx"),
    "--async-view", "--functions", str(ROOT / "examples/async_record_args/Functions.gsx"),
    "--support", str(ROOT / "examples/async_record_args/support.goose"),
    "--namespace", "async_record_args_model", "--out", str(OUT),
], cwd=ROOT, check=True)
shutil.copy2(ROOT / "examples/async_record_args/conformance.goose", OUT / "conformance.goose")
native = OUT / "conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(OUT / "conformance.goose")], cwd=ROOT, check=True)
observed = subprocess.check_output([str(native)], cwd=ROOT, text=True).strip()
expected = "PASS local async record argument ownership and nested forwarding\nPASS invalid record, text and boolean cells reject without trapping"
assert observed == expected, observed

# Generated modules use the canonical absolute runtime source. Make the
# conformance root use that same declaration so Goose's package identity check
# remains exact for the Wasm proof.
wasm_source = OUT / "conformance-wasm.goose"
source = (OUT / "conformance.goose").read_text()
source = source.replace('import async_tasks from "../../packages/runtime/tasks";', f'import async_tasks from "{ROOT / "packages/runtime/tasks"}";')
wasm_source.write_text(source)
wasm = OUT / "conformance.wasm"
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(wasm_source), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(wasm)], cwd=ROOT, check=True)
assert wasm.read_bytes()[:4] == b"\0asm"
subprocess.run(["node", str(ROOT / "tests/async_record_arguments.mjs")], cwd=ROOT, check=True)
subprocess.run(["python3", str(ROOT / "tests/async_record_arguments.py")], cwd=ROOT, check=True)
print("PASS local async flat-record arguments: native and Wasm execution")
