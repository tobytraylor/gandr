#!/usr/bin/env python3
"""B084 source locations for conflicting imported package identities.

Reuses the canonical package-identity fixtures and checks importer provenance,
Unicode columns and preservation of prior build and authored source bytes.
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / "scripts/gsxc"
FIXTURES = ROOT / "examples/tooling/package-identity"
ENV = {**os.environ, "GANDR_PROJECT_ROOT": str(ROOT), "GANDR_REPO_ROOT": str(ROOT)}


def snapshot(folder: Path):
    return {str(path.relative_to(folder)): path.read_bytes()
            for path in folder.rglob("*") if path.is_file()}


def compile_app(app: Path, output: Path, *, expect: str = ""):
    result = subprocess.run(
        [str(COMPILER), str(app), "--namespace", "package_identity_locations",
         "--out", str(output), "--diagnostics", "json"],
        cwd=ROOT, env=ENV, text=True, capture_output=True,
    )
    if not expect:
        assert result.returncode == 0, result.stdout + result.stderr
        return None
    assert result.returncode != 0 and result.stderr == "", result.stdout + result.stderr
    diagnostic = json.loads(result.stdout)
    assert diagnostic["code"] == expect, diagnostic
    assert diagnostic["help"] == {"path": f"docs/diagnostics/{expect}.md"}, diagnostic
    assert diagnostic["location"] is not None, diagnostic
    assert diagnostic["excerpt"] is not None, diagnostic
    assert diagnostic["location"]["columnUnit"] == "unicode-codepoint", diagnostic
    assert diagnostic["hint"], diagnostic
    return diagnostic


def with_crlf(path: Path, prefix: str = ""):
    body = path.read_text()
    if prefix:
        body = prefix + body
    body = body.replace("\r\n", "\n").replace("\r", "\n")
    path.write_bytes(body.replace("\n", "\r\n").encode("utf-8"))


def assert_location(diagnostic, source: Path, needle: str):
    location = diagnostic["location"]
    assert Path(location["file"]).resolve() == source.resolve(), diagnostic
    lines = source.read_text().splitlines()
    line = next(index for index, value in enumerate(lines, 1) if needle in value)
    assert location["line"] == line, diagnostic
    assert location["column"] == lines[line - 1].index(needle) + 1, diagnostic
    assert diagnostic["excerpt"]["text"] == lines[line - 1], diagnostic


with tempfile.TemporaryDirectory(prefix="package-identity-locations-", dir=ROOT / "build") as raw:
    work = Path(raw)

    # Positive controls establish that the output directory and both package
    # roles are otherwise valid before rejection tests reuse the same target.
    controls = work / "controls"
    shutil.copytree(FIXTURES, controls)
    compile_app(controls / "Portable.gsx", work / "portable")
    COMPILER = ROOT / "build/gsxc"  # Same prepared compiler for the remaining cases.
    compile_app(controls / "Native.gsx", work / "native")

    tree = work / "cases"
    shutil.copytree(FIXTURES, tree)
    decoration = tree / "Decoration.gsx"
    decoration.write_text("fn Decoration() { return (<span>decoration</span>); }\n")
    decoration_import = "// π 🪿\r\nimport .Decoration;\r\n"

    # Reuse one unchanged valid program for retained-output checks.
    portable_seed = work / "portable-rejection-seed"
    compile_app(tree / "Portable.gsx", portable_seed)

    # M020: two aliases for one package.  The second import is the location
    # that should be reported, not the first package declaration.
    alias = tree / "Alias.gsx"
    with_crlf(alias, decoration_import)
    alias_before = work / "alias-output"
    shutil.copytree(portable_seed, alias_before)
    before = snapshot(alias_before)
    source_before = snapshot(tree)
    alias_diag = compile_app(alias, alias_before, expect="GANDR-M020")
    assert_location(alias_diag, alias, '"./helper/helper.goose"')
    assert snapshot(alias_before) == before
    assert snapshot(tree) == source_before

    # M020: the same alias names two different package roots.
    left = tree / "left"
    right = tree / "right"
    left.mkdir(); right.mkdir()
    (left / "helper.goose").write_text("namespace helper; fn value() -> i64 { return 1; }\n")
    (right / "helper.goose").write_text("namespace helper; fn value() -> i64 { return 2; }\n")
    unicode_left = tree / "left🪿"
    shutil.copytree(left, unicode_left)
    same_alias = tree / "SameAlias.gsx"
    same_alias.write_text(decoration_import.replace("\r\n", "\n") +
        '// π 🪿\nimport helper from "./left🪿"; import helper from "./right";\n'
        'fn App() { return <p>ok</p>; }\n')
    same_alias_before = work / "same-alias-output"
    shutil.copytree(portable_seed, same_alias_before)
    before = snapshot(same_alias_before)
    source_before = snapshot(tree)
    same_alias_diag = compile_app(same_alias, same_alias_before, expect="GANDR-M020")
    assert_location(same_alias_diag, same_alias, '"./right"')
    assert snapshot(same_alias_before) == before
    assert snapshot(tree) == source_before

    # M022 order A: the portable helper is seen before the native adapter's
    # transitive helper import, so the conflict belongs to http.goose.
    mixed = tree / "Mixed.gsx"
    with_crlf(mixed, decoration_import)
    mixed_before = work / "mixed-output"
    shutil.copytree(portable_seed, mixed_before)
    before = snapshot(mixed_before)
    source_before = snapshot(tree)
    mixed_diag = compile_app(mixed, mixed_before, expect="GANDR-M022")
    http = tree / "http.goose"
    assert_location(mixed_diag, http, '"./helper"')
    assert snapshot(mixed_before) == before
    assert snapshot(tree) == source_before

    # M022 order B: native http is registered first, so the later portable
    # helper import in the caller is the conflicting source location.
    reverse = tree / "MixedReverse.gsx"
    reverse.write_text((FIXTURES / "Mixed.gsx").read_text().replace(
        'import helper from "./helper";\nimport http from "./http";',
        'import http from "./http";\nimport helper from "./helper";',
    ))
    with_crlf(reverse, decoration_import)
    reverse_before = work / "reverse-output"
    shutil.copytree(portable_seed, reverse_before)
    before = snapshot(reverse_before)
    source_before = snapshot(tree)
    reverse_diag = compile_app(reverse, reverse_before, expect="GANDR-M022")
    assert_location(reverse_diag, reverse, '"./helper"')
    assert snapshot(reverse_before) == before
    assert snapshot(tree) == source_before

    # The standalone async profile uses the same imported-module scanner.  A
    # valid one-package async baseline proves this is not an async admission
    # failure; the second alias must still be located in the async source.
    async_root = work / "async"
    async_root.mkdir()
    shutil.copytree(left, async_root / "left")
    shutil.copytree(right, async_root / "right")
    shutil.copytree(left, async_root / "left🪿")
    async_source = async_root / "App.gsx"
    async_source.write_text(
        'import helper from "./left🪿";\n'
        'extern async fn fetchNumber(id: i64) -> i64;\n'
        'async fn App(id: i64) -> i64 { let value = await fetchNumber(id); return value; }\n'
    )
    async_out = work / "async-output"
    async_args = [str(COMPILER), str(async_source), "--async",
                  "--support", str(ROOT / "examples/async/capabilities.goose"),
                  "--namespace", "package_identity_async_locations", "--out", str(async_out)]
    valid_async = subprocess.run(async_args, cwd=ROOT, env=ENV, text=True, capture_output=True)
    assert valid_async.returncode == 0, valid_async.stdout + valid_async.stderr
    async_before = snapshot(async_out)
    async_source.write_text(
        '// π 🪿\r\n'
        'import helper from "./left🪿"; import helper from "./right";\r\n'
        'extern async fn fetchNumber(id: i64) -> i64;\r\n'
        'async fn App(id: i64) -> i64 { let value = await fetchNumber(id); return value; }\r\n'
    )
    async_source_before = snapshot(async_root)
    async_bad = subprocess.run(
        async_args + ["--diagnostics", "json"], cwd=ROOT, env=ENV, text=True, capture_output=True,
    )
    assert async_bad.returncode != 0 and async_bad.stderr == "", async_bad.stdout + async_bad.stderr
    async_diag = json.loads(async_bad.stdout)
    assert async_diag["code"] == "GANDR-M020", async_diag
    assert async_diag["help"] == {"path": "docs/diagnostics/GANDR-M020.md"}, async_diag
    assert async_diag["hint"], async_diag
    assert async_diag["excerpt"]["text"] == async_source.read_text().splitlines()[1], async_diag
    assert async_diag["location"] is not None and async_diag["excerpt"] is not None, async_diag
    assert async_diag["location"]["file"] == str(async_source), async_diag
    assert async_diag["location"]["columnUnit"] == "unicode-codepoint", async_diag
    assert async_diag["location"]["line"] == 2, async_diag
    assert async_diag["location"]["column"] == async_source.read_text().splitlines()[1].index('"./right"') + 1, async_diag
    assert snapshot(async_out) == async_before
    assert snapshot(async_root) == async_source_before, async_source

print("PASS M020/M022 source locations, import-order provenance and output preservation")
