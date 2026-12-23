#!/usr/bin/env python3
"""Source-backed M001/M002 repairs, actual guide fences and native/Wasm output."""
from __future__ import annotations

import json
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WASM = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"


def run(command: list[str]) -> subprocess.CompletedProcess:
    result = subprocess.run(command, cwd=ROOT, text=True, capture_output=True)
    assert result.returncode == 0, result.stdout + result.stderr
    return result


def snapshot(directory: Path) -> dict[str, bytes]:
    return {str(p.relative_to(directory)): p.read_bytes() for p in directory.rglob("*") if p.is_file()}


def compile_app(app: Path, out: Path, bad_code: str = "", helper: Path | None = None, token: str = "") -> None:
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(app), "--namespace", "text_signatures", "--out", str(out), "--diagnostics", "json"], cwd=ROOT, text=True, capture_output=True)
    if not bad_code:
        assert result.returncode == 0, result.stdout + result.stderr
        return
    assert result.returncode != 0 and not result.stderr, result.stdout + result.stderr
    diagnostic = json.loads(result.stdout)
    assert diagnostic["code"] == bad_code, diagnostic
    assert diagnostic["help"] == {"path": f"docs/diagnostics/{bad_code}.md"}, diagnostic
    assert diagnostic["hint"], diagnostic
    assert helper is not None
    location = diagnostic["location"]
    assert Path(location["file"]).resolve() == helper.resolve(), diagnostic
    lines = helper.read_text().splitlines()
    line_index = next(i for i, line in enumerate(lines) if line.startswith("fn "))
    line = lines[line_index]
    start = line.index("->") if bad_code == "GANDR-M001" else line.index(":")
    assert location["line"] == line_index + 1, diagnostic
    assert location["column"] == line.index(token, start) + 1, diagnostic


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="gandr-text-signatures-", dir=ROOT / "build") as raw:
        work = Path(raw)
        tree = work / "text-signatures"
        shutil.copytree(ROOT / "examples/tooling/text-signatures", tree)
        out = work / "out"
        for relative in ("borrowed/borrowed.goose", "mutable/mutable.goose", "helpers/helpers.goose"):
            run([str(ROOT / "scripts/goose"), "check", str(tree / relative)])
        compile_app(tree / "Correct.gsx", out)
        probe = out / "probe.goose"
        probe.write_text(f'''import std;
import helpers from "{(tree / 'helpers').as_posix()}";
import text_signatures;
fn main() {{
    let state=text_signatures::initial(); assert(text_signatures::valid(state));
    var html:u8[>..]=[]; text_signatures::html(html,state);
    assert(find(html,"π &lt;🪿&gt;")>=0 && find(html,">7<")>=0);
    print("PASS imported text signature repair native/Wasm");
}}
''')
        native = out / "probe"
        run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(probe)])
        result = run([str(native)])
        assert "PASS imported text signature repair native/Wasm" in result.stdout
        run([str(WASM / "bin/goosew"), str(probe), "--stdlib", str(WASM / "stdlib-web"), "-O2", "-o", str(out / "probe.wasm")])
        print(run(["node", str(ROOT / "tests/imported_text_signature_guides.mjs"), str(out)]).stdout.strip())
        before = snapshot(out)
        for app_name, relative, code, token in (
            ("Borrowed.gsx", "borrowed/borrowed.goose", "GANDR-M001", "const"),
            ("Mutable.gsx", "mutable/mutable.goose", "GANDR-M002", "u8"),
        ):
            helper = tree / relative
            # Caller padding and Unicode in a CRLF helper must not shift its
            # own diagnostic token to a caller offset.
            helper.write_bytes(b"// Unicode: \xcf\x80 \xf0\x9f\xaa\xbf\r\n" + helper.read_bytes().replace(b"\n", b"\r\n"))
            compile_app(tree / app_name, out, code, helper, token)
            assert snapshot(out) == before

        for index, signature in enumerate(("value: u8[>..]", "value: const u16[:]")):
            case = work / f"extra-{index}"; case.mkdir()
            helper = case / "helpers.goose"
            helper.write_text(f"namespace helpers;\nfn length({signature}) -> i64 {{ return value.len; }}\n")
            run([str(ROOT / "scripts/goose"), "check", str(helper)])
            app = case / "App.gsx"; app.write_text('import helpers from "./helpers"; fn App(){return <p/>;}\n')
            compile_app(app, out, "GANDR-M002", helper, "const" if "const" in signature else "u8")
            assert snapshot(out) == before

        for code in ("GANDR-M001", "GANDR-M002"):
            bodies = re.findall(r"```goose[^\n]*\n(.*?)```", (ROOT / f"docs/diagnostics/{code}.md").read_text(), re.DOTALL)
            assert len(bodies) == 2, (code, len(bodies))
            for index, body in enumerate(bodies):
                case = work / f"{code}-{index}"; case.mkdir()
                helper = case / "helpers.goose"; helper.write_text(body)
                run([str(ROOT / "scripts/goose"), "check", str(helper)])
                name = "copy" if code == "GANDR-M001" else "length"
                app = case / "App.gsx"; app.write_text(f'import helpers from "./helpers"; fn App(){{return <p>{{helpers::{name}("π 🪿")}}</p>;}}\n')
                compile_app(app, case / "out", code if index == 0 else "", helper, "const" if code == "GANDR-M001" else "u8")
    print("PASS M001/M002 native/Wasm Unicode repair, exact locations, output preservation and actual guide fences")


if __name__ == "__main__":
    main()
