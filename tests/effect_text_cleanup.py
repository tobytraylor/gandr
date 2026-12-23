#!/usr/bin/env python3
"""B008 owned UTF-8 cleanup argument lifecycle proof."""
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/effect-text-cleanup"
if OUT.exists(): shutil.rmtree(OUT)
OUT.mkdir(parents=True)
subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/reactivity/EffectTextCleanup.gsx"), "--support", str(ROOT / "examples/reactivity/effect-text-support.goose"), "--support-namespace", "text_effect_support", "--namespace", "text_effect_cleanup", "--out", str(OUT)], cwd=ROOT, check=True)
fixture = OUT / "conformance.goose"
fixture.write_text('import std;\nimport os;\nimport text_effect_cleanup;\nfn main() { var state:text_effect_cleanup::State[1] = [text_effect_cleanup::initial()]; assert(text_effect_cleanup::valid(state[0])); assert(write_file("build/effect-text-cleanup/state.bin", to_bytes(state))); print("PASS text cleanup SSR remains inert"); }\n')
native = OUT / "conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(native), str(fixture)], cwd=ROOT, check=True)
native_output = subprocess.check_output([str(native)], cwd=ROOT, text=True)
assert "PASS text cleanup SSR remains inert" in native_output
assert "text subscribe" not in native_output and "text unsubscribe" not in native_output
wasm = OUT / "client.wasm"
subprocess.run([str(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(wasm)], cwd=ROOT, check=True)
print("B008 owned UTF-8 cleanup native SSR and Wasm build passed")
subprocess.run(["node", str(ROOT / "tests/effect_text_cleanup.mjs")], cwd=ROOT, check=True)
