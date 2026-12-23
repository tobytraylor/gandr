#!/usr/bin/env python3
"""Execute the source fences in the M009/M010 imported-record guides."""
from __future__ import annotations

import json
import re
import subprocess
import tempfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def fences(path: Path, language: str) -> list[str]:
    pattern = re.compile(rf"```{language}[^\n]*\n(.*?)```", re.DOTALL)
    return pattern.findall(path.read_text())


def run_guide(code: str, expected: str, work: Path, bad: bool) -> None:
    project = work / (expected + ("-bad" if bad else "-correct"))
    helpers = project / "helpers"
    helpers.mkdir(parents=True)
    helper = helpers / "helpers.goose"
    helper.write_text(code)
    app = project / "App.gsx"
    app.write_text(
        'import helpers from "./helpers";\n'
        'fn App() {\n'
        '    let value = helpers::Profile { count: 1, label: "ready" };\n'
        '    return <p>{value.count}</p>;\n'
        '}\n'
        if expected == "GANDR-M009"
        else 'import helpers from "./helpers";\n'
        'fn App() { return <p>marker</p>; }\n'
    )
    checked = subprocess.run(
        [str(ROOT / "scripts/goose"), "check", str(helper)],
        cwd=ROOT, text=True, capture_output=True,
    )
    assert checked.returncode == 0, checked.stdout + checked.stderr
    result = subprocess.run(
        [str(ROOT / "scripts/gsxc"), str(app), "--namespace", "guide_example",
         "--out", str(project / "out"), "--diagnostics", "json"],
        cwd=ROOT, text=True, capture_output=True,
    )
    if bad:
        assert result.returncode != 0 and not result.stderr, result.stdout + result.stderr
        diagnostic = json.loads(result.stdout)
        assert diagnostic["code"] == expected, diagnostic
        assert diagnostic["help"] == {"path": f"docs/diagnostics/{expected}.md"}, diagnostic
    else:
        assert result.returncode == 0, result.stdout + result.stderr
        generated = project / "out" / "guide_example.goose"
        assert generated.exists(), result.stdout + result.stderr


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="imported-record-guide-examples-", dir=ROOT / "build") as raw:
        work = Path(raw)
        for guide in ("GANDR-M009", "GANDR-M010"):
            assert len(fences(ROOT / "docs/diagnostics" / (guide + ".md"), "goose")) == 2, guide
        for code, expected in zip(
            fences(ROOT / "docs/diagnostics/GANDR-M009.md", "goose"),
            ("GANDR-M009", "GANDR-M009"),
        ):
            run_guide(code, expected, work, bad=(code.find("u8[16]") >= 0))
        for code, expected in zip(
            fences(ROOT / "docs/diagnostics/GANDR-M010.md", "goose"),
            ("GANDR-M010", "GANDR-M010"),
        ):
            run_guide(code, expected, work, bad=("struct Marker {}" in code))
    print("PASS extracted M009/M010 guide fences, Goose checks, and diagnostics")


if __name__ == "__main__":
    main()
