#!/usr/bin/env python3
from pathlib import Path
import subprocess
root=Path(__file__).resolve().parents[1]
out=root/'build/record-effect'; tool=root/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(root/'scripts/gsxc'),'examples/reactivity/RecordEffect.gsx','--namespace','record_effect_model','--out',str(out)],cwd=root,check=True)
(out/'conformance.goose').write_text('''import std; import os;
import record_effect_model;
namespace model=record_effect_model;
fn main(){var s=model::initial();let argv=args();if argv.len>1{var image:model::State[1]=[s];assert(write_file(argv[1],bytes_of(image)));}var q=model::Writes{};assert(model::stage(s,q,0,model::commit)!=0);assert(model::commit(s,q)!=0);print("PASS flat-record effect trigger compares semantic fields and dispatches after commit");}
''')
subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(out/'conformance'),str(out/'conformance.goose')],cwd=root,check=True)
subprocess.run([str(tool/'bin/goosew'),str(out/'conformance.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(out/'conformance.wasm')],cwd=root,check=True)
subprocess.run([str(tool/'bin/goosew'),str(out/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(out/'client.wasm')],cwd=root,check=True)
subprocess.run([str(out/'conformance'),str(out/'state.bin')],cwd=root,check=True)
subprocess.run(['node','tests/record_effect.mjs'],cwd=root,check=True)
