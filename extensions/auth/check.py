#!/usr/bin/env python3
"""Focused session-foundation proof, not an auth/provider security certification."""
from pathlib import Path
import hashlib
import json
import subprocess
import sys
ROOT = Path(__file__).resolve().parents[2]
PACKAGE = ROOT / 'extensions/auth'
OUTPUT = ROOT / 'build/packages/auth'
subprocess.run([sys.executable, str(PACKAGE / 'build.py'), '--checks'], cwd=ROOT, check=True)
assert (OUTPUT / 'example.stdout').read_bytes() == (PACKAGE / 'tests/expected.txt').read_bytes()
proof = subprocess.check_output([str(OUTPUT / 'conformance')], cwd=ROOT, text=True)
(OUTPUT / 'conformance.stdout').write_text(proof)
checks = [line.removeprefix('PASS ') for line in proof.splitlines() if line.startswith('PASS ')]
assert len(checks) == 7, proof
subprocess.run(['node', str(PACKAGE / 'tests/wasm.mjs')], cwd=ROOT, check=True)
checks.append('public model native/Wasm parity without server entropy imports')
rejections = []
for name, marker in [('InvalidTokenType', 'cannot pass'), ('NoPublicToken', 'has no field token')]:
    result = subprocess.run([str(ROOT / 'scripts/goose'), 'check', str(PACKAGE / f'tests/{name}.goose')],
                            cwd=ROOT, text=True, capture_output=True)
    diagnostic = result.stdout + result.stderr
    assert result.returncode != 0 and marker in diagnostic, diagnostic
    rejections.append({'fixture': name, 'diagnostic': diagnostic})
    checks.append('compile rejection: ' + name)
report = {'checks': checks, 'rejections': rejections,
          'exampleSha256': hashlib.sha256((PACKAGE / 'examples/Sessions.goose').read_bytes()).hexdigest(),
          'credentialVerification': False, 'httpAuthentication': False,
          'fullSuiteRun': False, 'benchmarksRun': False}
(OUTPUT / 'checks.json').write_text(json.dumps(report, indent=2) + '\n')
print(len(checks), 'focused auth foundation checks passed')
