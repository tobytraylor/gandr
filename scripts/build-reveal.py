#!/usr/bin/env python3
"""Compile actual Reveal GSX; the policies and application logic remain Goose."""
from pathlib import Path
import json
import subprocess
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/reveal'
TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
def build(source=ROOT/'examples/async/Reveal.gsx',folder=OUT,public=None,adapter=True,comparison=None):
    if comparison is None: comparison=source.resolve()==(ROOT/'examples/async/Reveal.gsx').resolve()
    folder.mkdir(parents=True,exist_ok=True)
    support=folder/'capabilities.input.goose'
    support.write_text((ROOT/('examples/async/reveal-capabilities.goose' if comparison else 'examples/async/signal-capabilities.goose')).read_text().replace('namespace async_signal_model_support;','namespace reveal_support;',1))
    subprocess.run([str(ROOT/'scripts/gsxc'),str(source),'--async-view',*(['--async-timeout-ms','15000'] if comparison else []),'--functions',('examples/async/RevealFunctions.gsx' if comparison else 'examples/async/Parallel.gsx'),'--support',str(support),'--support-namespace','reveal_support','--namespace','reveal_model','--out',str(folder)],cwd=ROOT,check=True)
    manifest=json.loads((folder/'manifest.json').read_text())
    nested=any(g.get('parent',-1)>=0 for g in manifest['reveal'])
    keyed=any(b.get('keyed',False) for b in manifest.get('branches',[]))
    assert (manifest['profile'],manifest['format'])==(('async-view-reveal-v3',12) if nested else (('async-view-reveal-v2',11) if keyed else ('async-view-reveal-v1',10)))
    public=public or ROOT/'build/public/reveal-boundaries.wasm'
    public.parent.mkdir(parents=True,exist_ok=True)
    subprocess.run([str(TOOL/'bin/goosew'),str(folder/'client.goose'),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages',('1024' if sum(f['kind']=='async' for f in manifest['fields'])>4 else '256'),'-o',str(public)],cwd=ROOT,check=True)
    if adapter:
        assert comparison
        tasks=(folder/'reveal_model_tasks.goose').read_text()
        assert 'fn sync_1(' in tasks # canonical itemDelay helper, compiled from RevealFunctions.gsx
        (folder/'reveal_server.goose').write_text((ROOT/'examples/async/reveal-server.goose').read_text())
    return manifest
if __name__=='__main__': build()
