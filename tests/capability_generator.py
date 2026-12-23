#!/usr/bin/env python3
"""Focused mutation checks for the Goose-written capability catalog generator."""
from __future__ import annotations

import hashlib
import json
import os
import re
from pathlib import Path
import subprocess
import tempfile
import time


ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scripts" / "gscapabilities"


def fixture_docs(directory: Path, source: str) -> Path:
    """Status/parser fixtures supply their own standalone pending-item prose."""
    docs = directory / "item-docs"
    docs.mkdir(exist_ok=True)
    for identifier in set(re.findall(r"B\d{3}", source)):
        (docs / (identifier + ".md")).write_text(
            f'---\ntitle: "{identifier} fixture"\ndescription: "Fixture proposal."\n'
            f'eyebrow: "ROADMAP PROPOSAL"\n---\n\n# {identifier} fixture\n\n'
            'A source-backed status fixture; no language syntax changes.\n', encoding="utf-8")
    return docs


def run_generator(source: str, expect_ok: bool = True):
    with tempfile.TemporaryDirectory(prefix="gandr-capability-generator-") as directory:
        temp = Path(directory)
        input_path = temp / "backlog.md"
        output_path = temp / "out"
        input_path.write_text(source, encoding="utf-8")
        result = subprocess.run(
            [str(GENERATOR), "--input", str(input_path), "--out", str(output_path),
             "--item-docs", str(fixture_docs(temp, source))],
            cwd=ROOT,
            text=True,
            capture_output=True,
        )
        if expect_ok:
            assert result.returncode == 0, result.stdout + result.stderr
            manifest = json.loads((output_path / "manifest.json").read_text())
            assets = {identifier: (item, (output_path / item["path"]).read_bytes())
                      for identifier, item in manifest.get("assets", {}).items()}
            return (manifest, (output_path / "features.gsx").read_text(),
                    (output_path / "burndown.gsx").read_text(), assets,
                    (output_path / manifest["assetsModule"]).read_text())
        assert result.returncode != 0, "malformed input unexpectedly succeeded"
        return result


def test_statuses_and_escaping():
    source = """# Fixture

## Queued
- [ ] **B001 — partial slice.** The detail mentions partial and cancelled but title controls status.
- [ ] **B002 — queued slice.** The detail mentions partial and cancelled but title controls status.
- [x] **B003 — complete slice.** The detail mentions partial and cancelled but title controls status.
- [x] **B004 — partial complete slice.**
- [ ] **B005 — in-progress slice.**

## Explicitly deferred ideas
- [ ] **B006 — future work.**

## Completed foundations
- [x] **B007 — complete after section.**
- [x] **B008 — hostile <script>alert(1)</script> title.**
"""
    manifest, features, burndown, assets, assets_module = run_generator(source)
    assert manifest["entries"] == 8
    assert manifest["features"] == 3
    assert set(manifest["featureIds"]) == {"B003", "B007", "B008"}
    displayed_ids = re.findall(r'id="(B\d{3})"', features)
    assert manifest["featureIds"] == displayed_ids
    for identifier, (asset, _contents) in assets.items():
        assert asset["url"] not in burndown, f"completed detail URL leaked into pending catalog: {identifier}"
    # The generator's curated entries are feature cards; verify status classes
    # independently from the generated markup.
    expected = {
        "B001": "partial", "B002": "queued", "B003": "implemented",
        "B004": "partial", "B005": "in-progress", "B006": "deferred",
        "B007": "implemented", "B008": "implemented",
    }
    for identifier, status in expected.items():
        if status in ("implemented",):
            assert f'id="{identifier}"' not in burndown
        else:
            assert f'id="{identifier}"' in burndown
            assert f"capability-{status}" in burndown[burndown.index(f'id="{identifier}"') - 100:burndown.index(f'id="{identifier}"') + 100]
    # Markup-looking text is carried as a GSX string expression, never emitted
    # as a sibling/tag in the generated tree. The renderer will escape it.
    assert '<h3>{"hostile <script>' in features
    assert '</h3><script>' not in features
    assert "B008" in features
    assert hashlib.sha256(source.encode()).hexdigest() == manifest["sourceSha256"]
    for identifier, (asset, contents) in assets.items():
        assert asset["url"].endswith(asset["sha256"] + ".html")
        assert hashlib.sha256(contents).hexdigest() == asset["sha256"]
        assert asset["sha256"] not in assets_module
    assert manifest["publication"] == "pending-only"
    assert manifest["completedRecordsPublic"] is False
    assert len(set(re.findall(r'<h2 class="capability-category">([^<]+)</h2>', features))) == len(re.findall(r'<h2 class="capability-category">([^<]+)</h2>', features))


