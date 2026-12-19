#!/usr/bin/env python3
"""Focused B218 progress intrinsic checks."""
from pathlib import Path
import subprocess

ROOT=Path(__file__).resolve().parents[1];COMPILER=ROOT/'scripts/gsxc';OUT=ROOT/'build/progress-intrinsic-checks';OUT.mkdir(parents=True,exist_ok=True)
source=OUT/'source.gsx';source.write_text('''fn App() {
    signal amount = 2;
    signal limit = 10;
    return (<main><label>Progress {amount}</label><progress value={amount} max={limit} /><progress /><button onClick={() => { amount++; limit++; }}>Advance</button></main>);
}
''')
subprocess.run([str(COMPILER),str(source),'--out',str(OUT/'app')],cwd=ROOT,check=True)
model=(OUT/'app'/'solid_model.goose').read_text();assert 'progress' in model and 'value=\\"' in model and 'max=\\"' in model
harness=OUT/'app'/'fixture.goose';harness.write_text('''import std;
import os;
import solid_model;
fn render(s:solid_model::State&,p:const u8[:]){var h:u8[>..]=[];solid_model::html(h,s);assert(write_file(p,h));}
fn main(){let a=args();var s=solid_model::initial();render(s,a[1]);solid_model::apply(s,0);render(s,a[2]);}
''')
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'app'/'fixture'),str(harness)],cwd=ROOT,check=True)
initial=OUT/'initial.html';after=OUT/'after.html';subprocess.run([str(OUT/'app'/'fixture'),str(initial),str(after)],cwd=ROOT,check=True)
before=initial.read_text();changed=after.read_text();assert 'value="2" max="10"' in before and 'data-gs-text="0">2' in before
assert 'value="3" max="11"' in changed and 'data-gs-text="0">3' in changed
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64';subprocess.run([str(tool/'bin/goosew'),str(OUT/'app'/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','-o',str(OUT/'app'/'app.wasm')],cwd=ROOT,check=True);assert (OUT/'app'/'app.wasm').stat().st_size>0
def rejected(name,code,needle):
    bad=OUT/(name+'.gsx');bad.write_text(code);r=subprocess.run([str(COMPILER),str(bad),'--out',str(OUT/name)],capture_output=True,text=True);assert r.returncode==1 and needle in r.stderr,(name,r.stderr)
rejected('bool-value','fn App(){signal x=true;return(<progress value={x}/>);}','integer expression')
rejected('bool-max','fn App(){signal x=true;return(<progress max={x}/>);}','integer expression')
print('progress intrinsic checks passed')
