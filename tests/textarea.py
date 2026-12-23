#!/usr/bin/env python3
"""Build the canonical controlled textarea native/Wasm fixture."""
from pathlib import Path
import subprocess
import re

ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/textarea-check';OUT.mkdir(parents=True,exist_ok=True)
subprocess.run([str(ROOT/'scripts/gsxc'),str(ROOT/'examples/reactivity/TextArea.gsx'),'--out',str(OUT),'--root','App','--namespace','textarea_model'],cwd=ROOT,check=True)
harness=OUT/'fixture.goose'
harness.write_text('''import std;
import os;
import textarea_model;
fn main(){let a=args();var s:textarea_model::State[1]=[textarea_model::initial()];for i in a.len {if i<3 {continue;}let event,ok=parse_int(a[i]);assert(ok);textarea_model::apply(s[0],event as i32);}assert(textarea_model::valid(s[0]));var h:u8[>..]=[];textarea_model::html(h,s[0]);assert(write_file(a[1],to_bytes(s)));assert(write_file(a[2],h));}
''')
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'fixture'),str(harness)],cwd=ROOT,check=True)
subprocess.run([str(OUT/'fixture'),str(OUT/'state.bin'),str(OUT/'initial.html')],cwd=ROOT,check=True)
html=(OUT/'initial.html').read_text();match=re.search(r'(<textarea\b[^>]*>)(.*?)</textarea>',html,re.S);assert match
opening,body=match.groups();assert 'value=' not in opening and body=='\nFirst line\nSecond π &lt;&amp;&gt;'
assert 'Reset text' in html and 'Reset\n東京' not in html
subprocess.run([str(OUT/'fixture'),str(OUT/'reset-state.bin'),str(OUT/'reset.html'),'1'],cwd=ROOT,check=True)
reset=(OUT/'reset.html').read_text();reset_match=re.search(r'(<textarea\b[^>]*>)(.*?)</textarea>',reset,re.S);assert reset_match and reset_match.group(2)=='\nReset\n東京 &amp; &lt;&gt;'
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64';subprocess.run([str(tool/'bin/goosew'),str(OUT/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(OUT/'app.wasm')],cwd=ROOT,check=True);assert (OUT/'app.wasm').read_bytes()[:4]==b'\0asm'
print('textarea native/Wasm build checks passed')