def test_rejects_malformed_input():
    base = "## Work\n- [ ] **B001 — valid.**\n"
    run_generator(base.replace("B001", "B01x"), expect_ok=False)
    run_generator(base + "- [ ] **B001 — duplicate.**\n", expect_ok=False)
    run_generator(base.replace("[ ]", "[?]"), expect_ok=False)
    run_generator(base.replace(" — valid.**", " — valid."), expect_ok=False)


def test_utf8_summary_is_valid():
    title = 'Résumé ' + ('東京🦆' * 160)
    source = f'## Work\n- [x] **B001 — {title}.**\n'
    manifest, features, _burndown, _assets, _module = run_generator(source)
    assert manifest["features"] == 1
    features.encode('utf-8').decode('utf-8')
    assert '\ufffd' not in features


def test_hash_and_unchanged_outputs():
    source = "## Work\n- [x] **B001 — stable.**\n- [x] **B002 — old asset.**\n"
    with tempfile.TemporaryDirectory(prefix="gandr-capability-generator-") as directory:
        temp = Path(directory)
        input_path = temp / "backlog.md"
        output_path = temp / "out"
        input_path.write_text(source, encoding="utf-8")
        command = [str(GENERATOR), "--input", str(input_path), "--out", str(output_path),
                   "--item-docs", str(fixture_docs(temp, source + "B003"))]
        subprocess.run(command, cwd=ROOT, check=True, capture_output=True, text=True)
        first_manifest = json.loads((output_path / "manifest.json").read_text())
        def snapshot():
            return {str(p.relative_to(output_path)): (p.stat().st_mtime_ns, p.read_bytes())
                    for p in output_path.rglob('*') if p.is_file()}
        first = snapshot()
        time.sleep(0.03)
        subprocess.run(command, cwd=ROOT, check=True, capture_output=True, text=True)
        second = snapshot()
        assert first == second, "unchanged generator input rewrote an output"
        input_path.write_text(source + "- [ ] **B003 — new.**\n", encoding="utf-8")
        subprocess.run(command, cwd=ROOT, check=True, capture_output=True, text=True)
        manifest = json.loads((output_path / "manifest.json").read_text())
        assert manifest["entries"] == 3
        assert manifest["sourceSha256"] == hashlib.sha256(input_path.read_bytes()).hexdigest()
        old_assets = set(first_manifest.get("assets", {}))
        assert old_assets <= set(manifest.get("assets", {}))
        input_path.write_text(source.replace('- [x] **B002 — old asset.**\n', ''), encoding="utf-8")
        subprocess.run(command, cwd=ROOT, check=True, capture_output=True, text=True)
        removed_manifest = json.loads((output_path / "manifest.json").read_text())
        assert "B002" not in removed_manifest.get("assets", {})
        removed_module = (output_path / removed_manifest["assetsModule"]).read_text()
        old_hash = first_manifest["assets"].get("B002", {}).get("sha256")
        if old_hash: assert old_hash not in removed_module


def test_pending_release_phases():
    source = """## Work
- [ ] **B352 — proposal pages in progress.** Individual pending item pages.
- [ ] **B295 — templates partial.** Long detail stays off the roadmap overview.
- [x] **B297 — completed migration.** Already done.
- [ ] **B299 — HTTP review deferred post-launch.** Reevaluate later.
- [ ] **B999 — newly recorded idea.** No phase chosen yet.
- [ ] **B069 — cancelled unrelated request.** Retained history.
"""
    manifest, features, burndown, _assets, _module = run_generator(source)
    rows = {row["id"]: row for row in manifest["roadmapEntries"]}
    assert set(rows) == {"B352", "B295", "B299", "B999"}
    assert rows["B352"]["phase"] == "framework"
    assert rows["B295"]["phase"] == "extensions"
    assert rows["B295"]["category"] == "Scaffolding and CLI packages"
    assert rows["B299"]["phase"] == "later"
    assert rows["B999"]["phase"] == "unscheduled"
    assert rows["B999"]["category"] == "Uncategorized"
    assert len(rows["B295"]["description"]) < 110
    completed = source.replace("[ ] **B295 — templates partial.", "[x] **B295 — templates complete.")
    manifest, *_ = run_generator(completed)
    assert "B295" not in {row["id"] for row in manifest["roadmapEntries"]}


if __name__ == "__main__":
    test_pending_release_phases()
    test_statuses_and_escaping()
    test_rejects_malformed_input()
    test_utf8_summary_is_valid()
    test_hash_and_unchanged_outputs()
    print("capability generator checks passed")
