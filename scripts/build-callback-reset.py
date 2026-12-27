#!/usr/bin/env python3
"""Focused native/Wasm proof for zero-argument component callbacks."""
from pathlib import Path
import argparse, subprocess

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("--output", type=Path, default=ROOT / "build/callback-reset")
args = parser.parse_args()
out = args.output if args.output.is_absolute() else ROOT / args.output
out.mkdir(parents=True, exist_ok=True)
subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/callbacks/ResetButton.gsx"),
                "--out", str(out), "--root", "App", "--namespace", "callback_reset"], cwd=ROOT, check=True)
wrong_argument = out / "wrong-argument.gsx"
wrong_argument.write_text('''fn Child<onReset: fn()>() { return (<button onClick={() => onReset(1)}>Bad</button>); }
fn App() { signal count = 0; fn reset() { count = 0; } return (<Child onReset={reset} />); }
''')
wrong = subprocess.run([str(ROOT / "scripts/gsxc"), str(wrong_argument), "--out", str(out / "wrong-argument"), "--root", "App", "--namespace", "wrong_argument"], cwd=ROOT, capture_output=True, text=True)
assert wrong.returncode != 0 and "callback onReset expects 0 arguments, received 1" in (wrong.stdout + wrong.stderr)
missing_argument = out / "missing-argument.gsx"
missing_argument.write_text('''fn Child<onValue: fn(i64)>() { return (<button onClick={() => onValue()}>Bad</button>); }
fn App() { signal count = 0; fn set(value: i64) { count = value; } return (<Child onValue={set} />); }
''')
missing = subprocess.run([str(ROOT / "scripts/gsxc"), str(missing_argument), "--out", str(out / "missing-argument"), "--root", "App", "--namespace", "missing_argument"], cwd=ROOT, capture_output=True, text=True)
assert missing.returncode != 0 and "callback onValue expects 1 argument, received 0" in (missing.stdout + missing.stderr)
harness = out / "conformance.goose"
state_file = out / "initial.bin"
harness.write_text('''import std;
import os;
import callback_reset;
fn main() {
    var state=callback_reset::initial(); var html:u8[>..]=[];
    let argv=args(); if argv.len>1 { let image:callback_reset::State[1]=[state]; assert(write_file(argv[1],to_bytes(image))); }
    assert(callback_reset::read(state,0)==3);
    assert(callback_reset::apply(state,0)!=0); assert(callback_reset::read(state,0)==4);
    assert(callback_reset::apply(state,1)!=0); assert(callback_reset::read(state,0)==0);
    assert(callback_reset::apply(state,0)!=0); assert(callback_reset::read(state,0)==1);
    assert(callback_reset::apply(state,1)!=0); assert(callback_reset::read(state,0)==0);
    callback_reset::html(html,state); assert(find(html,"Reset")>=0);
    print("PASS zero-argument callback reset and parent increment");
}
''')
native = out / "conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(harness)], cwd=ROOT, check=True)
print(subprocess.check_output([str(native), str(state_file)], cwd=ROOT, text=True), end="")
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
wasm = out / "client.wasm"
subprocess.run([str(tool / "bin/goosew"), str(out / "client.goose"), "--stdlib", str(tool / "stdlib-web"),
                "-O2", "--wasm-max-pages", "256", "-o", str(wasm)], cwd=ROOT, check=True)
assert wasm.read_bytes()[:4] == b"\0asm"
subprocess.run(["node", str(ROOT / "tests/callback_reset.mjs"), str(wasm), str(out / "initial.bin")], cwd=ROOT, check=True)
print("PASS zero-argument callback client Wasm matched native state transitions")
