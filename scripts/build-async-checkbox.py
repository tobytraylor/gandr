#!/usr/bin/env python3
"""Build the focused async-view checkbox native/Wasm proof."""
from pathlib import Path
import subprocess
import shutil

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/async_checkbox'
TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
OUT.mkdir(parents=True,exist_ok=True)
subprocess.run([str(ROOT/'scripts/gsxc'),'examples/async_checkbox/Component.gsx','--async-view','--functions','examples/async_checkbox/Functions.gsx','--support','examples/async_checkbox/capabilities.goose','--support-namespace','async_checkbox_support','--namespace','async_checkbox_model','--out',str(OUT)],cwd=ROOT,check=True)
(OUT/'conformance.goose').write_bytes((ROOT/'examples/async_checkbox/conformance.goose').read_bytes())
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'conformance'),str(OUT/'conformance.goose')],cwd=ROOT,check=True)
native=subprocess.check_output([str(OUT/'conformance')],cwd=ROOT,text=True)
(OUT/'native.stdout').write_text(native)
subprocess.run([str(TOOL/'bin/goosew'),str(OUT/'conformance.goose'),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(OUT/'conformance.wasm')],cwd=ROOT,check=True)
subprocess.run([str(TOOL/'bin/goosew'),str(OUT/'client.goose'),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(OUT/'client.wasm')],cwd=ROOT,check=True)
public=ROOT/'build/public/async-checkbox.wasm';public.parent.mkdir(parents=True,exist_ok=True)
temporary=public.with_name(public.name+'.tmp');shutil.copyfile(OUT/'client.wasm',temporary);temporary.replace(public)
(OUT/'async_checkbox_server.goose').write_bytes((ROOT/'examples/async_checkbox/server.goose').read_bytes())
print('B264 async checkbox native/Wasm artifacts built')
