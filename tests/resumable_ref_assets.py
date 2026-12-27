#!/usr/bin/env python3
"""Resumable app delivery includes, repairs and retires matched ref assets."""
from pathlib import Path
import json
import os
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/resumable-ref-assets';OUT.mkdir(parents=True,exist_ok=True)
SDK=Path(os.environ['GANDR_REF_ASSET_SDK']).resolve() if os.environ.get('GANDR_REF_ASSET_SDK') else None
CLI=SDK/'gandr' if SDK else ROOT/'scripts/gandr'
BINDINGS=SDK/'framework/bindings/generated' if SDK else Path(os.environ.get('GANDR_BROWSER_BINDINGS',ROOT/'build/browser-bindings'))


def run(project,label,*arguments):
    result=subprocess.run([str(CLI),*arguments],cwd=project,text=True,capture_output=True,timeout=150)
    (OUT/(label+'.log')).write_text(result.stdout+result.stderr)
    assert result.returncode==0,result.stdout+result.stderr


with tempfile.TemporaryDirectory(prefix='app-',dir=OUT) as raw:
    parent=Path(raw);project=parent/"ref app 'quoted'"
    run(parent,'new','new',str(project))
    source=project/'src/App.gsx';source.write_bytes((ROOT/'examples/reactivity/RefBlur.gsx').read_bytes())
    run(project,'first','build')
    built=project/'build/gandr'
    for name in ['bindings.js','browser-host.js']:
        assert (built/name).read_bytes()==(BINDINGS/name).read_bytes(),name
    native_time=(built/'native').stat().st_mtime_ns
    wasm_time=(built/'generated/app.wasm').stat().st_mtime_ns
    (built/'bindings.js').write_text('corrupt served asset')
    (built/'generated/browser.goose').write_text('corrupt generated compile closure')
    run(project,'repair','build')
    assert (built/'bindings.js').read_bytes()==(BINDINGS/'bindings.js').read_bytes()
    assert (built/'generated/browser.goose').read_bytes()==(BINDINGS/'browser.goose').read_bytes()
    assert (built/'native').stat().st_mtime_ns==native_time
    assert (built/'generated/app.wasm').stat().st_mtime_ns==wasm_time
    stages={s['stage']:s for s in json.loads((built/'build-report.json').read_text())['stages']}
    assert stages['assets']['status']=='built' and stages['wasm']['status']=='reused',stages
    source.write_text('fn App() { return <p>Refs removed</p>; }\n')
    run(project,'removed','build')
    assert not (built/'bindings.js').exists() and not (built/'browser-host.js').exists()
    # No-ref cache hits must not reintroduce obsolete binding files either.
    run(project,'removed-warm','build')
    assert not (built/'bindings.js').exists() and not (built/'browser-host.js').exists()
(OUT/'qualification.json').write_text(json.dumps({'status':'passed','servedAssetsMatched':True,'tamperRepaired':True,
    'unchangedNativeWasmRetained':True,'lastRefRemovalRetiresAssets':True,'sdk':str(SDK) if SDK else None,
    'listenersStarted':False},indent=2)+'\n')
print('PASS resumable refs: matched served assets, cached closure repair, unchanged native/Wasm and last-ref retirement')
