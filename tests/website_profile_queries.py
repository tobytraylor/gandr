#!/usr/bin/env python3
"""Batch plan queries preserve the canonical per-profile output and failures."""
from pathlib import Path
import hashlib
import json
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT/'website/buildtools'))
from session import PLAN_PROFILES, profile_inputs

profiles = PLAN_PROFILES['core-demos']
batch = subprocess.run([ROOT/'scripts/gsexamples', '--verification-plan', *profiles],
                       cwd=ROOT, check=True, capture_output=True).stdout
single = b''.join(subprocess.run([ROOT/'build/gsexamples', '--verification-plan', profile],
                                cwd=ROOT, check=True, capture_output=True).stdout for profile in profiles)
assert batch == single
plans = [json.loads(line) for line in batch.splitlines()]
assert [plan['id'] for plan in plans] == list(profiles)
expected = tuple(sorted({row['path'] for plan in plans for row in plan['sourceInputs']}))
assert profile_inputs(ROOT, 'core-demos') == expected
failed = subprocess.run([ROOT/'build/gsexamples', '--verification-plan', profiles[0], 'missing-profile'],
                        cwd=ROOT, capture_output=True)
assert failed.returncode != 0 and failed.stdout == b''
out = ROOT/'build/website-efficiency';out.mkdir(parents=True, exist_ok=True)
(out/'batch-plan-checks.json').write_text(json.dumps({
    'passed':True, 'profiles':len(profiles), 'sourceInputs':len(expected),
    'canonicalBytesSha256':hashlib.sha256(batch).hexdigest(), 'partialOutputOnFailure':False,
}, indent=2)+'\n')
print('PASS batched website profile queries: canonical bytes, inputs and atomic failure')
