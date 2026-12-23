#!/usr/bin/env python3
"""B008 bool cleanup payload native/Wasm build and lifecycle fixture."""
from pathlib import Path
import shutil, subprocess
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/effect-bool-cleanup"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
if OUT.exists(): shutil.rmtree(OUT)
OUT.mkdir(parents=True)
subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/reactivity/EffectBoolCleanup.gsx"), "--support", str(ROOT / "examples/reactivity/effect-bool-support.goose"), "--support-namespace", "bool_effect_support", "--namespace", "bool_effect_cleanup", "--out", str(OUT)], cwd=ROOT, check=True)
fixture = OUT / "conformance.goose"
fixture.write_text('''import std;\nimport os;\nimport bool_effect_cleanup;\nfn main() { var state:bool_effect_cleanup::State[1] = [bool_effect_cleanup::initial()]; assert(bool_effect_cleanup::valid(state[0])); assert(write_file("build/effect-bool-cleanup/state.bin", to_bytes(state))); print("PASS bool cleanup SSR remains inert"); }\n''')
native = OUT / "conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(native), str(fixture)], cwd=ROOT, check=True)
assert "PASS bool cleanup SSR remains inert" in subprocess.check_output([str(native)], cwd=ROOT, text=True)
wasm = OUT / "client.wasm"
subprocess.run([str(TOOL / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(wasm)], cwd=ROOT, check=True)
print("B008 bool cleanup native/Wasm build passed")
subprocess.run(["node", str(ROOT / "tests/effect_bool_cleanup.mjs")], cwd=ROOT, check=True)
