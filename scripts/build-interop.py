#!/usr/bin/env python3
"""Build real Goose sources into native executables and browser WebAssembly."""
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parent.parent
subprocess.run([sys.executable, str(ROOT/'scripts/stage-browser-assets.py')], cwd=ROOT, check=True)
subprocess.run([sys.executable, str(ROOT/'scripts/sync-ports.py')], check=True)
TOOL = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
NATIVE = ROOT / 'scripts/goose'
WASM = TOOL / 'bin/goosew'
if not WASM.exists() or not (ROOT / '.tools/research/goose-net/net.goose').exists():
    raise SystemExit('Install the pinned toolchain first: bash scripts/install-toolchain.sh')

def run(label, arguments):
    start = time.perf_counter()
    subprocess.run([str(a) for a in arguments], cwd=ROOT, check=True)
    elapsed = (time.perf_counter() - start) * 1000
    print(f'{label}: {elapsed:.1f} ms', flush=True)
    return elapsed

public = ROOT / 'build/public'
(public / 'vendor').mkdir(parents=True, exist_ok=True)
(ROOT / 'build').mkdir(parents=True, exist_ok=True)
(ROOT / 'results').mkdir(exist_ok=True)
for name in ['runtime.js', 'memory.js', 'float.js', 'math.js']:
    shutil.copyfile(TOOL / 'host/web' / name, public / 'vendor' / name)
shutil.copyfile(TOOL / 'LICENSE', public / 'vendor/LICENSE')

timings = {}
timings['wasm_app_ms'] = run('Goose → Wasm', [WASM, 'examples/interop/app.goose', '--stdlib', TOOL / 'stdlib-web', '-O2',
                                            '--wasm-max-pages', '256', '-o', public / 'app.wasm'])
timings['wasm_resume_ms'] = run('Goose resumption → Wasm', [WASM, 'examples/interop/resume.goose', '--stdlib', TOOL / 'stdlib-web', '-O2',
                                                         '--wasm-max-pages', '256', '-o', public / 'resume.wasm'])
for source, target in [('server.goose', 'server'), ('native-join.goose', 'native-join'), ('resume-fixture.goose', 'resume-fixture')]:
    timings[f'native_{target}_ms'] = run(f'Native {target}', [NATIVE, 'build', '-O2', '-o', f'build/{target}', f'examples/interop/{source}'])

def capture(*args):
    return subprocess.check_output([str(a) for a in args], cwd=ROOT, text=True).strip()

sources = {}
for source in ['app.goose', 'join.goose', 'server.goose', 'native-join.goose', 'resume.goose', 'resume_state.goose', 'resume_server.goose', 'resume-fixture.goose']:
    sources[source] = hashlib.sha256((ROOT / 'examples/interop' / source).read_bytes()).hexdigest()
record = {
    'wasm_compiler': capture(WASM, '--version'),
    'native_compiler': capture(NATIVE, '--version'),
    'goose_net_commit': capture('git', '-C', ROOT / '.tools/research/goose-net', 'rev-parse', 'HEAD'),
    'wasm_release_archive_sha256': '32a35bcc7ffad1af306399e1ec3e3647075c593f6b6448e17556573e8a0127aa',
    'wasm_memory_max_bytes': 256 * 65536,
    'timing_scope': 'One local build invocation per target; existing native runtime/package caches were warm. Not a compiler benchmark.',
    'timings': timings,
    'sources_sha256': sources,
}
(ROOT / 'build/prototype-build.json').write_text(json.dumps(record, indent=2) + '\n')
