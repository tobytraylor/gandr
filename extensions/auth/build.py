#!/usr/bin/env python3
"""Native auth proof and separate public-session model; no auth service is started."""
from pathlib import Path
import argparse
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
PACKAGE = ROOT / 'extensions/auth'
OUTPUT = ROOT / 'build/packages/auth'
WASM = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'


def run(command):
    subprocess.run([str(x) for x in command], cwd=ROOT, check=True)


def build(checks=False):
    OUTPUT.mkdir(parents=True, exist_ok=True)
    run([ROOT / 'scripts/goose', 'build', '--debug', '-o', OUTPUT / 'example', PACKAGE / 'examples/Sessions.goose'])
    stdout = subprocess.check_output([str(OUTPUT / 'example')], cwd=ROOT)
    (OUTPUT / 'example.stdout').write_bytes(stdout)
    sys.stdout.buffer.write(stdout)
    if not checks:
        return
    run([ROOT / 'scripts/goose', 'build', '--debug', '-o', OUTPUT / 'conformance', PACKAGE / 'tests/Conformance.goose'])
    run([ROOT / 'scripts/goose', 'build', '--debug', '-o', OUTPUT / 'public-session', PACKAGE / 'tests/PublicSession.goose'])
    public = subprocess.check_output([str(OUTPUT / 'public-session')], cwd=ROOT)
    (OUTPUT / 'public-session.stdout').write_bytes(public)
    run([WASM / 'bin/goosew', PACKAGE / 'tests/PublicSession.goose', '--stdlib', WASM / 'stdlib-web',
         '-O2', '--wasm-max-pages', '256', '-o', OUTPUT / 'public-session.wasm'])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--checks', action='store_true')
    build(parser.parse_args().checks)
