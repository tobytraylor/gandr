#!/usr/bin/env python3
"""Compile and run the Goose-owned public documentation HTML exporter."""
from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/search/content"


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    if OUT.is_symlink():
        raise SystemExit("search content output must not be a symlink")
    if OUT.exists():
        shutil.rmtree(OUT)
    OUT.mkdir(parents=True)
    source = ROOT / "tools/search-pages.goose"
    executable = ROOT / "build/search/search-pages"
    executable.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([
        str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib",
        str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(executable),
        str(source),
    ], cwd=ROOT, check=True)
    subprocess.run([str(executable)], cwd=ROOT, check=True)
    routes = json.loads((OUT / "routes.json").read_text())
    documents = json.loads((OUT / "documents.json").read_text())
    if len(routes) != len(documents):
        raise SystemExit("search exporter route/document counts differ")
    manifest = {
        "format": 1,
        "builder": "scripts/build-search-content.py",
        "routeRegistry": "build/site_routes/routes.goose",
        "source": "tools/search-pages.goose",
        "allowlist": "explicit Learn/Reference routes only",
        "routes": [],
        "documents": documents,
    }
    for route in routes:
        html = ROOT / route["htmlFile"]
        assert html.is_file()
        manifest["routes"].append({
            "path": route["path"],
            "title": route["title"],
            "htmlFile": route["htmlFile"],
            "htmlSha256": sha(html),
            "sourceProvenance": route["sources"],
        })
    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    (OUT / "routes.json").unlink()
    (OUT / "documents.json").unlink()
    print(f"search content: exported {len(manifest['routes'])} public pages")


if __name__ == "__main__":
    main()
