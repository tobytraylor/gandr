#!/usr/bin/env python3
"""Actual native/Wasm renderer parity for merged literals and dynamic barriers."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--baseline', type=Path, help='Optional preserved pre-change generated model directory')
a = p.parse_args()
OUT = ROOT / 'build/static-html-dec17/current'
OUT.mkdir(parents=True, exist_ok=True)
subprocess.run([str(ROOT/'scripts/gsxc'), str(ROOT/'tests/fixtures/static-html/App.gsx'), '--namespace', 'static_html_model', '--out', str(OUT)], cwd=ROOT, check=True)
code = '''import std; import static_html_model; namespace m=static_html_model;
fn show(s:const m::State&) {
    var html:u8[>..]=[];m::html(html,s);print(html);
    let state:m::State[1]=[s];var hex:u8[>..]=[];
    for b in bytes_of(state) {hex.push("0123456789abcdef"[b >> 4]);hex.push("0123456789abcdef"[b & 15]);}print(hex);
}
fn main(){var s=m::initial();show(s);m::apply(s,0);show(s);m::apply(s,1);show(s);m::apply(s,0);show(s);}
'''
def native(folder):
    (folder/'coalesce_conformance.goose').write_text(code)
    subprocess.run([str(ROOT/'scripts/goose'), 'build', '--debug', '-o', str(folder/'coalesce_conformance'), str(folder/'coalesce_conformance.goose')], cwd=ROOT, check=True)
    result = subprocess.check_output([str(folder/'coalesce_conformance')], cwd=ROOT)
    (folder/'coalesce.stdout').write_bytes(result)
    return result
result = native(OUT)
lines = result.decode().splitlines()
assert len(lines)==8, lines
for i in range(0,8,2):
    html=lines[i]
    assert 'title="a&amp;b"' in html and '>world</strong> café</p>' in html
    assert '>left<strong' in html and '>panel</strong>right</aside>' in html
    assert ' disabled' in html if i>0 else ' disabled' not in html
    assert 'active ' in html if i>0 else 'active ' not in html
assert '>1</span>' in lines[0] and '>2</span>' in lines[2] and '>3</span>' in lines[6]
assert '>true</span>' in lines[0] and '>false</span>' in lines[4]
source=(OUT/'static_html_model.goose').read_text()
assert 'Hello <strong' in source and '</strong> café</p><p' in source, 'static children must share a literal'
assert 'format(out, s.v0)' in source, 'dynamic value must remain a distinct operation'
if a.baseline:
    baseline=a.baseline.resolve()
    assert native(baseline)==result, 'pre/post HTML or state bytes differ'
    assert (baseline/'manifest.json').read_bytes()==(OUT/'manifest.json').read_bytes(), 'manifest/ABI changed'
    assert (baseline/'client.goose').read_bytes()==(OUT/'client.goose').read_bytes(), 'client ABI changed'
wasm=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(wasm/'bin/goosew'), str(OUT/'coalesce_conformance.goose'), '--stdlib', str(wasm/'stdlib-web'), '-O2', '--wasm-max-pages', '256', '-o', str(OUT/'coalesce.wasm')], cwd=ROOT, check=True)
subprocess.run(['node', str(ROOT/'tests/static_html.mjs')], cwd=ROOT, check=True)
report={'native':True,'wasm':True,'fourStateRenders':True,'baselineCompared':bool(a.baseline),'sourceSha256':hashlib.sha256((ROOT/'tests/fixtures/static-html/App.gsx').read_bytes()).hexdigest(),'compilerInputs':{str(p.relative_to(ROOT)):hashlib.sha256(p.read_bytes()).hexdigest() for p in (ROOT/'packages/compiler/lower.goose',ROOT/'packages/compiler/emit.goose')},'fullSuiteRun':False}
(OUT/'checks.json').write_text(json.dumps(report,indent=2)+'\n')
print('PASS merged static HTML: dynamic/class/attribute/component boundaries, native/Wasm HTML and state bytes')
