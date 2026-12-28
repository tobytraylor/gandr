#!/usr/bin/env python3
"""Build the first scoped component-region runtime (not GSX async lowering)."""
from pathlib import Path
from example_profile import build_test_fixtures
import argparse
import shlex
import shutil
import subprocess

parser = argparse.ArgumentParser()
parser.add_argument('--sanitize', action='store_true')
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
out = root / 'build'
out.mkdir(exist_ok=True)
tool = root / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
extra = []
target = 'regions-conformance'
if args.sanitize:
    cc = shutil.which('gcc')
    if not cc:
        raise SystemExit('GCC is required for the sanitizer build')
    wrapper = out/'cc-regions-sanitize'
    wrapper.write_text('#!/bin/sh\nexec '+shlex.quote(cc)+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n')
    wrapper.chmod(0o755)
    extra = ['--cc', str(wrapper), '--standalone']
    target += '-asan'
if build_test_fixtures():
    subprocess.run([str(root/'scripts/goose'), 'build', '--debug', *extra, '-o', str(out/target),
                    'packages/runtime/output/conformance.goose'], cwd=root, check=True)
    subprocess.run([str(tool/'bin/goosew'), 'packages/runtime/output/conformance.goose', '--stdlib', str(tool/'stdlib-web'),
                    '-O2', '--wasm-max-pages', '256', '-o', str(out/'regions-conformance.wasm')], cwd=root, check=True)
subprocess.run([str(tool/'bin/goosew'), 'packages/runtime/output/client.goose', '--stdlib', str(tool/'stdlib-web'),
                '-O2', '--wasm-max-pages', '256', '-o', str(root/'build/public/regions.wasm')], cwd=root, check=True)
