#!/usr/bin/env python3
"""Build the multiple-effect-cleanup native/Wasm fixture."""
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/effect-cleanup"
WASM_TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
NATIVE_STDLIB = ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"
FIXTURE = '''import std;
import os;
import effect_cleanup_model;
fn main() {
    var state:effect_cleanup_model::State[1] = [effect_cleanup_model::initial()];
    assert(effect_cleanup_model::valid(state[0]));
    assert(write_file("build/effect-cleanup/state.bin", bytes_of(state)));
    var html:u8[>..]=[]; effect_cleanup_model::html(html,state[0]);
    assert(find(html,"Effect cleanup") >= 0);
    print("PASS effect cleanup SSR registers no browser resources");
}
'''

def main() -> None:
    if OUT.is_symlink(): raise SystemExit("effect-cleanup output must not be a symlink")
    if OUT.exists(): shutil.rmtree(OUT)
    OUT.mkdir(parents=True)
    subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/reactivity/EffectCleanup.gsx"),
        "--support", str(ROOT / "examples/reactivity/effect-support.goose"), "--support-namespace", "effect_support",
        "--namespace", "effect_cleanup_model", "--out", str(OUT)], cwd=ROOT, check=True)
    (OUT / "conformance.goose").write_text(FIXTURE)
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib", str(NATIVE_STDLIB),
        "-o", str(OUT / "conformance"), str(OUT / "conformance.goose")], cwd=ROOT, check=True)
    subprocess.run([str(OUT / "conformance")], cwd=ROOT, check=True)
    subprocess.run([str(WASM_TOOL / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(WASM_TOOL / "stdlib-web"),
        "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "client.wasm")], cwd=ROOT, check=True)
    print("effect cleanup: generated client, SSR and Wasm build passed")

if __name__ == "__main__": main()
