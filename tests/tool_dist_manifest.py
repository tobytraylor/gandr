#!/usr/bin/env python3
"""SDK manifest checks reject extra files and inconsistent artifact identity."""
from pathlib import Path
import hashlib
import json
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
CHECKER = ROOT / "scripts/check-tool-dist.py"


def fixture(path):
    files = {
        "VERSION": b"0.1.0-test.manifest\n",
        "gandr": b"gandr_gsroutes=tool\ngandr_site_build=tool\n== site-build\n== gsroutes\n",
        "bin/gsroutes": b"fixture route tool\n",
        "bin/site-build": b"fixture build tool\n",
        "licenses/gandr/LICENSE": b"fixture license\n",
    }
    records = {}
    for name, data in files.items():
        target = path / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
        records[name] = {"bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}
    manifest = {
        "platform": "linux-x86_64", "runtime": "goose-native-no-python-node",
        "components": {"gandr": {"version": "0.1.0-test.manifest", "license": "licenses/gandr/LICENSE"}},
        "files": records,
    }
    (path / "manifest.json").write_text(json.dumps(manifest))
    return manifest


with tempfile.TemporaryDirectory(prefix="gandr-tool-manifest-", dir=ROOT / "build") as temporary:
    work = Path(temporary)
    for case in ("valid", "extra", "missing", "version", "license", "bytes", "symlink"):
        path = work / case
        manifest = fixture(path)
        if case == "extra":
            (path / "unexpected.txt").write_text("not in manifest")
        elif case == "missing":
            (path / "bin/gsroutes").unlink()
        elif case == "version":
            manifest["components"]["gandr"]["version"] = "0.1.0-wrong"
        elif case == "license":
            manifest["components"]["gandr"]["license"] = "licenses/absent"
        elif case == "bytes":
            target = path / "bin/gsroutes"
            target.write_bytes(b"X" * len(target.read_bytes()))
        elif case == "symlink":
            target = path / "bin/gsroutes"
            outside = work / "symlink-target"
            outside.write_bytes(target.read_bytes())
            target.unlink()
            target.symlink_to(outside)
        (path / "manifest.json").write_text(json.dumps(manifest))
        result = subprocess.run(["python3", str(CHECKER), str(path)], capture_output=True, text=True)
        assert result.returncode == (0 if case == "valid" else 1), (case, result.stdout, result.stderr)
        if case == "valid":
            assert "PASS tool-dist manifest" in result.stdout, result
        else:
            assert "AssertionError" in result.stderr, (case, result.stderr)
print("PASS SDK manifest inventory, version, license, byte and symlink guards")
