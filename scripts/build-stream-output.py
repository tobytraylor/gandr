#!/usr/bin/env python3
"""Build and execute compiler-generated typed output on native and Wasm."""
from pathlib import Path
import argparse
import subprocess
import os
import shutil

ROOT = Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--verify',action='store_true',help='Execute the Wasm fixture with optional Node test tooling')
args=parser.parse_args()
OUT = ROOT / "build" / "stream_output"
OUT.mkdir(parents=True, exist_ok=True)
env = os.environ.copy()
subprocess.run([
    str(ROOT / "scripts/gsxc"), str(ROOT / "examples/streaming/Component.gsx"),
    "--async-view", "--stream-output", "--functions", str(ROOT / "examples/async/Parallel.gsx"),
    "--support", str(ROOT / "examples/streaming/support.goose"),
    "--support-namespace", "stream_model_support",
    "--namespace", "stream_model", "--out", str(OUT),
], cwd=ROOT, check=True, env=env)
artifact = OUT / "stream_model_stream.goose"
text = artifact.read_text()
assert "const NODE_COUNT:i64=" in text
assert "namespace stream_model_stream;" in text
assert "s.v1" in text and "s.v2" in text and "s.v3" in text
assert "active_owner" not in text
conformance = OUT / "conformance.goose"
shutil.copy2(ROOT / "examples/streaming/conformance.goose", conformance)
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(OUT / "conformance"), str(conformance)], cwd=OUT, check=True, env=env)
native = subprocess.run([str(OUT / "conformance")], cwd=OUT, text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True)
assert "PASS generated output stream" in native.stdout, native.stdout
# This standalone fixture holds a returned Stream and temporary owner frames in
# one activation. Like the existing async conformance executable, its arena is
# larger than the deployed page client, which retains the 256-page maximum.
wasm_root=OUT/"conformance-wasm.goose"
wasm_root.write_text(conformance.read_text().replace('from "../../packages/runtime/tasks"',f'from "{ROOT}/packages/runtime/tasks"').replace('from "../../packages/runtime/output"',f'from "{ROOT}/packages/runtime/output"'))
subprocess.run([str(tool / "bin/goosew"), str(wasm_root), "--stdlib", str(tool / "stdlib-web"), "-O2", "--reachable-program", "--wasm-max-pages", "1024", "-o", str(OUT / "conformance.wasm")], cwd=OUT, check=True, env=env)
if args.verify:
    subprocess.run(["node", str(ROOT / "tests/stream_output.mjs")], cwd=ROOT, check=True, env=env)
print(f"Generated stream native execution and Wasm build passed ({artifact}); Wasm execution {'verified' if args.verify else 'available through --verify'}")
