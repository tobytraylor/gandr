#!/usr/bin/env python3
"""Build the compiler-generated stream with its native HTTP adapter."""
from pathlib import Path
import argparse
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/stream_output'
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--skip-output', action='store_true')
args = parser.parse_args()
if not args.skip_output:
    subprocess.run(['python3', 'scripts/build-stream-output.py'], cwd=ROOT, check=True)
OUT.mkdir(parents=True, exist_ok=True)
source = (ROOT / 'examples/streaming/native-server.goose').read_text()
source = source.replace('from "../../packages/runtime/tasks"', f'from "{ROOT}/packages/runtime/tasks"')
source = source.replace('from "../../packages/runtime/output"', f'from "{ROOT}/packages/runtime/output"')
(OUT / 'compiled_stream_server.goose').write_text(source)
main = (ROOT / 'examples/streaming/native-main.goose').read_text()
main = main.replace('from "../../packages/server/native"', f'from "{ROOT}/packages/server/native"')
main = main.replace('from "../../packages/runtime/tasks"', f'from "{ROOT}/packages/runtime/tasks"')
main = main.replace('from "../../packages/runtime/output"', f'from "{ROOT}/packages/runtime/output"')
(OUT / 'native-main.goose').write_text(main)
shutil.copy2(ROOT / 'examples/streaming/native-main.build', OUT / 'native-main.build')
tool = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool / 'bin/goosew'), str(OUT / 'client.goose'), '--stdlib', str(tool / 'stdlib-web'),
                '-O2', '--wasm-max-pages', '256', '-o', str(OUT / 'client.wasm')], cwd=ROOT, check=True)
subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(OUT / 'http-server'),
                str(OUT / 'native-main.goose')], cwd=ROOT, check=True)
print('Built native generated-component streaming HTTP server')
