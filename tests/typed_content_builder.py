#!/usr/bin/env python3
"""Focused artifact/hash check for the typed Markdown contributor builder."""
from hashlib import sha256
from pathlib import Path
import json
import subprocess

ROOT = Path(__file__).resolve().parents[1]
subprocess.run(["python3", "scripts/build-typed-content.py"], cwd=ROOT, check=True)
manifest = json.loads((ROOT / "build/typed-content/manifest.json").read_text())
def digest(path): return sha256(path.read_bytes()).hexdigest()
for key in ("source", "layout", "output"):
    item = manifest[key]; path = ROOT / item["path"]
    assert path.is_file() and digest(path) == item["sha256"], key
html = (ROOT / manifest["output"]["path"]).read_text()
assert 'data-draft="true"' in html and '>3<' in html and 'Draft content' in html
print("typed content builder artifact and hashes passed")
