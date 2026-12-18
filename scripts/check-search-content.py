#!/usr/bin/env python3
"""Check the deterministic, public-only search-content publication."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/search/content"
manifest = json.loads((OUT / "manifest.json").read_text())
routes = manifest["routes"]
assert manifest["format"] == 1
assert manifest["source"] == "tools/search-pages.goose"
assert routes
seen = set()
canonical = json.loads((ROOT / "build/site_routes/manifest.json").read_text())["routes"]
expected = {
    item["path"] for item in canonical
    if (item["path"] == "/learn" or item["path"].startswith("/learn/"))
    and item["path"] != "/learn/examples"
    and not item["path"].startswith(("/learn/examples/", "/learn/private/", "/learn/archive/", "/learn/design/", "/learn/roadmap/", "/learn/source/"))
}
assert {item["path"] for item in routes} == expected
for route in routes:
    path = route["path"]
    assert path not in seen
    seen.add(path)
    assert not path.startswith(("/learn/examples", "/source", "/roadmap")), path
    html = ROOT / route["htmlFile"]
    assert html.is_file(), html
    assert hashlib.sha256(html.read_bytes()).hexdigest() == route["htmlSha256"], path
    assert route["title"]
    assert route["sourceProvenance"], path
documents = manifest["documents"]
assert len(documents) == len(routes)
by_path = {item["url"]: item for item in documents}
checkboxes = by_path["/learn/building/checkboxes"]
assert any(item["id"] == "a-first-form-control" for item in checkboxes["headings"])
assert "On this page" not in checkboxes["body"]
assert "docs-example-player" not in checkboxes["body"]
assert "data-example-player" not in checkboxes["body"]
assert "Component Source" not in checkboxes["body"]
assert "A first form control The supported" in checkboxes["body"]
compiler = by_path["/learn/building/compiler-output"]
raw = (ROOT / next(item["htmlFile"] for item in routes if item["path"] == compiler["url"])).read_text()
assert "&amp;" in raw and "&amp;" not in compiler["body"]
assert "UTF-8" in by_path["/learn/concepts/text"]["body"]
print(f"search content checks passed: {len(routes)} public pages")
