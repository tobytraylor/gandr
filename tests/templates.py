#!/usr/bin/env python3
"""Validate the source-backed B295 template trees without building them."""
from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[1]


def files(root: Path):
    return sorted(p.relative_to(root).as_posix() for p in root.rglob("*")
                  if p.is_file())


def main():
    manifest = json.loads((ROOT / "templates/manifest.json").read_text())
    assert manifest["format"] == 1
    ids = {item["id"] for item in manifest["templates"]}
    assert ids == {"minimal", "filesystem-site"}
    minimal = ROOT / "templates/minimal"
    assert files(minimal) == [
        ".gitignore", "README.md", "build.goose", "src/App.gsx",
        "src/helpers/math.goose"
    ]
    assert "build/" in (minimal / ".gitignore").read_text()
    assert "signal count" in (minimal / "src/App.gsx").read_text()
    assert "import math" in (minimal / "src/App.gsx").read_text()
    site = ROOT / "templates/filesystem-site"
    site_files = files(site)
    assert "build" not in site_files and not any(p.startswith("build/") for p in site_files)
    assert "routes/blog/(blog).gsx" in site_files
    assert "routes/learn/article/(article).md" in site_files
    assert (site / "build.goose").read_text().find("filesystem-site") >= 0
    ui = ROOT / "templates/extensions/ui"
    assert (ui / "src/App.gsx").is_file()
    assert (ui / "src/ui.gsx").read_bytes() == (ROOT / "extensions/ui/src/Button.gsx").read_bytes()
    assert "import .ui" in (ui / "src/App.gsx").read_text()
    print("template source checks passed")


if __name__ == "__main__":
    main()
