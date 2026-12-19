#!/usr/bin/env python3
"""Focused exact-context HTML escaping proof (native, Wasm, streaming, syntax)."""
from pathlib import Path
import subprocess

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/html-escape'; OUT.mkdir(parents=True,exist_ok=True)
GSXC=ROOT/'scripts/gsxc'; GOOSE=ROOT/'scripts/goose'; TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(GSXC),str(ROOT/'tests/fixtures/html-escape/App.gsx'),'--out',str(OUT),'--namespace','html_escape_model'],cwd=ROOT,check=True)
(OUT/'conformance.goose').write_text('''import std; import os; import html_escape_model;
fn cases(out:u8[>..]&){
    var empty:u8[>..]=[];html_escape_model::escaped(out,empty);out.push('\\n');
    var special:u8[>..]=[];special.push(0);special.push(13);special.push(10);special.append("<&>");special.push(34);special.push(39);html_escape_model::escaped(out,special);out.push('\\n');
    var dense:u8[>..]=[];for i in 96{dense.append("<&>\\\"");dense.push(39);}html_escape_model::escaped(out,dense);out.push('\\n');
    var long:u8[>..]=[];for i in 128{long.append("Goose ");}html_escape_model::escaped(out,long);out.push('\\n');
    html_escape_model::escaped(out,"snowman ☃ / café");out.push('\\n');
}
fn main(){let a=args();var s=html_escape_model::initial();var h:u8[>..]=[];html_escape_model::html(h,s);if a.len>1{assert(write_file(a[1],h));}print(h);var c:u8[>..]=[];print("\\n--cases--\\n");cases(c);print(c);}
''')
subprocess.run([str(GOOSE),'build','--debug','-o',str(OUT/'conformance'),str(OUT/'conformance.goose')],cwd=ROOT,check=True)
with (OUT/'native.stdout').open('wb') as stream: subprocess.run([str(OUT/'conformance'),str(OUT/'native.html')],cwd=ROOT,check=True,stdout=stream)
subprocess.run([str(TOOL/'bin/goosew'),str(OUT/'conformance.goose'),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(OUT/'conformance.wasm')],cwd=ROOT,check=True)
subprocess.run([str(GOOSE),'build','--debug','-o',str(OUT/'stream'),str(ROOT/'tests/fixtures/html-escape/stream.goose')],cwd=ROOT,check=True)
subprocess.run([str(OUT/'stream')],cwd=ROOT,check=True)
subprocess.run([str(GOOSE),'build','--debug','-o',str(OUT/'syntax'),str(ROOT/'tests/fixtures/html-escape/syntax.goose')],cwd=ROOT,check=True)
subprocess.run([str(OUT/'syntax')],cwd=ROOT,check=True)
subprocess.run(['node',str(ROOT/'tests/html_escape.mjs')],cwd=ROOT,check=True)
