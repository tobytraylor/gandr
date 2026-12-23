#!/usr/bin/env python3
"""Focused B217 typed fn(string) callback native/Wasm proof."""
from pathlib import Path
import subprocess

ROOT=Path(__file__).resolve().parents[1];COMPILER=ROOT/'scripts/gsxc';OUT=ROOT/'build/string-callbacks';OUT.mkdir(parents=True,exist_ok=True)
source=OUT/'source.gsx';source.write_text((ROOT/'examples/reactivity/StringCallbacks.gsx').read_text())
subprocess.run([str(COMPILER),str(source),'--out',str(OUT/'app')],cwd=ROOT,check=True)
harness=OUT/'app'/'fixture.goose';harness.write_text('''import std;
import os;
import solid_model;
fn render(s:solid_model::State&,p:const u8[:]){var h:u8[>..]=[];solid_model::html(h,s);assert(write_file(p,h));}
fn main(){let a=args();var s=solid_model::initial();var image:solid_model::State[1]=[s];assert(write_file(a[3],to_bytes(image)));render(s,a[1]);solid_model::apply(s,2);render(s,a[2]);solid_model::apply(s,1);render(s,a[4]);solid_model::apply(s,0);render(s,a[5]);}
''')
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'app'/'fixture'),str(harness)],cwd=ROOT,check=True)
paths=[OUT/f'state-{i}.html' for i in range(4)];state=OUT/'app'/'state.bin';subprocess.run([str(OUT/'app'/'fixture'),str(paths[0]),str(paths[1]),str(state),str(paths[2]),str(paths[3])],cwd=ROOT,check=True)
views=[p.read_text() for p in paths]
assert 'one' in views[0] and 'two' in views[0]
assert 'one' in views[1] and 'two' in views[1] and 'updated' not in views[1]
assert 'one' in views[2] and 'updated' in views[2]
assert 'hello' in views[3] and 'updated' in views[3]
client=(OUT/'app'/'client.goose').read_text();assert 'av::display' in client and 'host_text' in client
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64';subprocess.run([str(tool/'bin/goosew'),str(OUT/'app'/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','-o',str(OUT/'app'/'app.wasm')],cwd=ROOT,check=True);assert (OUT/'app'/'app.wasm').stat().st_size>0
print('string callback checks passed')
