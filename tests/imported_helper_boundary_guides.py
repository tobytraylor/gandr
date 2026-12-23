#!/usr/bin/env python3
"""M011/M013 imported-helper boundary guides and valid nested-record proof."""
from __future__ import annotations

import json
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE_ROOT = ROOT / "examples/tooling/import-boundaries"
WASM_TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"


def snapshot(path: Path) -> dict[str, bytes]:
    return {str(p.relative_to(path)): p.read_bytes() for p in path.rglob("*") if p.is_file()}


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="gandr-import-boundaries-", dir=ROOT / "build") as raw:
        work = Path(raw); tree = work / "import-boundaries"; shutil.copytree(SOURCE_ROOT, tree); out = work / "out"
        for helper in (tree / "wide" / "wide.goose", tree / "ffi" / "ffi.goose", tree / "portable" / "portable.goose"):
            checked = subprocess.run([str(ROOT / "scripts/goose"), "check", str(helper)], cwd=ROOT, text=True, capture_output=True)
            assert checked.returncode == 0, checked.stdout + checked.stderr

        good = subprocess.run([str(ROOT / "scripts/gsxc"), str(tree / "Correct.gsx"), "--namespace", "import_boundaries", "--out", str(out)], cwd=ROOT, text=True, capture_output=True)
        assert good.returncode == 0, good.stdout + good.stderr
        fixture = out / "native_probe.goose"
        fixture.write_text(f'''import std;
import os;
import portable from "{(tree / "portable").as_posix()}";
import import_boundaries;
fn main() {{
    let state=import_boundaries::initial(); assert(import_boundaries::valid(state)); var html:u8[>..]=[]; import_boundaries::html(html,state);
    assert(find(html,"46")>=0); let argv=args(); assert(write_file(argv[1],to_bytes([state]))); assert(write_file(argv[2],html));
    print("PASS imported helper boundary native");
}}
''')
        native = out / "native_probe"
        subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, check=True)
        result = subprocess.run([str(native), str(out / "state.bin"), str(out / "initial.html")], cwd=ROOT, text=True, capture_output=True)
        assert result.returncode == 0 and "PASS imported helper boundary native" in result.stdout, result.stdout + result.stderr
        portable = out / "portable_probe.goose"
        portable.write_text(f'''import std;
import portable from "{(tree / "portable").as_posix()}";
import import_boundaries;
fn main() {{ let state=import_boundaries::initial(); assert(import_boundaries::valid(state)); var html:u8[>..]=[]; import_boundaries::html(html,state); assert(find(html,"46")>=0); print("PASS imported helper boundary Wasm"); }}
''')
        subprocess.run([str(WASM_TOOL / "bin/goosew"), str(portable), "--stdlib", str(WASM_TOOL / "stdlib-web"), "-O2", "-o", str(out / "probe.wasm")], cwd=ROOT, check=True)
        subprocess.run(["node", str(ROOT / "tests/imported_helper_boundary_guides.mjs"), str(out)], cwd=ROOT, check=True)
        before = snapshot(out)

        for name, code, helper_file, line, marker in (
            ("Wide.gsx", "GANDR-M011", "wide.goose", 3, "at or below eight fields"),
            ("Extern.gsx", "GANDR-M013", "ffi.goose", 3, "native-only module"),
        ):
            result = subprocess.run([str(ROOT / "scripts/gsxc"), str(tree / name), "--namespace", "import_boundaries", "--out", str(out), "--diagnostics", "json"], cwd=ROOT, text=True, capture_output=True)
            assert result.returncode != 0 and not result.stderr, result.stdout + result.stderr
            diagnostic = json.loads(result.stdout)
            assert diagnostic["code"] == code, diagnostic
            assert diagnostic["help"] == {"path": f"docs/diagnostics/{code}.md"}, diagnostic
            assert diagnostic["location"]["file"].endswith(helper_file), diagnostic
            assert diagnostic["location"]["line"] == line, diagnostic
            helper = tree / ("wide/wide.goose" if code == "GANDR-M011" else "ffi/ffi.goose")
            token = "Wide" if code == "GANDR-M011" else "extern"
            assert Path(diagnostic["location"]["file"]).resolve() == helper.resolve(), diagnostic
            assert diagnostic["location"]["column"] == helper.read_text().splitlines()[line - 1].index(token) + 1, diagnostic
            assert diagnostic["location"]["columnUnit"] == "unicode-codepoint", diagnostic
            assert marker in diagnostic["hint"], diagnostic
            assert snapshot(out) == before, f"{name} changed the last valid output"
    print("PASS M011/M013 imported helper boundaries, native/Wasm proof and output preservation")


if __name__ == "__main__":
    main()
