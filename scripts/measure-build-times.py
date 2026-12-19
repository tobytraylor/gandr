#!/usr/bin/env python3
"""Small serial build-latency probe with existing dependency caches."""
import json
from pathlib import Path
import statistics
import subprocess
import time

root = Path(__file__).resolve().parent.parent
out = root / 'build/build-timings'
out.mkdir(parents=True, exist_ok=True)
goose = root / 'scripts/goose'
goosew = root / '.tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew'
records = []

def measure(label, command):
    samples = []
    for iteration in range(4):
        start = time.perf_counter()
        result = subprocess.run([str(a) for a in command], cwd=root, capture_output=True, text=True)
        elapsed = (time.perf_counter() - start) * 1000
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        if iteration:
            samples.append(elapsed)
    row = dict(label=label, median_ms=statistics.median(samples), samples_ms=samples,
               command=[str(a) for a in command])
    records.append(row)
    print(f'{label:40} {row["median_ms"]:8.1f} ms', flush=True)

for source, name in [('examples/interop/server.goose', 'server'), ('examples/interop/native-join.goose', 'native-join')]:
    measure(f'{name}: typecheck', [goose, 'check', source])
    measure(f'{name}: development native build', [goose, 'build', '--debug', '-o', out / f'{name}-debug', source])
    measure(f'{name}: optimized native build', [goose, 'build', '-O2', '-o', out / f'{name}-release', source])

measure('browser: direct Wasm build', [goosew, 'examples/interop/app.goose', '--stdlib', goosew.parent.parent / 'stdlib-web',
                                      '-O2', '--wasm-max-pages', '256', '-o', out / 'app.wasm'])
report = {
    'method': 'Median of 3 serial invocations after 1 warmup per command. Runtime/package caches already populated; output executables rebuilt. Shared WSL2 host, no CPU isolation.',
    'c_compiler': subprocess.check_output(['gcc', '--version'], text=True).splitlines()[0],
    'records': records,
}
(root / 'results/build-times.json').write_text(json.dumps(report, indent=2) + '\n')
