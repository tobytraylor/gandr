#!/usr/bin/env python3
"""Direct Goose import provenance after earlier imports in three inputs."""
from pathlib import Path
import json
import shutil
import subprocess
import tempfile

from imported_helper_import_guides import ROOT, WASM, run, snapshot

SOURCE = ROOT / "examples/tooling/direct-helper-imports"
SUPPORT = ROOT / "examples/async/capabilities.goose"


def compile_app(app, out, extra=()):
    return subprocess.run([
        str(ROOT / "scripts/gsxc"), str(app), "--namespace", "direct_helper_paths",
        "--out", str(out), "--diagnostics", "json", *map(str, extra),
    ], cwd=ROOT, text=True, capture_output=True)


def reject(app, out, owner, token, extra=()):
    before = snapshot(out)
    result = compile_app(app, out, extra)
    assert result.returncode != 0 and not result.stderr, result.stdout + result.stderr
    record = json.loads(result.stdout)
    assert record["code"] == "GANDR-M018", record
    assert record["help"] == {"path": "docs/diagnostics/GANDR-M018.md"}, record
    assert Path(record["location"]["file"]).resolve() == owner.resolve(), record
    lines = owner.read_text().splitlines()
    line = next(i for i, value in enumerate(lines) if token in value)
    column = lines[line].index(token) + 1
    assert record["location"]["line"] == line + 1, record
    assert record["location"]["column"] == column, record
    assert record["location"]["columnUnit"] == "unicode-codepoint", record
    assert record["excerpt"] == {"text": lines[line], "caretColumn": column,
                                  "columnUnit": "unicode-codepoint"}, record
    assert snapshot(out) == before


def main():
    with tempfile.TemporaryDirectory(prefix="direct-helper-paths-", dir=ROOT / "build") as raw:
        work = Path(raw)
        tree = work / "source"
        shutil.copytree(SOURCE, tree)
        out = work / "out"
        result = compile_app(tree / "Correct.gsx", out)
        assert result.returncode == 0, result.stdout + result.stderr
        probe = out / "probe.goose"
        probe.write_text(f'''import std;
import helpers from "{tree / 'helpers'}";
import direct_helper_paths;
fn main() {{
    let state = direct_helper_paths::initial(); assert(direct_helper_paths::valid(state));
    var html: u8[>..] = []; direct_helper_paths::html(html, state);
    assert(find(html, ">42<") >= 0); print("PASS portable helper import correction");
}}
''')
        run([ROOT / "scripts/goose", "build", "--debug", "-o", out / "probe", probe])
        assert "PASS portable helper import correction" in run([out / "probe"]).stdout
        run([WASM / "bin/goosew", probe, "--stdlib", WASM / "stdlib-web", "-O2", "-o", out / "probe.wasm"])
        print(run(["node", ROOT / "tests/imported_helper_import_guides.mjs", out / "probe.wasm"]).stdout.strip())

        for name, token in (("Missing.gsx", '"./absent"'), ("Absolute.gsx", '"/not-a-project-helper"')):
            owner = tree / name
            owner.write_bytes("// π 🪿\r\n".encode() + owner.read_bytes().replace(b"\n", b"\r\n"))
            reject(owner, out, owner, token)
        owner = tree / "Missing.gsx"
        owner.write_text(owner.read_text().replace('"./absent"', '"absent"'))
        reject(owner, out, owner, '"absent"')
        owner.write_text(owner.read_text().replace('import absent from "absent";\n', ""))
        repaired = compile_app(owner, work / "repaired")
        assert repaired.returncode == 0, repaired.stdout + repaired.stderr

        for name, view in (("Async.gsx", False), ("Functions.gsx", True)):
            owner = tree / name
            original = owner.read_text()
            positive = original.replace('import absent from "./absent";\n', "")
            owner.write_text(positive)
            app = tree / "View.gsx" if view else owner
            extra = ["--async-view", "--functions", owner, "--support", SUPPORT] if view else ["--async", "--support", SUPPORT]
            profile_out = work / ("view-out" if view else "async-out")
            result = compile_app(app, profile_out, extra)
            assert result.returncode == 0, result.stdout + result.stderr
            owner.write_bytes("// π 🪿\r\n".encode() + original.replace("\n", "\r\n").encode())
            reject(app, profile_out, owner, '"./absent"', extra)
            owner.write_text(owner.read_text().replace('"./absent"', '"/not-a-project-helper"'))
            reject(app, profile_out, owner, '"/not-a-project-helper"', extra)
            owner.write_text(positive)
            repaired = compile_app(app, profile_out, extra)
            assert repaired.returncode == 0, repaired.stdout + repaired.stderr
    print("PASS direct helper paths: native/Wasm repair, three input profiles, original owner/token and retained output")


if __name__ == "__main__":
    main()
