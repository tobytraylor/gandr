#!/usr/bin/env python3
"""Focused integrity checks for the complete-sample source archive."""
import hashlib
import json
import subprocess
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
subprocess.run(['python3', str(ROOT / 'scripts/package-samples.py')], cwd=ROOT, check=True)
archive = ROOT / 'build/sample-downloads/todo-source.zip'
manifest = json.loads((ROOT / 'build/sample-downloads/manifest.json').read_text())
assert hashlib.sha256(archive.read_bytes()).hexdigest() == manifest['sha256']
with ZipFile(archive) as zip_file:
    names = zip_file.namelist()
    for item in manifest['files']:
        name = item['path']
        payload = zip_file.read(name)
        source = ROOT / name
        assert payload == source.read_bytes(), name
        assert hashlib.sha256(payload).hexdigest() == item['sha256'], name
    assert names[-2:] == ['GANDR-SAMPLE-INSTRUCTIONS.txt', 'LICENSE-APACHE-2.0.txt']
first=archive.read_bytes()
subprocess.run(['python3',str(ROOT/'scripts/package-samples.py')],cwd=ROOT,check=True)
assert archive.read_bytes()==first,'source archives must be reproducible'
print('sample archive integrity and deterministic rebuild: passed')
