#!/usr/bin/env python3
"""Native/Wasm proof for bounded keyed records with UTF-8 string fields."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/b220_named_users"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"

subprocess.run([
    str(ROOT / "scripts/gsxc"), str(ROOT / "examples/reactivity/NamedUsers.gsx"),
    "--out", str(OUT), "--namespace", "named_users",
], cwd=ROOT, check=True)

fixture = r'''import std;
import named_users;

fn snapshot(s: const named_users::State&) {
    var out: u8[>..] = [];
    named_users::html(out, s);
    print(out);
}

fn main() {
    var s = named_users::initial();
    assert(named_users::valid(s)); snapshot(s);
    named_users::apply(s, 0); assert(named_users::valid(s)); snapshot(s);
    named_users::apply(s, 1); assert(named_users::valid(s)); snapshot(s);
    named_users::apply(s, 2); assert(named_users::valid(s)); snapshot(s);
}
'''
(OUT / "fixture.goose").write_text(fixture)
native = OUT / "fixture"
wasm = OUT / "fixture.wasm"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(OUT / "fixture.goose")], cwd=ROOT, check=True)
subprocess.run([
    str(TOOL / "bin/goosew"), str(OUT / "fixture.goose"), "--stdlib", str(TOOL / "stdlib-web"),
    "-O2", "--wasm-max-pages", "256", "-o", str(wasm),
], cwd=ROOT, check=True)
native_output = subprocess.run([str(native)], cwd=ROOT, check=True, capture_output=True, text=True).stdout
(OUT / "native-output.txt").write_text(native_output)
print("keyed UTF-8 native/Wasm fixtures built and native oracle captured")
