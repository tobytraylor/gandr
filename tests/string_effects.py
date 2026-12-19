#!/usr/bin/env python3
"""Build the focused string-effect native/Wasm/browser fixture."""
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/string-effects"
WASM_TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"

FIXTURE = '''import std;
import os;
import string_effect;
fn main() {
    var state:string_effect::State[1] = [string_effect::initial()];
    assert(string_effect::valid(state[0]));
    assert(write_file("build/string-effects/state.bin", bytes_of(state)));
    var html:u8[>..]=[]; string_effect::html(html,state[0]);
    assert(find(html,"alpha") >= 0);
    print("PASS string-trigger model state and HTML");
}
'''


def main() -> None:
    if OUT.is_symlink():
        raise SystemExit("string-effect output must not be a symlink")
    if OUT.exists():
        shutil.rmtree(OUT)
    OUT.mkdir(parents=True)
    subprocess.run([
        str(ROOT / "scripts/gsxc"), str(ROOT / "examples/reactivity/StringEffects.gsx"),
        "--support", str(ROOT / "examples/reactivity/effect-string-support.goose"),
        "--support-namespace", "effect_string_support", "--namespace", "string_effect",
        "--out", str(OUT),
    ], cwd=ROOT, check=True)
    subprocess.run([
        str(WASM_TOOL / "bin/goosew"), str(OUT / "client.goose"),
        "--stdlib", str(WASM_TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256",
        "-o", str(OUT / "client.wasm"),
    ], cwd=ROOT, check=True)
    fixture = OUT / "fixture.goose"
    fixture.write_text(FIXTURE)
    executable = OUT / "fixture"
    subprocess.run([
        str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib",
        str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(executable),
        str(fixture),
    ], cwd=ROOT, check=True)
    subprocess.run([str(executable)], cwd=ROOT, check=True)
    print("string effects: native model and Wasm client build passed")


if __name__ == "__main__":
    main()
