#!/usr/bin/env python3
"""Check the generated B223 tool bundle without rebuilding or running it."""
from pathlib import Path
import hashlib
import json
import sys

root = Path(sys.argv[1] if len(sys.argv) > 1 else "build/tool-dist")
manifest = json.loads((root / "manifest.json").read_text())
assert manifest["platform"] == "linux-x86_64"
assert manifest["runtime"] == "goose-native-no-python-node"
for relative, record in manifest["files"].items():
    path = root / relative
    assert path.is_file() and not path.is_symlink(), relative
    assert path.stat().st_size == record["bytes"], relative
    assert hashlib.sha256(path.read_bytes()).hexdigest() == record["sha256"], relative
for path in root.rglob("*"):
    assert not path.is_symlink(), path
    relative = str(path.relative_to(root))
    assert not any(part in {".pixi", "node_modules", "results"} for part in Path(relative).parts), relative
    if "docs" in Path(relative).parts:
        assert relative == "framework/docs" or relative == "framework/docs/diagnostics" or relative.startswith("framework/docs/diagnostics/"), relative
launcher = (root / "gandr").read_text().lower()
assert "python3 " not in launcher and " node " not in launcher
assert (root / "bin/gsroutes").is_file()
assert (root / "bin/site-build").is_file()
assert 'gandr_gsroutes=' in launcher and 'gandr_site_build=' in launcher
assert '== site-build' in launcher and '== gsroutes' in launcher
print(f"PASS tool-dist manifest, hashes, allowlist and symlink checks ({len(manifest['files'])} files)")
