#!/usr/bin/env python3
"""Build the browser ToDo project and record its exact inputs and artifacts."""
from pathlib import Path
import hashlib
import json
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
config = json.loads((HERE / 'app.json').read_text())
if config['profile'] != 'collections':
    raise SystemExit('This example supports the collections build profile')
if not isinstance(config['maxWasmPages'], int) or not 1 <= config['maxWasmPages'] <= 4096:
    raise SystemExit('maxWasmPages must be between 1 and 4096')
out = (ROOT / config['output']).resolve()
if not out.is_relative_to(ROOT / 'build'):
    raise SystemExit('The example output must be inside build/')
out.mkdir(parents=True, exist_ok=True)
generated = ROOT / 'build/todo-generated'
tool = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

inputs = [*HERE.glob('*'), * (ROOT/'packages/compiler').glob('*.goose'),
          ROOT/'packages/runtime/collections/collections_runtime.goose',
          ROOT/'packages/browser/collection-bridge.js', ROOT/'packages/browser/collection-capabilities.js',
          ROOT/'website/public/logo.png',
          ROOT/'scripts/gsxc', ROOT/'scripts/goose', tool/'bin/goosew',
          * (tool/'stdlib-web').rglob('*'), * (ROOT/'packages/browser/vendor').glob('*')]
source_hashes = {str(p.relative_to(ROOT)): digest(p) for p in inputs if p.is_file()}
subprocess.run([str(ROOT/'scripts/gsxc'), str(HERE/config['source']), '--collections',
                '--support', str(HERE/config['support']), '--namespace', config['namespace'],
                '--out', str(generated)], cwd=ROOT, check=True)
shutil.copy2(ROOT/'packages/runtime/collections/collections_runtime.goose', generated/'collections_runtime.goose')
subprocess.run([str(tool/'bin/goosew'), str(generated/'client.goose'), '--stdlib', str(tool/'stdlib-web'),
                '-O2', '--wasm-max-pages', str(config['maxWasmPages']), '-o', str(out/'app.wasm')], cwd=ROOT, check=True)
for name in ('index.html', 'loader.js', 'style.css'):
    shutil.copy2(HERE/name, out/name)
shutil.copy2(ROOT/'website/public/logo.png', out/'logo.png')
for name in ('collection-bridge.js', 'collection-capabilities.js'):
    shutil.copy2(ROOT/'packages/browser'/name, out/name)
shutil.copytree(ROOT/'packages/browser/vendor', out/'vendor', dirs_exist_ok=True)
(out/'app.json').write_bytes((HERE/'app.json').read_bytes())
for relative, expected in source_hashes.items():
    if digest(ROOT/relative) != expected:
        raise SystemExit('Application input changed during its build: '+relative)
outputs = [out/'app.wasm', out/'index.html', out/'loader.js', out/'style.css',
           out/'logo.png',
           out/'collection-bridge.js', out/'collection-capabilities.js', out/'app.json',
           * (out/'vendor').glob('*')]
manifest = {'version': 1, 'name': config['name'], 'profile': config['profile'],
            'sourcesSha256': source_hashes,
            'outputsSha256': {str(p.relative_to(ROOT)): digest(p) for p in outputs if p.is_file()}}
(out/'build-manifest.json').write_text(json.dumps(manifest, indent=2)+'\n')
print(out)
