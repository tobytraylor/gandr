#!/usr/bin/env python3
"""Roadmap summaries link to GitHub and omit private proposal/design publication."""
from pathlib import Path
import json
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix="roadmap-summary-", dir=ROOT / "build") as raw:
    base = Path(raw)
    source = base / "backlog.md"
    source.write_text("# Fixture\n## Core\n- [ ] **B002 — Flush** Publish staged values.\n- [x] **B003 — Done** Complete.\n")
    out = base / "out"
    command = [str(ROOT / "scripts/gscapabilities"), "--input", str(source), "--out", str(out)]
    subprocess.run(command, cwd=ROOT, check=True, capture_output=True)
    manifest = json.loads((out / "manifest.json").read_text())
    assert manifest["roadmapPages"] == manifest["roadmapAssets"] == []
    assert not (out / "roadmap-pages").exists()
    assert "https://github.com/tobytraylor/gandr/blob/main/docs/roadmap/B002.md" in (out / "roadmap.gsx").read_text()
    assert manifest["sourceCaptures"] == {
        "/features": ["website/features/catalog.goose"],
        "/roadmap": ["website/roadmap/roadmap_catalog.goose"],
    }
    assert not (out / "feature_assets.goose").exists()
    assert "Design background" not in (out / "roadmap.gsx").read_text()
    before = {p.name: (p.read_bytes(), p.stat().st_mtime_ns) for p in out.iterdir() if p.is_file()}
    subprocess.run(command, cwd=ROOT, check=True, capture_output=True)
    assert before == {p.name: (p.read_bytes(), p.stat().st_mtime_ns) for p in out.iterdir() if p.is_file()}
print("PASS concise roadmap, GitHub links and no private document publication")
