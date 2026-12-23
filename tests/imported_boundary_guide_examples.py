#!/usr/bin/env python3
"""Extracted M011/M013 imported-module guide fence coverage."""
from __future__ import annotations

import json
import re
import subprocess
import tempfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def goose_fences(path: Path) -> list[str]:
    return re.findall(r"```goose[^\n]*\n(.*?)```", path.read_text(), re.DOTALL)


def app_for(code: str, diagnostic: str) -> str:
    if diagnostic == "GANDR-M011" and "struct Wide {" in code and "left: Left" in code:
        return """import helpers from "./helpers";
fn App() {
    let value = helpers::Wide {
        left: helpers::Left { a: 1, b: 2, c: 3, d: 4, e: 5 },
        right: helpers::Right { f: 6, g: 7, h: 8, i: 9 }
    };
    let score = helpers::score(value);
    return <p>{score}</p>;
}
"""
    if diagnostic == "GANDR-M011":
        return 'import helpers from "./helpers";\nfn App() { return <p>{helpers::score(helpers::Wide {})}</p>; }\n'
    return 'import helpers from "./helpers";\nfn App() { let value = helpers::use(45); return <p>{value}</p>; }\n'


def run_fence(code: str, diagnostic: str, work: Path, bad: bool) -> None:
    project = work / (diagnostic + ("-bad" if bad else "-correct"))
    helpers = project / "helpers"
    helpers.mkdir(parents=True)
    helper = helpers / "helpers.goose"
    helper.write_text(code)
    app = project / "App.gsx"
    app.write_text(app_for(code, diagnostic))
    checked = subprocess.run(
        [str(ROOT / "scripts/goose"), "check", str(helper)],
        cwd=ROOT, text=True, capture_output=True,
    )
    assert checked.returncode == 0, checked.stdout + checked.stderr
    result = subprocess.run(
        [str(ROOT / "scripts/gsxc"), str(app), "--namespace", "boundary_guide",
         "--out", str(project / "out"), "--diagnostics", "json"],
        cwd=ROOT, text=True, capture_output=True,
    )
    if bad:
        assert result.returncode != 0 and not result.stderr, result.stdout + result.stderr
        diagnostic_json = json.loads(result.stdout)
        assert diagnostic_json["code"] == diagnostic, diagnostic_json
        assert diagnostic_json["help"] == {"path": f"docs/diagnostics/{diagnostic}.md"}, diagnostic_json
    else:
        assert result.returncode == 0, result.stdout + result.stderr
        assert (project / "out" / "boundary_guide.goose").exists()


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="imported-boundary-guide-examples-", dir=ROOT / "build") as raw:
        work = Path(raw)
        for diagnostic in ("GANDR-M011", "GANDR-M013"):
            fences = goose_fences(ROOT / "docs/diagnostics" / (diagnostic + ".md"))
            assert len(fences) == 2, (diagnostic, len(fences))
            run_fence(fences[0], diagnostic, work, bad=True)
            run_fence(fences[1], diagnostic, work, bad=False)
    print("PASS extracted M011/M013 guide fences and exact diagnostics")


if __name__ == "__main__":
    main()
