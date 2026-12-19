#!/usr/bin/env python3
from pathlib import Path
import subprocess
root=Path(__file__).resolve().parents[1]
out=root/'build/enum-callback'
tool=root/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(root/'scripts/gsxc'),'examples/components/EnumCallback.gsx','--namespace','enum_callback','--out',str(out)],cwd=root,check=True)
(out/'conformance.goose').write_text('''import std;
import messages from "../../build/packages/i18n";
import enum_callback;
namespace model=enum_callback;
fn main(){var s=model::initial();let dirty=model::apply(s,0);assert(dirty==1);var html:u8[>..]=[];model::html(html,s);assert(find(html,"Hola")>=0);print("PASS imported enum callback preserves exact enum identity");}
''')
subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(out/'conformance'),str(out/'conformance.goose')],cwd=root,check=True)
subprocess.run([str(tool/'bin/goosew'),str(out/'conformance.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(out/'conformance.wasm')],cwd=root,check=True)
subprocess.run([str(out/'conformance')],cwd=root,check=True)
subprocess.run(['node','tests/enum_callback.mjs'],cwd=root,check=True)
subprocess.run(['python3','tests/enum_callback.py'],cwd=root,check=True)
