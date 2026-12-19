#!/usr/bin/env python3
"""Build the first Errored async-view example and its native HTTP adapter."""
from pathlib import Path
import subprocess
import json

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/errored'
TOOL = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'


def build(source='Errored.gsx', folder=OUT, namespace='errored_model', support_namespace='errored_support', endpoint='errored-boundaries', example='errored'):
    folder.mkdir(parents=True, exist_ok=True)
    support = folder/'capabilities.input.goose'
    support.write_text((ROOT/'examples/async/signal-capabilities.goose').read_text().replace(
        'namespace async_signal_model_support;', 'namespace '+support_namespace+';', 1))
    subprocess.run([str(ROOT/'scripts/gsxc'), 'examples/async/'+source, '--async-view',
                    '--functions', 'examples/async/Parallel.gsx', '--support', str(support),
                    '--support-namespace', support_namespace, '--namespace', namespace,
                    '--out', str(folder)], cwd=ROOT, check=True)
    subprocess.run([str(TOOL/'bin/goosew'), str(folder/'client.goose'), '--stdlib', str(TOOL/'stdlib-web'),
                    '-O2', '--wasm-max-pages', '256', '-o', str(ROOT/('build/public/'+endpoint+'.wasm'))], cwd=ROOT, check=True)
    manifest = json.loads((folder/'manifest.json').read_text())
    fixture = ROOT/'tests/fixtures/errored/conformance.goose'
    text = fixture.read_text().replace('__TASKS__', str(ROOT/'packages/runtime/tasks'))
    events = manifest.get('events', [])
    def event_id(token):
        for item in events:
            instructions = item.get('instructions', [])
            if token == 'RETRY' and any(i.get('kind') == 'reset-error' for i in instructions): return str(item['id'])
            if token == 'FAIL' and any(i.get('field') == 'v1' and '100' in str(i.get('code', '')) for i in instructions): return str(item['id'])
            if token == 'INPUT' and any(i.get('field') == 'v0' for i in instructions): return str(item['id'])
        raise RuntimeError('manifest has no Errored event for '+token)
    for token in ('FAIL', 'RETRY', 'INPUT'):
        text = text.replace('__EVENT_'+token+'__', event_id(token))
    (folder/'conformance.goose').write_text(text)
    adapter=(ROOT/'examples/async/errored-server.goose').read_text().replace('__FAIL_EVENT__',event_id('FAIL'))
    (folder/'errored_server.goose').write_text(adapter)


if __name__ == '__main__':
    build()
