#!/usr/bin/env python3
"""Focused SEARCH2 cache proof: no-op reuse, invalidation, corruption, failure."""
from __future__ import annotations

import json
import shutil
import subprocess
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
source_content = ROOT / "build/search/content"

with tempfile.TemporaryDirectory(prefix="gandr-search-cache-") as temporary:
    temporary = Path(temporary)
    content = temporary / "content"
    content.mkdir()
    shutil.copy2(source_content / "manifest.json", content / "manifest.json")
    output = temporary / "output"
    command = ["python3", str(ROOT / "extensions/search/build.py"), "--content-dir", str(content), "--output", str(output)]
    subprocess.run(command, cwd=ROOT, check=True)
    index = output / "public.index"
    receipt = output / "manifest.json"
    before = {path: path.stat().st_mtime_ns for path in (index, receipt, output / "cache.json", output / "actual-query-native", output / "actual-query.stdout", output / "search-build")}
    initial_key = json.loads((output / "cache.json").read_text())["key"]
    time.sleep(0.02)
    subprocess.run(command, cwd=ROOT, check=True)
    assert before == {path: path.stat().st_mtime_ns for path in (index, receipt, output / "cache.json", output / "actual-query-native", output / "actual-query.stdout", output / "search-build")}, "unchanged build rewrote cache outputs"

    receipt.unlink()
    subprocess.run(command,cwd=ROOT,check=True)
    assert receipt.is_file(), "missing manifest was silently reused"

    index.write_bytes(b"corrupt")
    subprocess.run(command, cwd=ROOT, check=True)
    assert index.read_bytes() != b"corrupt", "corrupt output was accepted by cache"

    manifest_path = content / "manifest.json"
    changed = json.loads(manifest_path.read_text())
    changed["documents"][0]["body"] += " changed"
    manifest_path.write_text(json.dumps(changed))
    subprocess.run(command, cwd=ROOT, check=True)
    changed_key = json.loads((output / "cache.json").read_text())["key"]
    assert changed_key != initial_key, "content change did not invalidate cache"

    removed = dict(changed)
    removed_path = removed["routes"][-1]["path"]
    removed["routes"] = removed["routes"][:-1]
    removed["documents"] = removed["documents"][:-1]
    manifest_path.write_text(json.dumps(removed))
    subprocess.run(command, cwd=ROOT, check=True)
    assert not any(line.startswith("DOC\t") and line.split("\t")[2]==removed_path for line in index.read_text().splitlines()), "removed document remained in rebuilt index"

    failed = dict(removed)
    failed["documents"] = failed["documents"][:-1]
    manifest_path.write_text(json.dumps(failed))
    marker_before = (output / "cache.json").read_bytes()
    failed_run = subprocess.run(command, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    assert failed_run.returncode != 0, "removed document unexpectedly passed validation"
    assert (output / "cache.json").read_bytes() == marker_before, "failed build replaced successful cache marker"

    manifest_path.write_text(json.dumps({"documents":[],"routes":[]}))
    builder_failure=subprocess.run(command,cwd=ROOT,stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    assert builder_failure.returncode!=0,"empty Goose index unexpectedly built"
    assert (output/"cache.json").read_bytes()==marker_before,"Goose builder failure replaced successful marker"
print("PASS search cache no-op, manifest/corruption/content/removal invalidation, and failure marker guard")
