#!/usr/bin/env python3
"""Imported Goose duplicate type declarations fail before output mutation."""
from __future__ import annotations

import json
import os
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GSXC = Path(os.environ.get("GANDR_GSXC", ROOT / "scripts" / "gsxc"))


def snapshot(directory: Path) -> dict[str, bytes]:
    return {
        str(path.relative_to(directory)): path.read_bytes()
        for path in directory.rglob("*") if path.is_file()
    }


def run(source: Path, output: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [str(GSXC), str(source), "--out", str(output), "--diagnostics", "json"],
        cwd=ROOT, text=True, capture_output=True, check=False,
    )


with tempfile.TemporaryDirectory(prefix="gandr-imported-type-redeclarations-",
                                 dir=ROOT / "build") as raw:
    work = Path(raw)
    helper = work / "dup.goose"
    app = work / "App.gsx"
    helper.write_text(
        "namespace dup;\n"
        "enum Mode { cold, warm }\n"
        "struct Profile { count:i64 }\n"
        "fn make(value:i64)->Profile { return Profile { count:value }; }\n",
        encoding="utf-8",
    )
    app.write_text(
        'import dup from "./dup";\n'
        'fn App(){ let profile=dup::make(7); return <p>{profile.count}</p>; }\n',
        encoding="utf-8",
    )
    output = work / "out"
    native_baseline = subprocess.run([str(ROOT / "scripts/goose"), "check", str(helper)], cwd=ROOT, capture_output=True, text=True)
    assert native_baseline.returncode == 0, native_baseline.stdout + native_baseline.stderr
    baseline = run(app, output)
    assert baseline.returncode == 0, baseline.stdout + baseline.stderr
    frontend = subprocess.run([str(ROOT / "scripts/goose"), "check", str(output / "client.goose")], cwd=ROOT, text=True, capture_output=True)
    assert frontend.returncode == 0, frontend.stdout + frontend.stderr
    before = snapshot(output)

    cases = (
        ("duplicate enum", "enum Mode { cold, warm }\n", "Mode"),
        ("duplicate struct", "struct Profile { count:i64 }\n", "Profile"),
        ("enum/struct collision", "struct Mode { count:i64 }\n", "Mode"),
    )
    original = helper.read_text(encoding="utf-8")
    for label, declaration, expected_name in cases:
        helper.write_text(original + declaration, encoding="utf-8")
        native = subprocess.run([str(ROOT / "scripts/goose"), "check", str(helper)], cwd=ROOT, capture_output=True, text=True)
        assert native.returncode != 0 and "already declared" in native.stdout + native.stderr, (label, native.stdout, native.stderr)
        result = run(app, output)
        text = result.stdout + result.stderr
        assert result.returncode != 0, f"{label} unexpectedly compiled:\n{text}"
        assert not result.stderr, text
        diagnostic = json.loads(result.stdout)
        assert diagnostic["code"] == "GANDR-M012", diagnostic
        assert diagnostic["help"]["path"] == "docs/diagnostics/GANDR-M012.md", diagnostic
        assert diagnostic["location"]["file"] == str(helper), diagnostic
        assert diagnostic["location"]["line"] == len(original.splitlines()) + 1, diagnostic
        expected_column = declaration.index(expected_name) + 1
        assert diagnostic["location"]["column"] == expected_column, diagnostic
        assert diagnostic["location"]["columnUnit"] == "unicode-codepoint", diagnostic
        assert "duplicate" in diagnostic["message"].lower(), diagnostic
        assert "rename" in diagnostic["hint"].lower(), diagnostic
        assert snapshot(output) == before, label

    # The checked-in language-server example is also a source-backed CLI
    # rejection. Seed its output directory with a valid authored source so a
    # failed duplicate declaration cannot erase a prior publishable build.
    canonical_output = work / "canonical-out"
    valid = subprocess.run(
        [str(GSXC), str(ROOT / "examples/tooling/lsp/Correct.gsx"),
         "--out", str(canonical_output)],
        cwd=ROOT, text=True, capture_output=True, check=False,
    )
    assert valid.returncode == 0, valid.stdout + valid.stderr
    canonical_before = snapshot(canonical_output)
    canonical = run(ROOT / "examples/tooling/lsp/DuplicateTypes.gsx", canonical_output)
    text = canonical.stdout + canonical.stderr
    assert canonical.returncode != 0, text
    assert not canonical.stderr, text
    diagnostic = json.loads(canonical.stdout)
    assert diagnostic["code"] == "GANDR-M012", diagnostic
    assert diagnostic["help"] == {"path": "docs/diagnostics/GANDR-M012.md"}, diagnostic
    assert diagnostic["location"]["file"] == str(ROOT / "examples/tooling/lsp/duplicate/duplicate.goose"), diagnostic
    assert diagnostic["location"]["line"] == 3, diagnostic
    assert diagnostic["location"]["column"] == 6, diagnostic
    assert diagnostic["location"]["columnUnit"] == "unicode-codepoint", diagnostic
    assert snapshot(canonical_output) == canonical_before

print("PASS duplicate imported enum/struct/cross-kind declarations reject atomically")
