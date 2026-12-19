"""Focused B271 native/Wasm build proof for row-owned checkbox events."""
from pathlib import Path
import subprocess

ROOT=Path(__file__).resolve().parents[1]
out=ROOT/'build/keyed_checkbox'
subprocess.run([str(ROOT/'scripts/gsxc'),str(ROOT/'examples/reactivity/examples/KeyedCheckbox.gsx'),'--out',str(out),'--namespace','keyed_checkbox_model'],cwd=ROOT,check=True)
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool/'bin/goosew'),str(out/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(out/'client.wasm')],cwd=ROOT,check=True)
fixture=out/'conformance.goose'
fixture.write_text('''import std;
import os;
import keyed_checkbox_model;
fn main(){var s=keyed_checkbox_model::initial();let g=keyed_checkbox_model::group_generation(s,0,0);var q=keyed_checkbox_model::Writes{};keyed_checkbox_model::stage(s,q,3,g,1,[],false,keyed_checkbox_model::commit);keyed_checkbox_model::commit(s,q);assert(keyed_checkbox_model::read(s,2)==1);keyed_checkbox_model::apply(s,1);var stale=keyed_checkbox_model::Writes{};assert(keyed_checkbox_model::stage(s,stale,3,g,0,[],false,keyed_checkbox_model::commit)==0);keyed_checkbox_model::apply(s,2);keyed_checkbox_model::apply(s,0);assert(keyed_checkbox_model::group_key(s,0,0)==2&&keyed_checkbox_model::group_key(s,0,1)==1&&keyed_checkbox_model::read(s,4)==1);print("PASS keyed checkbox state follows key across reorder and rejects retired generations");}
''')
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(out/'conformance'),str(fixture)],cwd=ROOT,check=True)
result=subprocess.run([str(out/'conformance'),str(out/'initial.bin')],cwd=ROOT,text=True,capture_output=True)
if result.returncode != 0:
    raise RuntimeError(result.stdout + result.stderr)
print(result.stdout,end='')
