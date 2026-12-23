#!/usr/bin/env python3
"""Focused B084 checks for async argument diagnostics and byte stability."""
from pathlib import Path
import json
import os
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / "scripts" / "gsxc"
SUPPORT = ROOT / "examples" / "async" / "capabilities.goose"
ENV = {**os.environ, "GANDR_REPO_ROOT": str(ROOT)}


def run(source: str, mode: str, helper: str | None = None, extra_files: dict[str, str] | None = None):
    with tempfile.TemporaryDirectory(prefix="async-diagnostic-") as raw:
        directory = Path(raw)
        source_path = directory / "Main.gsx"
        source_path.write_text(source, encoding="utf-8")
        if helper is not None:
            (directory / "helpers.goose").write_text(helper, encoding="utf-8")
        for relative, body in (extra_files or {}).items():
            target = directory / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(body, encoding="utf-8")
        result = subprocess.run(
            [str(COMPILER), str(source_path), "--async", "--support", str(SUPPORT),
             "--diagnostics", mode, "--out", str(directory / "out"),
             "--namespace", "diagnostic_async"],
            text=True, capture_output=True, env=ENV,
        )
        return result


bad_type = """async fn score(value: bool) -> i64 { if value { return 1; } return 0; }
async fn App(id: i64) -> i64 { return score(id); }
"""
bad_arity = """async fn add(left: i64, right: i64) -> i64 { return left + right; }
async fn App(id: i64) -> i64 { return add(id); }
"""
helper = """namespace helpers;
fn score(value: bool) -> i64 { if value { return 1; } return 0; }
"""
bad_import = """import helpers from "./helpers.goose";
async fn App(id: i64) -> i64 { return helpers::score(id); }
"""
bad_import_arity = """import helpers from "./helpers.goose";
async fn App(id: i64) -> i64 { return helpers::score(id, id); }
"""
bad_record = """import a from "./a/a.goose";
import b from "./b/b.goose";
async fn App(id: i64) -> i64 { return a::accept(b::make(id)); }
"""
record_helpers = {
    "a/a.goose": "namespace a; struct Box { value: i64 } fn accept(value: Box) -> i64 { return value.value; }\n",
    "b/b.goose": "namespace b; struct Box { value: i64 } fn make(value: i64) -> Box { return Box { value: value }; }\n",
}

for source, code, needle, source_helper, source_files in ((bad_type, "GANDR-M023", "argument 1", None, None),
                                                          (bad_arity, "GANDR-M024", "expects 2, received 1", None, None),
                                                          (bad_import, "GANDR-M023", "helpers::score", helper, None),
                                                          (bad_import_arity, "GANDR-M024", "helpers::score expects 1, received 2", helper, None),
                                                          (bad_record, "GANDR-M023", "expects a::Box, received b::Box", None, record_helpers)):
    result = run(source, "json", source_helper, source_files)
    assert result.returncode == 1, result.stderr
    record = json.loads(result.stdout)
    assert record["code"] == code, record
    assert needle in record["message"], record
    assert record["help"]["path"] == f"docs/diagnostics/{code}.md", record

text_result = run(bad_type, "text")
assert text_result.returncode == 1
assert "expects bool, received i64" in text_result.stderr
assert "make the argument type match" in text_result.stderr
assert "docs/diagnostics/GANDR-M023.md" in text_result.stderr

fence = re.compile(r"```gsx\s+(\{[^\n]+\})\n(.*?)^```", re.MULTILINE | re.DOTALL)
for code in ("GANDR-M023", "GANDR-M024"):
    guide = (ROOT / "docs" / "diagnostics" / f"{code}.md").read_text(encoding="utf-8")
    entries = [(json.loads(info), body) for info, body in fence.findall(guide)]
    assert len(entries) == 2 and all(item[0]["mode"] == "skip" for item in entries)
    bad = next(body for info, body in entries if info["id"].endswith("-bad"))
    good = next(body for info, body in entries if info["id"].endswith("-correct"))
    rejected = run(bad, "json")
    assert rejected.returncode == 1 and json.loads(rejected.stdout)["code"] == code
    assert run(good, "json").returncode == 0

with tempfile.TemporaryDirectory(prefix="async-diagnostic-gsdoc-") as raw:
    directory = Path(raw)
    registry = directory / "registry.json"
    registry.write_text(json.dumps({"version": 1, "files": [
        str(ROOT / "docs" / "diagnostics" / "GANDR-M023.md"),
        str(ROOT / "docs" / "diagnostics" / "GANDR-M024.md"),
    ], "inline": [], "snippets": []}), encoding="utf-8")
    extracted = subprocess.run(
        [str(ROOT / "scripts" / "gsdoc"), "extract", str(registry), str(directory / "out")],
        text=True, capture_output=True, env=ENV,
    )
    assert extracted.returncode == 0, extracted.stderr

positive = """async fn add(left: i64, right: i64) -> i64 { return left + right; }
async fn App(id: i64) -> i64 { return add(id, 1); }
"""
with tempfile.TemporaryDirectory(prefix="async-diagnostic-positive-") as raw:
    directory = Path(raw)
    source_path = directory / "Main.gsx"
    source_path.write_text(positive, encoding="utf-8")
    out = directory / "out"
    result = subprocess.run(
        [str(COMPILER), str(source_path), "--async", "--support", str(SUPPORT),
         "--out", str(out), "--namespace", "diagnostic_async"],
        text=True, capture_output=True, env=ENV,
    )
    assert result.returncode == 0, result.stderr
    assert (out / "diagnostic_async.goose").is_file()

print("async diagnostic messages passed")
