#!/usr/bin/env python3
"""Validate the source fence and failure atomicity of the guide generator.

This deliberately uses a small, independent source root.  The first-party
compiler/tooling directories are symlinked read-only so the generator can
fingerprint its inputs without copying toolchains into the fixture.
"""
from __future__ import annotations

import json
import os
from pathlib import Path
import shutil
import subprocess
import time


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/compiler-guide-generation-checks"
TEMP = OUT / "temp"
SOURCE = TEMP / "source"
GENERATED = TEMP / "generated"
GSGUIDE = Path(os.environ.get("GANDR_GUIDE_GENERATOR", ROOT / "build/gsguide"))

CARD_FILES = ("start.md", "profiles.md", "reactivity.md", "diagnostics.md")
DIAGNOSTICS = ("GSX001.md", "GANDR-R001.md", "GANDR-R002.md")
SNIPPETS = ("Counter.gsx", "Derived.gsx", "Effect.gsx")


def files(root: Path) -> dict[str, bytes]:
    return {
        p.relative_to(root).as_posix(): p.read_bytes()
        for p in root.rglob("*")
        if p.is_file()
    }


def output_mtimes(root: Path) -> dict[str, int]:
    return {
        p.relative_to(root).as_posix(): p.stat().st_mtime_ns
        for p in root.rglob("*")
        if p.is_file()
    }


def copy_input(relative: str) -> None:
    source = ROOT / relative
    target = SOURCE / relative
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, target)


def setup() -> None:
    if TEMP.exists():
        shutil.rmtree(TEMP)
    SOURCE.mkdir(parents=True)
    for relative in ("docs/guide/catalog.json", "docs/examples.json"):
        copy_input(relative)
    for name in CARD_FILES:
        copy_input(f"docs/guide/{name}")
    for name in DIAGNOSTICS:
        copy_input(f"docs/diagnostics/{name}")
    for name in SNIPPETS:
        copy_input(f"website/snippets/{name}")
    for directory in ("packages", "tools", "scripts", ".tools"):
        (SOURCE / directory).symlink_to(ROOT / directory, target_is_directory=True)


def run_generator(expect_success: bool = True) -> subprocess.CompletedProcess[bytes]:
    result = subprocess.run(
        [str(GSGUIDE), str(SOURCE), str(GENERATED)],
        cwd=ROOT,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        timeout=120,
    )
    if expect_success:
        assert result.returncode == 0, result.stdout.decode(errors="replace") + result.stderr.decode(errors="replace")
    else:
        assert result.returncode != 0, "invalid guide input was accepted"
    return result


def manifest() -> dict:
    path = GENERATED / "manifest.json"
    assert path.is_file(), f"missing guide manifest: {path}"
    value = json.loads(path.read_text())
    assert value.get("format") == 1, value
    for field in ("compilerBuildId", "guideSetHash"):
        assert len(value.get(field, "")) == 64, value
    return value


def catalog() -> Path:
    return SOURCE / "docs/guide/catalog.json"


def mutate_catalog(mutator) -> None:
    path = catalog()
    value = json.loads(path.read_text())
    mutator(value)
    path.write_text(json.dumps(value, indent=2) + "\n")


def restore_pristine() -> None:
    shutil.rmtree(SOURCE / "docs/guide")
    for name in ("catalog.json", *CARD_FILES):
        copy_input(f"docs/guide/{name}")


def reject_case(name: str, mutator) -> None:
    restore_pristine()
    before = files(GENERATED)
    mutate_catalog(mutator)
    result = run_generator(expect_success=False)
    after = files(GENERATED)
    assert after == before, f"{name}: generator changed output after rejection"
    assert result.stderr or result.stdout, f"{name}: rejection had no diagnostic"


def main() -> None:
    if not GSGUIDE.is_file() or not os.access(GSGUIDE, os.X_OK):
        raise AssertionError(f"missing guide generator: {GSGUIDE}")
    OUT.mkdir(parents=True, exist_ok=True)
    setup()
    run_generator()
    first = manifest()
    first_files = files(GENERATED)
    first_mtimes = output_mtimes(GENERATED)
    cards = GENERATED / "cards"
    assert cards.is_dir(), "generator emitted no cards directory"
    first_cards = {
        p.relative_to(cards).as_posix(): p.read_bytes()
        for p in cards.rglob("*") if p.is_file()
    }
    assert first_cards, "generator emitted no card bodies"
    time.sleep(0.02)
    run_generator()
    assert files(GENERATED) == first_files, "regeneration changed deterministic bytes"
    assert output_mtimes(GENERATED) == first_mtimes, "unchanged regeneration rewrote output"

    # A metadata-only edit changes identity but not rendered card bodies.
    mutate_catalog(lambda value: value["topics"][0].__setitem__("title", "Start here"))
    run_generator()
    metadata = manifest()
    assert metadata["guideSetHash"] != first["guideSetHash"]
    assert metadata["compilerBuildId"] != first["compilerBuildId"]
    cards = GENERATED / "cards"
    before_cards = {
        p.relative_to(cards).as_posix(): p.read_bytes()
        for p in cards.rglob("*") if p.is_file()
    }
    assert before_cards == first_cards, "metadata edit changed card bodies"
    restore_pristine()

    # Source-backed example edits invalidate the guide set, then are discarded.
    snippet = SOURCE / "website/snippets/Counter.gsx"
    original = snippet.read_bytes()
    snippet.write_bytes(original + b"\n")
    run_generator()
    assert manifest()["guideSetHash"] != first["guideSetHash"]
    snippet.write_bytes(original)

    reject_case("duplicate-id", lambda value: value["topics"].append(dict(value["topics"][0])))
    reject_case("reserved-list", lambda value: value["topics"].__setitem__(0, {**value["topics"][0], "id": "list"}))
    reject_case("missing-start", lambda value: value.__setitem__("topics", [t for t in value["topics"] if t["id"] != "start"]))
    reject_case("oversized-card", lambda value: (SOURCE / "docs/guide/start.md").write_bytes(b"x" * 8193))
    reject_case("invalid-utf8", lambda value: (SOURCE / "docs/guide/start.md").write_bytes(b"# bad\xff\n"))
    reject_case("path-traversal", lambda value: value["topics"][0].__setitem__("file", "../outside.md"))
    reject_case("unknown-field", lambda value: value["topics"][0].__setitem__("unexpected", True))
    print("PASS compiler guide generation validation")


if __name__ == "__main__":
    main()
