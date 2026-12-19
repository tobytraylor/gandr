#!/usr/bin/env python3
"""Build static async composition using the shared compiler and native adapter."""
from pathlib import Path
import argparse
import subprocess

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'


def build(out: Path, target: Path):
    out.mkdir(parents=True, exist_ok=True)
    # Distinct generated modules can coexist in the native application without
    # defining the same Goose adapter namespace twice. The policy body remains
    # the one authored source; only namespace boilerplate is specialized here.
    capabilities = (ROOT / 'examples/async/signal-capabilities.goose').read_text()
    capabilities = capabilities.replace('namespace async_signal_model_support;',
                                        'namespace static_async_model_support;', 1)
    support = out / 'static-capabilities.input.goose'
    support.write_text(capabilities)
    subprocess.run([
        str(ROOT / 'scripts/gsxc'), 'examples/async/StaticComponents.gsx', '--async-view',
        '--functions', 'examples/async/Parallel.gsx', '--support', str(support),
        '--support-namespace', 'static_async_model_support',
        '--namespace', 'static_async_model', '--out', str(out),
    ], cwd=ROOT, check=True)
    adapter = (ROOT / 'examples/async/signal-server.goose').read_text()
    adapter = adapter.replace('async_signal_server', 'static_async_server')
    adapter = adapter.replace('async_signal_model', 'static_async_model')
    adapter = adapter.replace('/async-signals', '/static-components')
    adapter = adapter.replace('Compiled async signals', 'Static async components')
    (out / 'static_async_server.goose').write_text(adapter)
    target.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([
        str(TOOL / 'bin/goosew'), str(out / 'client.goose'),
        '--stdlib', str(TOOL / 'stdlib-web'), '-O2', '--wasm-max-pages', '256',
        '-o', str(target),
    ], cwd=ROOT, check=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, default=ROOT / 'build/static_async_components')
    parser.add_argument('--target', type=Path, default=ROOT / 'build/public/static-components.wasm')
    args = parser.parse_args()
    build(args.out.resolve(), args.target.resolve())
