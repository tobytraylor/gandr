#!/usr/bin/env python3
"""Real native credential verification/ownership checks, without HTTP or benchmarks."""
from pathlib import Path
import hashlib
import json
import subprocess

ROOT = Path(__file__).resolve().parents[2]
PACKAGE = ROOT / 'extensions/auth'
OUTPUT = ROOT / 'build/packages/auth'
OUTPUT.mkdir(parents=True, exist_ok=True)
checks = []


def run(command, **kwargs):
    return subprocess.run([str(x) for x in command], cwd=ROOT, check=True, **kwargs)


example = PACKAGE / 'examples/email/EmailPassword.goose'
run([ROOT / 'scripts/goose', 'build', '--debug', '-o', OUTPUT / 'email-example', example])
actual = subprocess.check_output([str(OUTPUT / 'email-example')], cwd=ROOT)
assert actual == (PACKAGE / 'tests/email/expected.txt').read_bytes()
(OUTPUT / 'email-example.stdout').write_bytes(actual)
checks.append('actual enrollment/password login/rejection/sign-out example')
run([ROOT / 'scripts/goose', 'build', '--debug', '-o', OUTPUT / 'email-conformance', PACKAGE / 'tests/email/Conformance.goose'])
proof = subprocess.check_output([str(OUTPUT / 'email-conformance')], cwd=ROOT, text=True)
(OUTPUT / 'email-conformance.stdout').write_text(proof)
passed = [line.removeprefix('PASS ') for line in proof.splitlines() if line.startswith('PASS ')]
assert len(passed) == 7, proof
checks.extend(passed)
wrong = subprocess.run([str(ROOT / 'scripts/goose'), 'check', str(PACKAGE / 'tests/email/WrongPasswordType.goose')],
                       cwd=ROOT, text=True, capture_output=True)
diagnostic = wrong.stdout + wrong.stderr
assert wrong.returncode != 0 and 'cannot pass i64' in diagnostic, diagnostic
checks.append('credential argument types reject a non-text password')
backend = next(line.removeprefix('BACKEND libsodium=') for line in proof.splitlines() if line.startswith('BACKEND '))
distribution = subprocess.run(['dpkg-query', '-W', '-f=${Package} ${Version}\\n', 'libsodium23', 'libuv1t64'],
                              cwd=ROOT, text=True, capture_output=True)
report = {'profile': 'native-email-password-v1', 'checks': checks, 'backendVersion': backend,
          'distribution': distribution.stdout, 'diagnostic': diagnostic,
          'argon2id': {'version': 19, 'passes': 2, 'memoryBytes': 67108864, 'maxWorkers': 2},
          'exampleSha256': hashlib.sha256(example.read_bytes()).hexdigest(),
          'httpLogin': False, 'emailOwnershipVerified': False, 'reactiveGsx': False,
          'fullSuiteRun': False, 'benchmarksRun': False}
(OUTPUT / 'email-checks.json').write_text(json.dumps(report, indent=2) + '\n')
print(proof, end='')
print(len(checks), 'focused email/password provider checks passed')
