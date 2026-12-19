#!/usr/bin/env python3
"""Focused native/Wasm proof for bounded indexed flat-record draft edits."""
from pathlib import Path
import argparse, subprocess

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(); parser.add_argument("--output", type=Path, default=ROOT / "build/indexed-draft")
args = parser.parse_args(); out = args.output if args.output.is_absolute() else ROOT / args.output; out.mkdir(parents=True, exist_ok=True)
no_for = out / "no-for.gsx"; no_for.write_text('''struct User { id: i64, active: bool }
fn App() { signal selected=0; signal users=[User { id: 1, active: true }]; return (<button onClick={() => update(users) { draft => draft[selected].active = false; }}>x</button>); }
''')
no_for_out = out / "no-for-out"
subprocess.run([str(ROOT / "scripts/gsxc"), str(no_for), "--out", str(no_for_out), "--root", "App", "--namespace", "no_for"], cwd=ROOT, check=True)
assert (no_for_out / "no_for.goose").read_text().count("fn valid_draft_1") == 1
subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/stores/IndexedDraft.gsx"), "--out", str(out), "--root", "App", "--namespace", "indexed_draft"], cwd=ROOT, check=True)
harness = out / "conformance.goose"
harness.write_text('''import std;
import indexed_draft;
fn main() {
    var state=indexed_draft::initial(); var html:u8[>..]=[];
    indexed_draft::html(html,state); assert(find(html,"Ada")>=0); assert(find(html,"Grace")>=0); assert(state.v1.items[0].active == 1 && state.v1.items[1].active == 1);
    assert(indexed_draft::apply(state,2)!=0); html.clear(); indexed_draft::html(html,state); assert(state.v1.items[0].active == 0 && state.v1.items[1].active == 1);
    assert(indexed_draft::apply(state,1)!=0); assert(indexed_draft::apply(state,3)!=0); html.clear(); indexed_draft::html(html,state); assert(state.v1.items[0].active == 0 && state.v1.items[1].active == 0);
    print("PASS indexed flat-record draft edits preserve keyed rows");
}
''')
native = out / "conformance"; subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(harness)], cwd=ROOT, check=True)
native_output = subprocess.check_output([str(native)], cwd=ROOT, text=True); print(native_output, end=""); (out / "native-output.txt").write_text(native_output)
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"; conformance_wasm = out / "conformance.wasm"
subprocess.run([str(tool / "bin/goosew"), str(harness), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(conformance_wasm)], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/stream_reveal.mjs"), str(conformance_wasm)], cwd=ROOT, check=True)
client_wasm = out / "client.wasm"; subprocess.run([str(tool / "bin/goosew"), str(out / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(client_wasm)], cwd=ROOT, check=True)
assert client_wasm.read_bytes()[:4] == b"\0asm"; print("PASS indexed draft client Wasm compiled")
bad_source = out / "invalid-index.goose"; bad_source.write_text('''import indexed_draft;
fn main() { var state=indexed_draft::initial(); var q=indexed_draft::Writes{}; q.p0=2; q.mask=1; indexed_draft::commit(state,q); indexed_draft::apply(state,2); }
''')
bad_binary = out / "invalid-index"; subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(bad_binary), str(bad_source)], cwd=ROOT, check=True)
bad = subprocess.run([str(bad_binary)], cwd=ROOT, capture_output=True, text=True)
assert bad.returncode != 0; print("PASS invalid indexed draft traps before publication")
