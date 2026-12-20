#!/usr/bin/env python3
"""Verify the exact static/Wasm inputs about to be uploaded."""
from pathlib import Path
import hashlib
import json
from policy import CODE_ONLY

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/'build/cloudflare'
report = json.loads((OUT/'export-report.json').read_text())
assert not report['failures'], 'Unresolved prerender dependencies'
assert report['codeOnly'] == CODE_ONLY
assert report['policySha256'] == hashlib.sha256((ROOT/'website/cloudflare/policy.py').read_bytes()).hexdigest()
assets = OUT/'assets'; expected = set()
for entry in report['files']:
    path = assets/entry['file']
    assert path.resolve().is_relative_to(assets)
    assert path.stat().st_size == entry['bytes'], entry['path']
    assert hashlib.sha256(path.read_bytes()).hexdigest() == entry['sha256'], entry['path']
    expected.add(path.relative_to(assets).as_posix())
actual = {p.relative_to(assets).as_posix() for p in assets.rglob('*') if p.is_file()}
assert actual == expected, {'unlisted': sorted(actual-expected), 'missing': sorted(expected-actual)}
registry = json.loads((OUT/'registry.json').read_text())
for entry in registry:
    assert hashlib.sha256((OUT/entry['file']).read_bytes()).hexdigest() == entry['sha256']
proofs = {}
for name in ['node-proof.json', 'workerd-proof.json', 'website-proof.json', 'published-proof.json']:
    if name == 'published-proof.json' and not (OUT/name).exists(): continue
    path = OUT/name; value = json.loads(path.read_text()); assert value['passed'], name
    proofs[name] = hashlib.sha256(path.read_bytes()).hexdigest()
result = {'passed': True, 'assets': len(actual), 'bytes': sum(e['bytes'] for e in report['files']),
          'wasm': registry, 'proofs': proofs,
          'exportReportSha256': hashlib.sha256((OUT/'export-report.json').read_bytes()).hexdigest()}
(OUT/'publication-proof.json').write_text(json.dumps(result, indent=2)+'\n')
print('Verified', len(actual), 'static files and', len(registry), 'server Wasm module')
