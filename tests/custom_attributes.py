#!/usr/bin/env python3
"""Focused B012 checks for standard data-/aria- attributes."""
from pathlib import Path
import subprocess, json

ROOT=Path(__file__).resolve().parents[1]
COMPILER=ROOT/'scripts/gsxc'
OUT=ROOT/'build/custom-attributes-checks';OUT.mkdir(parents=True,exist_ok=True)

valid='''fn App() {
    signal active = true;
    signal count = 0;
    return (<section aria-describedby="help" data-testid="demo" data-label="<safe & sound>"><button aria-expanded={active} aria-pressed={active} data-state={active ? "active" : "idle"} data-count={count} onClick={() => { active = !active; count++; }}>Toggle</button><p id="help">Help</p></section>);
}
'''
source=OUT/'valid.gsx';source.write_text(valid)
result=subprocess.run([str(COMPILER),str(source),'--out',str(OUT/'valid')],capture_output=True,text=True)
assert result.returncode==0,result.stderr
model=(OUT/'valid'/'solid_model.goose').read_text()
assert 'aria-describedby=\\"help\\"' in model
assert 'data-testid=\\"demo\\"' in model
client=(OUT/'valid'/'client.goose').read_text()
assert 'host_attribute' in client and 'aria-pressed' in client and 'data-count' in client

# Run the generated native model through SSR before and after its real click
# event. This proves the attributes are emitted from state, not just present
# in generated source text.
harness=OUT/'valid'/'fixture.goose'
harness.write_text('''import std;
import os;
import solid_model;
fn render(s: solid_model::State&, path: const u8[:]) { var html:u8[>..]=[]; solid_model::html(html,s); assert(write_file(path,html)); }
fn main() { let argv=args(); var s=solid_model::initial(); render(s,argv[1]); solid_model::apply(s,0); render(s,argv[2]); }
''')
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'valid'/'fixture'),str(harness)],cwd=ROOT,check=True)
initial=OUT/'valid'/'initial.html';after=OUT/'valid'/'after.html'
subprocess.run([str(OUT/'valid'/'fixture'),str(initial),str(after)],cwd=ROOT,check=True)
before=initial.read_text();after_text=after.read_text()
assert 'aria-expanded="true"' in before and 'aria-pressed="true"' in before and 'data-state="active"' in before and 'data-count="0"' in before
assert 'data-label="&lt;safe &amp; sound&gt;"' in before
# Compile the same generated client model for the browser target. The native
# host_attribute assertions above cover the state transition; this confirms
# the Wasm bridge contains the same typed attribute writes.
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool/'bin/goosew'),str(OUT/'valid'/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','-o',str(OUT/'valid'/'app.wasm')],cwd=ROOT,check=True)
assert (OUT/'valid'/'app.wasm').stat().st_size>0
assert 'aria-expanded="false"' in after_text and 'aria-pressed="false"' in after_text and 'data-state="idle"' in after_text and 'data-count="1"' in after_text

def rejected(name,code,needle):
    path=OUT/(name+'.gsx');path.write_text(code)
    result=subprocess.run([str(COMPILER),str(path),'--out',str(OUT/name)],capture_output=True,text=True)
    assert result.returncode==1,(name,result.returncode,result.stderr)
    assert needle in result.stderr,(name,result.stderr)

rejected('reserved','fn App(){return(<div data-gs-node="bad"/>);}','unsupported attribute')
rejected('reserved-mixed-case','fn App(){return(<div data-GS-node="bad"/>);}','unsupported attribute')
rejected('empty','fn App(){return(<div data-="bad"/>);}','expected')
rejected('bad-suffix','fn App(){return(<div aria-foo.bar="bad"/>);}','expected')
print('custom attribute checks passed')
