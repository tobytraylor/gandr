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
expected = set(manifest["files"]) | {"manifest.json"}
actual = {path.relative_to(root).as_posix() for path in root.rglob("*") if path.is_file()}
assert actual == expected, {"unlisted": sorted(actual - expected), "missing": sorted(expected - actual)}
assert (root / "VERSION").read_text().strip() == manifest["components"]["gandr"]["version"], "SDK version differs from manifest"
for component in manifest["components"].values():
    assert component["license"] in manifest["files"], "component license is absent from manifest"
for relative, record in manifest["files"].items():
    path = root / relative
    assert path.is_file() and not path.is_symlink(), relative
    assert path.stat().st_size == record["bytes"], relative
    assert hashlib.sha256(path.read_bytes()).hexdigest() == record["sha256"], relative
guides=manifest.get('embeddedGuides')
if guides is not None:
    assert guides['schemaVersion']==1 and guides['provider']=='bin/gsxc', 'invalid embedded compiler guidance metadata'
    assert guides['providerSha256']==manifest['files']['bin/gsxc']['sha256'], 'guide provider differs from compiler file'
    guide_manifest=json.loads((root/'docs/guide/manifest.json').read_text())
    assert all(guides[field]==guide_manifest[field] for field in ('compilerBuildId','guideSetHash')), 'guide identity differs'
    for topic in guide_manifest['topics']:
        card=root/'docs/guide'/(topic['id']+'.md')
        assert card.is_file() and card.stat().st_size==topic['bytes'] and hashlib.sha256(card.read_bytes()).hexdigest()==topic['sha256'], topic['id']
for path in root.rglob("*"):
    assert not path.is_symlink(), path
    relative = str(path.relative_to(root))
    assert not any(part in {".pixi", "node_modules", "results"} for part in Path(relative).parts), relative
    if "docs" in Path(relative).parts:
        hash_credits = "framework/packages/cli/third_party/goose_hash/docs"
        assert (relative == "docs" or relative.startswith("docs/")
                or relative == "framework/docs" or relative == "framework/docs/diagnostics"
                or relative.startswith("framework/docs/diagnostics/")
                or relative in {hash_credits, hash_credits + "/credits.md"}), relative
launcher = (root / "gandr").read_text().lower()
assert "python3 " not in launcher and " node " not in launcher
assert (root / "bin/gsroutes").is_file()
assert (root / "bin/site-build").is_file()
assert 'gandr_gsroutes=' in launcher and 'gandr_site_build=' in launcher
assert '== site-build' in launcher and '== gsroutes' in launcher
print(f"PASS tool-dist manifest, hashes, allowlist and symlink checks ({len(manifest['files'])} files)")
