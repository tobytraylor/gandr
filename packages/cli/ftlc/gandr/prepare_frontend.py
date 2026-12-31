#!/usr/bin/env python3
"""Derive the FTLC Gandr frontend from the canonical gsxc source.

The generated Goose/C files belong under build/ftlc and are deliberately not
maintained as a second compiler source tree.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path


def derive(source: Path, repo: Path) -> str:
    text = source.read_text()
    replacements = {
        'import text from "../runtime/tasks/third_party/goose_text";': f'import text from {json.dumps(str(repo / "packages/runtime/tasks/third_party/goose_text"))};',
        'import guide_data from "../../build/compiler-guides";': f'import guide_data from {json.dumps(str(repo / "build/compiler-guides"))};',
        'import syntax from "../highlight";': f'import syntax from {json.dumps(str(repo / "packages/highlight"))};',
        'import common;': f'import common from {json.dumps(str(repo / "packages/compiler"))};',
    }
    for old, new in replacements.items():
        if old not in text:
            raise SystemExit(f"gsxc import anchor changed: {old}")
        text = text.replace(old, new, 1)
    compiler_root = repo / 'packages/compiler'
    for line in source.read_text().splitlines():
        if not line.startswith('import ') or not line.endswith(';') or ' from ' in line:
            continue
        name = line[len('import '):-1].strip()
        if name in {'std', 'os', 'common'} or not (compiler_root / f'{name}.goose').is_file():
            continue
        old = f'import {name};'
        if old not in text:
            raise SystemExit(f"gsxc import anchor changed: {old}")
        text = text.replace(old, f'import common.{name};', 1)
    anchor = 'fn ensure_directory(path: const u8[:]) {'
    if anchor not in text:
        raise SystemExit("gsxc anchor changed: ensure_directory")
    start = text.index(anchor)
    end = text.index('\n}', start) + 2
    text = text[:start] + 'fn ensure_directory(path: const u8[:]) {}' + text[end:]
    output_anchor = 'if !write_file_atomic(path, data) { gs::fail("cannot write compiler output"); }'
    if text.count(output_anchor) != 1:
        raise SystemExit('gsxc output hook anchor changed')
    text = text.replace(output_anchor,
                        'if !ftlc_gandr_write(path, data) { gs::fail("cannot capture compiler output"); }')
    text = text.replace('fn write_output(directory: const u8[:], name: const u8[:], data: const u8[:]) {',
                        'extern fn ftlc_gandr_write(path: const u8[:], data: const u8[:]) -> bool;\nfn write_output(directory: const u8[:], name: const u8[:], data: const u8[:]) {', 1)
    if text.count('fn main() {') != 1:
        raise SystemExit('gsxc main anchor changed')
    text = text.replace('fn main() {',
                        'export fn gandr_frontend_run() -> i32 { gandr_main(); return 0; }\nfn gandr_main() {', 1)
    if 'export fn gandr_frontend_run' not in text:
        raise SystemExit('gsxc anchor changed: main')
    text = text.rstrip() + '\nfn main() {}\n'
    return text


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--repo', type=Path, default=Path(__file__).resolve().parents[4])
    parser.add_argument('--source', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    source = args.source or args.repo / 'packages/compiler/gsxc.goose'
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(derive(source.resolve(), args.repo.resolve()))


if __name__ == '__main__':
    main()
