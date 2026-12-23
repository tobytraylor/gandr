#!/usr/bin/env python3
"""Exercise the source-backed M016/M017 diagnostic guide examples."""
from __future__ import annotations

import json
import re
import subprocess
import tempfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def fences(path: Path, language: str) -> list[str]:
    return re.findall(rf"```{language}[^\n]*\n(.*?)```", path.read_text(), re.DOTALL)


def run_json(app: Path, out: Path) -> dict:
    result = subprocess.run(
        [str(ROOT / "scripts/gsxc"), str(app), "--namespace", "package_guide",
         "--out", str(out), "--diagnostics", "json"],
        cwd=ROOT, text=True, capture_output=True,
    )
    assert result.returncode != 0 and not result.stderr, result.stdout + result.stderr
    return json.loads(result.stdout)


def assert_help(diagnostic: dict, code: str, helper: Path) -> None:
    assert diagnostic["code"] == code, diagnostic
    assert diagnostic["help"] == {"path": f"docs/diagnostics/{code}.md"}, diagnostic
    assert Path(diagnostic["location"]["file"]).resolve() == helper.resolve(), diagnostic
    assert diagnostic["location"]["line"] >= 1, diagnostic
    assert diagnostic["location"]["column"] >= 1, diagnostic


def check_helper(helper: Path) -> None:
    result = subprocess.run(
        [str(ROOT / "scripts/goose"), "check", str(helper)],
        cwd=ROOT, text=True, capture_output=True,
    )
    assert result.returncode == 0, result.stdout + result.stderr


def main() -> None:
    m016 = ROOT / "docs/diagnostics/GANDR-M016.md"
    m017 = ROOT / "docs/diagnostics/GANDR-M017.md"
    m016_goose = fences(m016, "goose")
    m016_gsx = fences(m016, "gsx")
    m017_goose = fences(m017, "goose")
    assert len(m016_goose) == 2 and len(m016_gsx) == 1, (len(m016_goose), len(m016_gsx))
    assert len(m017_goose) == 1, len(m017_goose)

    with tempfile.TemporaryDirectory(prefix="imported-package-guide-", dir=ROOT / "build") as raw:
        work = Path(raw)

        m016_bad = work / "m016-bad"; m016_bad.mkdir()
        bad_helper = m016_bad / "helpers.goose"; bad_helper.write_text(m016_goose[0])
        bad_app = m016_bad / "App.gsx"; bad_app.write_text(m016_gsx[0])
        check_helper(bad_helper)
        assert_help(run_json(bad_app, m016_bad / "out"), "GANDR-M016", bad_helper)

        m016_good = work / "m016-good"; m016_good.mkdir()
        good_helper = m016_good / "helpers.goose"; good_helper.write_text(m016_goose[1])
        good_app = m016_good / "App.gsx"; good_app.write_text(m016_gsx[0])
        check_helper(good_helper)
        good = subprocess.run(
            [str(ROOT / "scripts/gsxc"), str(good_app), "--namespace", "package_guide",
             "--out", str(m016_good / "out")],
            cwd=ROOT, text=True, capture_output=True,
        )
        assert good.returncode == 0, good.stdout + good.stderr

        for sidecar in (True, False):
            package = work / ("m017-bad" if sidecar else "m017-good"); package.mkdir()
            helper = package / "helpers.goose"; helper.write_text(m017_goose[0])
            app = package / "App.gsx"; app.write_text(m016_gsx[0])
            check_helper(helper)
            if sidecar:
                (package / "helpers.build").write_text("c_sources=[];\n")
                assert_help(run_json(app, package / "out"), "GANDR-M017", helper)
            else:
                result = subprocess.run(
                    [str(ROOT / "scripts/gsxc"), str(app), "--namespace", "package_guide",
                     "--out", str(package / "out")],
                    cwd=ROOT, text=True, capture_output=True,
                )
                assert result.returncode == 0, result.stdout + result.stderr
    print("PASS extracted M016/M017 package guide fences and exact diagnostics")


if __name__ == "__main__":
    main()
