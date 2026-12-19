#!/usr/bin/env python3
"""Compile the source-backed independent-child example; no application semantics here."""
from pathlib import Path
import subprocess
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/independent_children'
TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
def build():
    OUT.mkdir(parents=True,exist_ok=True)
    support=OUT/'capabilities.input.goose'
    support.write_text((ROOT/'examples/async/signal-capabilities.goose').read_text().replace('namespace async_signal_model_support;','namespace independent_children_support;',1))
    subprocess.run([str(ROOT/'scripts/gsxc'),'examples/async/IndependentChildren.gsx','--async-view','--functions','examples/async/Parallel.gsx','--support',str(support),'--support-namespace','independent_children_support','--namespace','independent_children_model','--out',str(OUT)],cwd=ROOT,check=True)
    adapter=(ROOT/'examples/async/signal-server.goose').read_text().replace('async_signal_server','independent_children_server').replace('async_signal_model','independent_children_model').replace('/async-signals','/independent-children').replace('Compiled async signals','Independent async children').replace('Loading/error boundary APIs and dynamic child ownership are not implemented in this slice.','Static children own their lifetimes and disjoint updates. Shared changes remain coherent. Dynamic mounting, DOM removal and Loading/error boundaries are not implemented.')
    (OUT/'independent_children_server.goose').write_text(adapter)
    subprocess.run([str(TOOL/'bin/goosew'),str(OUT/'client.goose'),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(ROOT/'build/public/independent-children.wasm')],cwd=ROOT,check=True)
if __name__=='__main__':build()
