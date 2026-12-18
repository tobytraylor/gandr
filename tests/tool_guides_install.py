#!/usr/bin/env python3
"""Installed-bundle proof for version-matched diagnostic repair guides."""
from pathlib import Path
import hashlib
import json
import os
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "six-worker" / "diagnostics" / "installed"
GUIDES = ROOT / "docs" / "diagnostics"
FENCE = re.compile(r"```gsx\s+(\{[^\n]+\})\n(.*?)^```", re.MULTILINE | re.DOTALL)

if OUT.exists():
    shutil.rmtree(OUT)
bundle = OUT / "bundle"
(bundle / "bin").mkdir(parents=True)
(bundle / "framework" / "docs" / "diagnostics").mkdir(parents=True)
shutil.copy2(ROOT / "build" / "gsxc", bundle / "bin" / "gsxc")
(bundle / "bin" / "gsxc").chmod(0o755)
for guide in sorted(GUIDES.glob("*.md")):
    shutil.copy2(guide, bundle / "framework" / "docs" / "diagnostics" / guide.name)

files = {}
for path in sorted(p for p in bundle.rglob("*") if p.is_file()):
    relative = str(path.relative_to(bundle))
    files[relative] = {
        "bytes": path.stat().st_size,
        "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
    }
manifest = {"format": 1, "files": files}
(bundle / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
for relative, record in files.items():
    path = bundle / relative
    assert path.stat().st_size == record["bytes"]
    assert hashlib.sha256(path.read_bytes()).hexdigest() == record["sha256"]

source = bundle / "bad.gsx"
source.write_text("fn App() { return (<Missing />); }\n", encoding="utf-8")
result = subprocess.run(
    [str(bundle / "bin" / "gsxc"), str(source), "--diagnostics", "json", "--out", str(bundle / "out")],
    text=True,
    capture_output=True,
    env={**os.environ, "GANDR_PROJECT_ROOT": str(ROOT)},
)
assert result.returncode == 1, result.stderr
record = json.loads(result.stdout)
assert record["code"] == "GSX001"
assert record["help"]["path"] == "docs/diagnostics/GSX001.md"
installed_guide = bundle / "framework" / record["help"]["path"]
assert installed_guide.is_file()
guide_text = installed_guide.read_text(encoding="utf-8")
assert '"id":"diagnostic-gsx001-bad"' in guide_text

matches = [(json.loads(info), body) for info, body in FENCE.findall(guide_text)]
correct = next(body for info, body in matches if info["mode"] == "compile")
correct_source = bundle / "correct.gsx"
correct_source.write_text(correct, encoding="utf-8")
accepted = subprocess.run(
    [str(bundle / "bin" / "gsxc"), str(correct_source), "--diagnostics", "json", "--out", str(bundle / "correct-out")],
    text=True,
    capture_output=True,
    env={**os.environ, "GANDR_PROJECT_ROOT": str(ROOT)},
)
assert accepted.returncode == 0, accepted.stderr
assert accepted.stdout == ""

(OUT / "proof.json").write_text(json.dumps({
    "format": 1,
    "kind": "installed-diagnostic-guides",
    "guideCount": len(list((bundle / "framework" / "docs" / "diagnostics").glob("*.md"))),
    "manifestFiles": len(files),
    "checks": ["manifest-hashes", "installed-help-path", "installed-correct-guide-fence"],
    "fullBundleBuild": False,
}, indent=2) + "\n", encoding="utf-8")
print("Installed diagnostic guide checks passed")
