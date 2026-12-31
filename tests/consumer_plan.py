#!/usr/bin/env python3
"""Focused proof for the Goose-owned consumer build-plan command.

This is contributor-side orchestration only; the command under test is the
compiled Goose developer tool and does not invoke Python for plan generation.
"""
from __future__ import annotations

import hashlib
import json
import os
import subprocess
import tempfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def run(*args: str, env: dict[str, str] | None = None) -> str:
    result = subprocess.run(
        args,
        cwd=ROOT,
        env=env,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    assert result.returncode == 0, result.stderr or result.stdout
    return result.stdout


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="gandr-consumer-plan-") as tmp:
        project = Path(tmp) / "app"
        run(str(ROOT / "scripts/gandr"), "new", str(project))
        assert (project / "build.goose").is_file()
        # No authored configuration: use the starter entry without writing one.
        definition = project / "build.goose"
        original = definition.read_bytes()
        definition.unlink()
        # The launcher was prepared by new; additional selection cases reuse it.
        plan_env = {**os.environ, "GANDR_PROJECT_ROOT": str(project),
                    "GANDR_GOOSE": str(ROOT / ".tools/goose-v2026.6-linux-x64/goose"),
                    "GANDR_NATIVE_STDLIB": str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib")}
        plan_command = [str(ROOT / "build/gandr"), "plan"]
        before = {p.relative_to(project): p.read_bytes() for p in project.rglob("*") if p.is_file()}
        defaults = run(*plan_command, env=plan_env)
        assert "config=builtin\n" in defaults and "stage=validate input=builtin " in defaults, defaults
        assert f"stage=gsx input={project / 'src/App.gsx'} " in defaults, defaults
        assert "compat_config=" not in defaults
        assert before == {p.relative_to(project): p.read_bytes() for p in project.rglob("*") if p.is_file()}
        # Existing invalid legacy configuration must not silently use defaults.
        legacy = project / "gandr.json"
        legacy.write_text('{"profile":"unknown"}')
        failed = subprocess.run(plan_command, cwd=project, env=plan_env,
                                capture_output=True, text=True)
        assert failed.returncode != 0 and "gandr.json format must be 1" in failed.stderr
        legacy.write_text(json.dumps({"format": 1, "name": "legacy", "entry": "src/App.gsx", "profile": "resumable"}))
        legacy_plan = run(*plan_command, env=plan_env)
        assert f"compat_config={legacy}\n" in legacy_plan and "config=builtin\n" not in legacy_plan
        legacy.unlink()
        missing_entry = project / "src/App.gsx"
        saved = missing_entry.read_bytes()
        missing_entry.unlink()
        failed = subprocess.run(plan_command, cwd=project, env=plan_env,
                                capture_output=True, text=True)
        assert failed.returncode != 0 and "default entry src/App.gsx is missing" in failed.stderr
        missing_entry.write_bytes(saved)
        definition.write_bytes(original)
        # A project entry is selected by build.goose, not a fixed App.gsx name.
        entry = project / "src/Entry.gsx"
        (project / "src/App.gsx").rename(entry)
        definition = project / "build.goose"
        definition.write_text(definition.read_text().replace("src/App.gsx", "src/Entry.gsx"))
        cold = subprocess.run(["bash", "-x", str(ROOT / "scripts/gandr"), "plan", str(project)],
                              cwd=ROOT, capture_output=True, text=True)
        assert cold.returncode == 0, cold.stdout + cold.stderr
        output = cold.stdout
        for tool in ("gsxc", "gsroutes", "gsitebuild", "gmodulecheck", "gbind"):
            assert f"+ {ROOT}/scripts/{tool} " not in cold.stderr, f"plan prepared unrelated tool: {tool}"
        lines = output.splitlines()
        assert lines[:2] == ["version=1", "profile=resumable"], output
        assert run(str(ROOT / "scripts/gandr"), "plan", str(project)) == output, "cold and warm plan streams differ"
        assert not (project / "build/gandr/generated").exists()
        assert not (project / "build/gandr/app.wasm").exists()
        assert any(line.startswith("stage=validate ") for line in lines)
        assert any(line.startswith("stage=gsx ") for line in lines)
        assert any(line.startswith("stage=wasm ") for line in lines)
        assert any(line.startswith("stage=native ") for line in lines)
        entry_hash = hashlib.sha256(entry.read_bytes()).hexdigest()
        assert f"entry_sha256={entry_hash}" in lines
        assert f"stage=assets input={entry} output=build/gandr" in lines, output
        assert "build/gandr/assets" not in output
        assert "output=generated/" not in output and "input=generated/" not in output
        evidence = ROOT / "build/consumer-plan"
        evidence.mkdir(exist_ok=True)
        (evidence / "cold.trace").write_text(cold.stderr)
        (evidence / "report.json").write_text(json.dumps({"status": "passed", "coldWarmEqual": True,
            "downstreamToolPreparation": False, "applicationOutputsCreated": False}, indent=2) + "\n")

        config = project / "gandr.json"
        assert not config.exists(), "new projects use executable Goose configuration"
        # An authoritative Goose entry ignores obsolete sidecar contents.
        config.write_text('{"profile":"unknown"}')
        assert run(str(ROOT / "scripts/gandr"), "plan", str(project)) == output
        build = project / "build.goose"
        build.write_text(build.read_text().replace('"resumable"', '"unknown"'))
        failed = subprocess.run(
            [str(ROOT / "scripts/gandr"), "plan", str(project)], cwd=ROOT,
            env=os.environ.copy(), text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
        )
        assert failed.returncode != 0
        assert "must select resumable or filesystem-site" in failed.stderr

        # Inspect delivery intent without compiling any route or application.
        site = Path(tmp) / "site"
        run(str(ROOT / "scripts/gandr"), "new", str(site), "--template", "filesystem-site")
        definition = site / "build.goose"
        source = definition.read_text()
        for selections, build_delivery, export_delivery in (
            ("", "server", "all-static"),
            ("prerender=/about\\nprerender=/counter\\n", "selected-static", "selected-static"),
            ("prerender=*\\n", "all-static", "all-static"),
        ):
            definition.write_text(source.replace("profile=filesystem-site\\n", "profile=filesystem-site\\n" + selections))
            planned = run(str(ROOT / "scripts/gandr"), "plan", str(site))
            assert f"build_delivery={build_delivery}\n" in planned, planned
            assert f"export_delivery={export_delivery}\n" in planned, planned
            assert "export_manifest=build/gandr/static/hosting.json\n" in planned
            expected = selections.replace("\\n", "\n")
            assert [line for line in planned.splitlines() if line.startswith("prerender=")] == expected.splitlines()
            assert ("stage=prerender " in planned) == bool(selections)
            assert not (site / "build/gandr/native").exists()
            assert not (site / "build/gandr/plan.json").exists()
            assert not (site / "build/gandr/static").exists()
            assert not (site / "build/gandr/generated").exists()
    print("consumer plan: pass")


if __name__ == "__main__":
    main()
