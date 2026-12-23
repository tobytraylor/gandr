#!/usr/bin/env python3
"""Check the actual M005/M006 guide fences in imported-helper contexts."""
from __future__ import annotations

import json
import re
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="helper-body-guides-", dir=ROOT / "build") as raw:
        work = Path(raw)
        for code in ("GANDR-M005", "GANDR-M006"):
            bodies = re.findall(r"```goose[^\n]*\n(.*?)```", (ROOT / f"docs/diagnostics/{code}.md").read_text(), re.DOTALL)
            assert len(bodies) == 2, (code, len(bodies))
            for index, body in enumerate(bodies):
                case = work / f"{code}-{index}"
                case.mkdir()
                helper = case / "helpers.goose"
                helper.write_text(body)
                app = case / "App.gsx"
                expression = 'helpers::addOne(1)' if code == "GANDR-M005" else 'helpers::copy("π 🪿")'
                app.write_text(f'import helpers from "./helpers"; fn App(){{return <p>{{{expression}}}</p>;}}\n')
                # The bad M005 body is deliberately incomplete. The bad M006
                # body is rejected by Gandr before ordinary helper lowering;
                # it makes no claim that compile(value) is valid Goose.
                if index == 1:
                    checked = subprocess.run([str(ROOT / "scripts/goose"), "check", str(helper)], cwd=ROOT, text=True, capture_output=True)
                    assert checked.returncode == 0, checked.stdout + checked.stderr
                result = subprocess.run([str(ROOT / "scripts/gsxc"), str(app), "--namespace", "body_guide", "--out", str(case / "out"), "--diagnostics", "json"], cwd=ROOT, text=True, capture_output=True)
                if index == 0:
                    assert result.returncode != 0 and not result.stderr, result.stdout + result.stderr
                    diagnostic = json.loads(result.stdout)
                    assert diagnostic["code"] == code, diagnostic
                    assert diagnostic["help"] == {"path": f"docs/diagnostics/{code}.md"}, diagnostic
                    assert Path(diagnostic["location"]["file"]).resolve() == helper.resolve(), diagnostic
                else:
                    assert result.returncode == 0, result.stdout + result.stderr
                    assert (case / "out/body_guide.goose").is_file()
    print("PASS actual M005/M006 guide fences and matched helper contexts")


if __name__ == "__main__":
    main()
