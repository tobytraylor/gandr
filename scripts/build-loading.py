#!/usr/bin/env python3
"""Compile actual Loading GSX and specialize the shared completed-SSR adapter."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/loading'
TOOL = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'


def build(source="Loading.gsx", folder=OUT, namespace="loading_model", support_namespace="loading_support", endpoint="loading-boundaries", example="loading"):
    OUT=folder
    OUT.mkdir(parents=True, exist_ok=True)
    support = OUT / 'capabilities.input.goose'
    support.write_text((ROOT / 'examples/async/signal-capabilities.goose').read_text().replace(
        'namespace async_signal_model_support;', 'namespace '+support_namespace+';', 1))
    subprocess.run([str(ROOT / 'scripts/gsxc'), 'examples/async/'+source, '--async-view',
                    '--functions', 'examples/async/Parallel.gsx', '--support', str(support),
                    '--support-namespace', support_namespace, '--namespace', namespace,
                    '--out', str(OUT)], cwd=ROOT, check=True)
    adapter = (ROOT / 'examples/async/signal-server.goose').read_text().replace(
        'async_signal_server', namespace.removesuffix('_model')+'_server').replace('async_signal_model', namespace).replace(
        '/async-signals', '/'+endpoint).replace('/examples/'+endpoint, '/examples/'+example).replace('Compiled async signals', 'Loading boundaries').replace(
        'Loading/error boundary APIs and dynamic child ownership are not implemented in this slice.',
        'Loading shows a static fallback for first readiness and keeps ready content during refresh. '
        'Open details to start a fresh child. Native SSR waits for complete results; pending work is not serialized. '
        'Nested boundaries use nearest-owner readiness; on/reset, Errored, Reveal and streaming SSR remain pending.')
    (OUT / (namespace.removesuffix('_model')+'_server.goose')).write_text(adapter)
    subprocess.run([str(TOOL / 'bin/goosew'), str(OUT / 'client.goose'), '--stdlib', str(TOOL / 'stdlib-web'),
                    '-O2', '--wasm-max-pages', '256', '-o', str(ROOT / ('build/public/'+endpoint+'.wasm'))],
                   cwd=ROOT, check=True)


def build_nested():
    build('NestedLoading.gsx', ROOT/'build/nested_loading', 'nested_loading_model',
          'nested_loading_support', 'nested-loading', 'nested-loading')


if __name__ == '__main__':
    build()
    build_nested()
