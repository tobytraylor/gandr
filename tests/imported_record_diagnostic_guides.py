#!/usr/bin/env python3
"""Source-backed M009/M010 imported-record guides and valid UTF-8 proof."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE_ROOT = ROOT / "examples/tooling/imported-record-diagnostics"
GOOSE_WASM = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"


def snapshot(path: Path) -> dict[str, bytes]:
    return {str(p.relative_to(path)): p.read_bytes() for p in path.rglob("*") if p.is_file()}


def compile_json(source: Path, out: Path) -> dict:
    result = subprocess.run(
        [str(ROOT / "scripts/gsxc"), str(source), "--namespace", "imported_record_diagnostics", "--out", str(out), "--diagnostics", "json"],
        cwd=ROOT, text=True, capture_output=True,
    )
    assert result.returncode != 0 and not result.stderr, result.stdout + result.stderr
    return json.loads(result.stdout)


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="gandr-imported-record-guides-", dir=ROOT / "build") as raw:
        work = Path(raw)
        tree = work / "imported-record-diagnostics"
        shutil.copytree(SOURCE_ROOT, tree)
        out = work / "out"
        correct = tree / "Correct.gsx"
        good = subprocess.run(
            [str(ROOT / "scripts/gsxc"), str(correct), "--namespace", "imported_record_diagnostics", "--out", str(out)],
            cwd=ROOT, text=True, capture_output=True,
        )
        assert good.returncode == 0, good.stdout + good.stderr
        goose_check = subprocess.run([str(ROOT / "scripts/goose"), "check", str(tree / "profiles" / "profiles.goose")], cwd=ROOT, text=True, capture_output=True)
        assert goose_check.returncode == 0, goose_check.stdout + goose_check.stderr
        for helper in (tree / "bad-text" / "bad_text.goose", tree / "empty" / "empty.goose"):
            checked = subprocess.run([str(ROOT / "scripts/goose"), "check", str(helper)], cwd=ROOT, text=True, capture_output=True)
            assert checked.returncode == 0, checked.stdout + checked.stderr
        fixture = out / "conformance.goose"
        fixture.write_text(f'''import std;
import os;
import profiles from "{(tree / "profiles").as_posix()}";
import imported_record_diagnostics;
fn main() {{
    let state = imported_record_diagnostics::initial();
    assert(imported_record_diagnostics::valid(state));
    var html:u8[>..]=[]; imported_record_diagnostics::html(html,state);
    assert(find(html,"π 🪿")>=0 && find(html,"42")>=0);
    let image:imported_record_diagnostics::State[1]=[state];
    let argv=args(); assert(write_file(argv[1],to_bytes(image))); assert(write_file(argv[2],html));
    print("PASS imported-record diagnostic guide native");
}}
''')
        native = out / "conformance"
        subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, check=True)
        native_run = subprocess.run([str(native), str(out / "state.bin"), str(out / "initial.html")], cwd=ROOT, text=True, capture_output=True)
        assert native_run.returncode == 0 and "PASS imported-record diagnostic guide native" in native_run.stdout, native_run.stdout + native_run.stderr

        portable = out / "portable_probe.goose"
        portable.write_text(f'''import std;
import profiles from "{(tree / "profiles").as_posix()}";
import imported_record_diagnostics;
fn main() {{
    let state = imported_record_diagnostics::initial();
    assert(imported_record_diagnostics::valid(state));
    var html:u8[>..]=[]; imported_record_diagnostics::html(html,state);
    assert(find(html,"π 🪿")>=0 && find(html,"42")>=0);
    print("PASS imported-record diagnostic guide Wasm");
}}
''')
        subprocess.run([str(GOOSE_WASM / "bin/goosew"), str(portable), "--stdlib", str(GOOSE_WASM / "stdlib-web"), "-O2", "-o", str(out / "probe.wasm")], cwd=ROOT, check=True)
        subprocess.run(["node", str(ROOT / "tests/imported_record_diagnostic_guides.mjs"), str(out)], cwd=ROOT, check=True)
        before = snapshot(out)

        for name, expected_code, expected_file, expected_line in (
            ("BadText.gsx", "GANDR-M009", "bad_text.goose", 3),
            ("Empty.gsx", "GANDR-M010", "empty.goose", 3),
        ):
            diagnostic = compile_json(tree / name, out)
            assert diagnostic["code"] == expected_code, diagnostic
            assert diagnostic["help"] == {"path": f"docs/diagnostics/{expected_code}.md"}, diagnostic
            assert diagnostic["location"]["file"].endswith(expected_file), diagnostic
            assert diagnostic["location"]["line"] == expected_line, diagnostic
            helper = tree / ("bad-text/bad_text.goose" if expected_code == "GANDR-M009" else "empty/empty.goose")
            token = "u8" if expected_code == "GANDR-M009" else "Profile"
            assert Path(diagnostic["location"]["file"]).resolve() == helper.resolve(), diagnostic
            assert diagnostic["location"]["column"] == helper.read_text().splitlines()[expected_line - 1].index(token) + 1, diagnostic
            assert diagnostic["location"]["columnUnit"] == "unicode-codepoint", diagnostic
            assert snapshot(out) == before, f"{name} changed the last valid generated output"

        oversized_dir = tree / "oversized"
        oversized_dir.mkdir()
        oversized = oversized_dir / "oversized.goose"
        oversized.write_text("namespace oversized;\nstruct Profile { label: u8[..257] }\n")
        oversized_app = tree / "Oversized.gsx"
        oversized_app.write_text('import oversized from "./oversized"; fn App(){ return <p/>; }\n')
        diagnostic = compile_json(oversized_app, out)
        assert diagnostic["code"] == "GANDR-M009", diagnostic
        assert "1 through 256" in diagnostic["hint"], diagnostic
        assert snapshot(out) == before, "oversized text capacity changed the last valid generated output"

        unsupported = tree / "unsupported"
        unsupported.mkdir()
        (unsupported / "unsupported.goose").write_text("namespace unsupported;\nstruct Profile { value: f64 }\n")
        unsupported_app = tree / "Unsupported.gsx"
        unsupported_app.write_text('import unsupported from "./unsupported"; fn App(){ return <p/>; }\n')
        diagnostic = compile_json(unsupported_app, out)
        assert diagnostic["code"] == "GANDR-M009", diagnostic
        assert diagnostic["help"] == {"path": "docs/diagnostics/GANDR-M009.md"}, diagnostic
        assert snapshot(out) == before, "unsupported field type changed the last valid generated output"

    print("PASS imported-record M009/M010 guides, native/Wasm UTF-8 proof, and output preservation")


if __name__ == "__main__":
    main()
