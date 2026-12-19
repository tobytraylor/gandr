#!/usr/bin/env python3
"""Focused B216 native/Wasm proof for retained hidden content."""
from pathlib import Path
import subprocess

ROOT=Path(__file__).resolve().parents[1]
COMPILER=ROOT/'scripts/gsxc';OUT=ROOT/'build/hidden-attribute-checks';OUT.mkdir(parents=True,exist_ok=True)
source=OUT/'source.gsx';source.write_text((ROOT/'examples/reactivity/HiddenPanel.gsx').read_text())
subprocess.run([str(COMPILER),str(source),'--out',str(OUT/'app'),'--root','HiddenPanel'],cwd=ROOT,check=True)
harness=OUT/'app'/'fixture.goose'
harness.write_text('''import std;
import os;
import solid_model;
fn render(s: solid_model::State&, path: const u8[:]) { var html:u8[>..]=[]; solid_model::html(html,s); assert(write_file(path,html)); }
fn main() { let a=args(); var s=solid_model::initial(); var image:solid_model::State[1]=[s]; assert(write_file(a[6],bytes_of(image))); render(s,a[1]); solid_model::apply(s,1); render(s,a[2]); solid_model::apply(s,0); render(s,a[3]); solid_model::apply(s,1); render(s,a[4]); solid_model::apply(s,0); render(s,a[5]); }
''')
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'app'/'fixture'),str(harness)],cwd=ROOT,check=True)
paths=[OUT/f'state-{i}.html' for i in range(5)]
state=OUT/'app'/'state.bin';subprocess.run([str(OUT/'app'/'fixture'),*[str(p) for p in paths],str(state)],cwd=ROOT,check=True)
views=[p.read_text() for p in paths]
def count(view, value): return f'data-gs-text="1">{value}</span>' in view
assert ' hidden' not in views[0] and count(views[0],0)
assert ' hidden' not in views[1] and count(views[1],1)
assert ' hidden' in views[2] and count(views[2],1)
assert ' hidden' in views[3] and count(views[3],2)
assert ' hidden' not in views[4] and count(views[4],2)
client=(OUT/'app'/'client.goose').read_text();assert 'host_attribute' in client and '"hidden"' in client
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64';subprocess.run([str(tool/'bin/goosew'),str(OUT/'app'/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','-o',str(OUT/'app'/'app.wasm')],cwd=ROOT,check=True)
assert (OUT/'app'/'app.wasm').stat().st_size>0
for name,code,needle in [('string','fn App(){return(<div hidden="true"/>);}','boolean'),('number','fn App(){signal n=1;return(<div hidden={n}/>);}','boolean')]:
    bad=OUT/f'{name}.gsx';bad.write_text(code);r=subprocess.run([str(COMPILER),str(bad),'--out',str(OUT/name)],capture_output=True,text=True);assert r.returncode==1 and needle in r.stderr
print('hidden attribute checks passed')
