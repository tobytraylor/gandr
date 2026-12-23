#!/usr/bin/env python3
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/nested-record-effect"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
OUT.mkdir(parents=True, exist_ok=True)
subprocess.run([str(ROOT / "scripts/gsxc"), "examples/reactivity/NestedRecordEffect.gsx", "--namespace", "nested_record_effect_model", "--out", str(OUT)], cwd=ROOT, check=True)
page = (ROOT / "examples/text/page.goose.in").read_text().replace("__MODEL__", "nested_record_effect_model").replace("__SLUG__", "nested-record-effect").replace("Gandr text example", "Gandr nested record effect example")
(OUT / "nested_record_effect_model_page.goose").write_text(page)
(OUT / "conformance.goose").write_text('''import std;
import os;
import nested_record_effect_model;
fn main() {
    let argv=args(); var state=nested_record_effect_model::initial();
    let image:nested_record_effect_model::State[1]=[state]; assert(write_file(argv[1],to_bytes(image)));
    var html:u8[>..]=[]; nested_record_effect_model::html(html,state); assert(find(html,"Denver")>=0); assert(write_file(argv[2],html));
    var writes=nested_record_effect_model::Writes{}; assert(nested_record_effect_model::stage(state,writes,2,nested_record_effect_model::commit)!=0); assert(nested_record_effect_model::commit(state,writes)!=0);
    html.clear(); nested_record_effect_model::html(html,state); assert(find(html,"Denver")>=0); assert(find(html,">1</span>")>=0); assert(nested_record_effect_model::valid(state));
    print("PASS native nested-record effect state transitions");
}
''')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "conformance"), str(OUT / "conformance.goose")], cwd=ROOT, check=True)
native_output = subprocess.check_output([str(OUT / "conformance"), str(OUT / "state.bin"), str(OUT / "initial.html")], cwd=ROOT, text=True)
assert native_output == "PASS native nested-record effect state transitions\n", native_output
(OUT / "native-output.txt").write_text(native_output)
subprocess.run([str(TOOL / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "client.wasm")], cwd=ROOT, check=True)
public = ROOT / "build/public/nested-record-effect.wasm"
public.parent.mkdir(parents=True, exist_ok=True)
shutil.copyfile(OUT / "client.wasm", public)
subprocess.run(["node", "tests/nested_record_effect.mjs"], cwd=ROOT, check=True)
print("PASS nested-record effect native/Wasm builder")
