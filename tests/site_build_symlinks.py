#!/usr/bin/env python3
"""Focused containment checks for the Goose filesystem-site helper."""
import os
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HELPER = ROOT / "scripts/gsitebuild"
TOOL = ROOT / ".tools/goose-v2026.6-linux-x64"

def run(project, out):
    env = os.environ | {
        "GANDR_SOURCE_ROOT": str(project),
        "GANDR_GSXC": str(ROOT / "scripts/gsxc"),
        "GANDR_GSROUTES": str(ROOT / "scripts/gsroutes"),
        "GANDR_GOOSE": str(TOOL / "goose"),
        "GANDR_NATIVE_STDLIB": str(TOOL / "stdlib"),
        "GANDR_WASM": str(ROOT / "build/tool-dist/toolchains/goosew/goosew"),
        "GANDR_WASM_STDLIB": str(ROOT / "build/tool-dist/toolchains/goosew/stdlib-web"),
    }
    return subprocess.run([str(HELPER), str(project), "routes", "components.gsx", str(out), str(out / "public/pages")], env=env, capture_output=True, text=True, cwd=ROOT)

with tempfile.TemporaryDirectory(prefix="gandr-site-links-") as temp:
    root = Path(temp); routes = root / "routes"; routes.mkdir()
    (root / "components.gsx").write_text("fn SharedNote() { return <p>shared</p>; }\n")
    (routes / "index.gsx").write_text("fn Page() { return <main><SharedNote /></main>; }\n")
    outside = root.parent / (root.name + "-outside.gsx")
    outside.write_text("fn Page() { return <p>outside</p>; }\n")
    (routes / "escape.gsx").symlink_to(outside)
    result = run(root, root / "build")
    assert result.returncode != 0 and "symlink" in (result.stderr + result.stdout).lower()
    (routes / "escape.gsx").unlink()
    outside_out = root.parent / (root.name + "-output")
    outside_out.mkdir()
    link = root / "linked-build"; link.symlink_to(outside_out, target_is_directory=True)
    result = run(root, link)
    assert result.returncode != 0 and "symlink" in (result.stderr + result.stdout).lower()
print("filesystem-site symlink containment checks passed")
