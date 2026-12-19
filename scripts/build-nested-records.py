#!/usr/bin/env python3
"""Focused native/Wasm proof for default-profile nested records."""
from pathlib import Path
import argparse, subprocess

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("--output", type=Path, default=ROOT / "build/nested-records")
args = parser.parse_args(); out = args.output if args.output.is_absolute() else ROOT / args.output
out.mkdir(parents=True, exist_ok=True)
subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/records/NestedProfile.gsx"), "--out", str(out), "--root", "App", "--namespace", "nested_records"], cwd=ROOT, check=True)
for name, source, marker in [
    ("forward", "struct User { address: Address }\nstruct Address { city: string }\nfn App() { return (<p>x</p>); }\n", "previously declared record"),
    ("self", "struct Node { next: Node }\nfn App() { return (<p>x</p>); }\n", "previously declared record")]:
    bad = out / (name + ".gsx"); bad.write_text(source)
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--out", str(out / (name + "-out")), "--root", "App", "--namespace", "nested_bad"], cwd=ROOT, capture_output=True, text=True)
    assert result.returncode != 0 and marker in (result.stdout + result.stderr)

# Nested leaf paths are now supported by the synchronous draft lowerer. Compile
# and execute the canonical source-backed example rather than retaining the
# former rejection assertion.
nested_source = ROOT / "examples/records/NestedDraft.gsx"
nested_out = out / "nested-draft"
subprocess.run([str(ROOT / "scripts/gsxc"), str(nested_source), "--out", str(nested_out), "--root", "App", "--namespace", "nested_draft"], cwd=ROOT, check=True)
nested_harness = nested_out / "conformance.goose"
nested_harness.write_text('''import std;
import nested_draft;
fn main() {
    var state=nested_draft::initial(); var html:u8[>..]=[];
    nested_draft::html(html,state); assert(find(html,"Denver")>=0); assert(find(html,"false")>=0); assert(find(html,">0<")>=0);
    assert(nested_draft::apply(state,0)!=0); html.clear(); nested_draft::html(html,state);
    assert(find(html,"Boulder")>=0); assert(find(html,"true")>=0); assert(find(html,">1<")>=0);
    print("PASS nested draft leaf-path acceptance and publication");
}
''')
nested_native = nested_out / "conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(nested_native), str(nested_harness)], cwd=ROOT, check=True)
nested_output = subprocess.check_output([str(nested_native)], cwd=ROOT, text=True)
assert "PASS nested draft leaf-path acceptance and publication" in nested_output
print(nested_output, end="")
(out / "nested-draft-native-output.txt").write_text(nested_output)
harness = out / "conformance.goose"
harness.write_text('''import std;
import nested_records;
fn main() {
    var state=nested_records::initial(); var html:u8[>..]=[];
    var bad_bool=nested_records::initial(); bad_bool.v0.address.active=2; assert(!nested_records::valid(bad_bool));
    var bad_text=nested_records::initial(); bad_text.v0.address.city.len=1; bad_text.v0.address.city.bytes[0]=255; assert(!nested_records::valid(bad_text));
    nested_records::html(html,state); assert(find(html,"Denver")>=0);
    assert(nested_records::apply(state,0)!=0); html.clear(); nested_records::html(html,state); assert(find(html,"Boulder")>=0); assert(find(html,"Denver")<0);
    print("PASS nested record readonly read and whole-member replacement");
}
''')
native = out / "conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(harness)], cwd=ROOT, check=True)
native_output = subprocess.check_output([str(native)], cwd=ROOT, text=True)
print(native_output, end="")
(out / "native-output.txt").write_text(native_output)
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"; wasm = out / "client.wasm"
conformance_wasm = out / "conformance.wasm"
subprocess.run([str(tool / "bin/goosew"), str(harness), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(conformance_wasm)], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/stream_reveal.mjs"), str(conformance_wasm)], cwd=ROOT, check=True)
subprocess.run([str(tool / "bin/goosew"), str(out / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(wasm)], cwd=ROOT, check=True)
assert wasm.read_bytes()[:4] == b"\0asm"
print("PASS nested record client Wasm compiled")
