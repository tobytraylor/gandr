#!/usr/bin/env python3
"""Build and execute the canonical generated-message GSX example."""
from pathlib import Path
import argparse, os, subprocess

ROOT = Path(__file__).resolve().parents[1]
GSXC = ROOT / "scripts/gsxc"
parser = argparse.ArgumentParser()
parser.add_argument("--output", type=Path, default=ROOT / "build/i18n-gsx")
args = parser.parse_args()
out = args.output if args.output.is_absolute() else ROOT / args.output
out.mkdir(parents=True, exist_ok=True)
subprocess.run(["python3", "extensions/i18n/build.py", "--generate-only"], cwd=ROOT, check=True)
subprocess.run([str(GSXC), str(ROOT / "examples/i18n_gsx/Component.gsx"), "--out", str(out), "--namespace", "i18n_gsx_model"], cwd=ROOT, check=True)
fixture = out / "conformance.goose"
messages_import = os.path.relpath(ROOT / "build/packages/i18n", out)
fixture.write_text('''import std;
import os;
import messages from "''' + messages_import + '''";
import i18n_gsx_model;
namespace model=i18n_gsx_model;
fn main() {
    var state=model::initial(); var html:u8[>..]=[];
    let argv=args(); if argv.len>1 { let image:model::State[1]=[state]; assert(write_file(argv[1],bytes_of(image))); }
    model::html(html,state); assert(find(html,"Hello, Ada!")>=0); assert(find(html,"2 messages")>=0);
    assert(model::apply(state,1)!=0); html.clear(); model::html(html,state); assert(find(html,"¡Hola, Ada!")>=0); assert(find(html,"2 mensajes")>=0);
    assert(model::apply(state,2)!=0); html.clear(); model::html(html,state); assert(find(html,"Exactamente un mensaje")>=0);
    assert(model::apply(state,3)!=0); html.clear(); model::html(html,state); assert(find(html,"2 mensajes")>=0);
    if argv.len>2 { assert(write_file(argv[2],html)); }
    print("PASS generated GSX messages switch locale and update plural count");
}
''')
native = out / "conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, check=True)
state_file=out / "initial.bin"; html_file=out / "initial.html"
native_output = subprocess.check_output([str(native), str(state_file), str(html_file)], cwd=ROOT, text=True)
print(native_output, end="")
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
client_wasm = out / "client.wasm"
subprocess.run([str(tool / "bin/goosew"), str(out / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(client_wasm)], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/gsx_modules.mjs"), str(client_wasm), str(state_file)], cwd=ROOT, check=True)
print("PASS native and Wasm generated-message GSX behavior match")
