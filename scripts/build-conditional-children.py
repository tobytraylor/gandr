#!/usr/bin/env python3
"""Build real conditional GSX and specialize the shared native demo adapter."""
from pathlib import Path
import subprocess
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/conditional_children'
TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
def build():
    OUT.mkdir(parents=True,exist_ok=True)
    support=OUT/'capabilities.input.goose'
    support.write_text((ROOT/'examples/async/signal-capabilities.goose').read_text().replace('namespace async_signal_model_support;','namespace conditional_support;',1))
    subprocess.run([str(ROOT/'scripts/gsxc'),'examples/async/ConditionalChildren.gsx','--async-view','--functions','examples/async/Parallel.gsx','--support',str(support),'--support-namespace','conditional_support','--namespace','conditional_model','--out',str(OUT)],cwd=ROOT,check=True)
    adapter=(ROOT/'examples/async/signal-server.goose').read_text().replace('async_signal_server','conditional_server').replace('async_signal_model','conditional_model').replace('/async-signals','/conditional-children').replace('Compiled async signals','Conditional async children').replace('Loading/error boundary APIs and dynamic child ownership are not implemented in this slice.','Show mounts one conditional component with renewed state and generations; hiding cancels its work and removes its DOM. Nested Show, fallback and Loading/error boundaries remain unsupported.')
    (OUT/'conditional_server.goose').write_text(adapter)
    subprocess.run([str(TOOL/'bin/goosew'),str(OUT/'client.goose'),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(ROOT/'build/public/conditional-children.wasm')],cwd=ROOT,check=True)
if __name__=='__main__':build()
