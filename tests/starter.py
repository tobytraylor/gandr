#!/usr/bin/env python3
"""External-project starter workflow checks for the bounded B082 slice."""
from pathlib import Path
import json
import os
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
CLI = Path(os.environ.get("GANDR_STARTER_TOOL", ROOT / "scripts/gandr")).resolve()


def run(*args, cwd=None):
    return subprocess.run([str(CLI), *map(str, args)], cwd=cwd or ROOT,
                          text=True, capture_output=True)


def main():
    with tempfile.TemporaryDirectory(prefix="gandr-starter-") as scratch:
        project = Path(scratch) / "app with spaces"
        created = run("new", project, cwd="/tmp")
        assert created.returncode == 0, created.stderr
        assert not (project / "gandr.json").exists()
        template = ROOT / "templates/minimal"
        for name in ("build.goose", "src/App.gsx", "src/helpers/math.goose"):
            assert (project / name).read_bytes() == (template / name).read_bytes(), name
        checked = run("check", project, cwd="/tmp")
        assert checked.returncode == 0, checked.stderr
        built = run("build", project, cwd="/tmp")
        assert built.returncode == 0, built.stderr + built.stdout
        output = project / "build/gandr"
        report = json.loads((output / "build-report.json").read_text())
        mtimes = {p: (output / p).stat().st_mtime_ns for p in ("native", "generated/app.wasm", "App.gsx")}
        time.sleep(0.02)
        noop = run("build", project, cwd="/tmp"); assert noop.returncode == 0
        assert all((output / p).stat().st_mtime_ns == value for p, value in mtimes.items())
        assert all(s["status"] == "reused" for s in json.loads((output / "build-report.json").read_text())["stages"])
        assert (output / "native").is_file() and (output / "generated/app.wasm").read_bytes()[:4] == b"\x00asm"
        assert not (project / "packages/server/application.goose").exists()
        assert (output / "framework/application.goose").is_file()
        # A source edit changes both native SSR output and the browser artifact.
        before_native = (output / "native").read_bytes()
        source = project / "src/App.gsx"
        source.write_text(source.read_text().replace("Count:", "Edited:"))
        rebuilt = run("build", project, cwd="/tmp")
        assert rebuilt.returncode == 0
        assert (output / "native").read_bytes() != before_native
        assert (output / "generated/app.wasm").is_file()
        # An unchanged entry must not hide changes in a transitive GSX import.
        shared = project / "src/shared.gsx"
        shared.write_text('fn Imported() { return (<p>Before import edit</p>); }\n')
        source.write_text('import .shared;\nfn App() { return (<Imported />); }\n')
        imported = run("build", project, cwd="/tmp")
        assert imported.returncode == 0, imported.stdout + imported.stderr
        before_import = (output / "native").read_bytes()
        warm_import = run("build", project, cwd="/tmp")
        assert warm_import.returncode == 0, warm_import.stdout + warm_import.stderr
        assert all(s["status"] == "reused" for s in json.loads((output / "build-report.json").read_text())["stages"])
        shared.write_text('fn Imported() { return (<p>After import edit</p>); }\n')
        changed_import = run("build", project, cwd="/tmp")
        assert changed_import.returncode == 0, changed_import.stdout + changed_import.stderr
        assert (output / "native").read_bytes() != before_import
        assert json.loads((output / "build-report.json").read_text())["stages"][0]["status"] == "built"
        assert "After import edit" in (output / "generated/app_model.goose").read_text()
        css = project / "app.css"; css.write_text("button { color: red; }\n")
        css_build = run("build", project, cwd="/tmp"); assert css_build.returncode == 0
        css_report = json.loads((output / "build-report.json").read_text())["stages"]
        assert [s["status"] for s in css_report] == ["reused", "reused", "reused", "built"]
        native_after_css = (output / "native").read_bytes()
        source.write_text("this is invalid GSX\n")
        invalid = run("check", project, cwd="/tmp"); assert invalid.returncode != 0
        assert (output / "native").read_bytes() == native_after_css
        # Staging must not write through prior generated-output symlinks.
        victim = Path(scratch) / "outside.goose"
        victim.write_text("outside remains unchanged\n")
        staged_host = output / "framework/application.goose"
        staged_host.unlink(); staged_host.symlink_to(victim)
        (project / "src/App.gsx").write_text((ROOT / "examples/reactivity/Minimal.gsx").read_text())
        rejected = run("build", project, cwd="/tmp")
        assert rejected.returncode != 0 and "must not contain symlinks" in rejected.stderr
        assert victim.read_text() == "outside remains unchanged\n"
        staged_host.unlink()
        # Goose owns strict config validation; malformed and unknown fields fail.
        # Exercise the supported legacy fallback independently of build.goose.
        (project / "build.goose").rename(project / "saved-build.goose")
        (project / "gandr.json").write_text('{"format":1,"name":"x","entry":"src/App.gsx","profile":"resumable","extra":true}\n')
        broken = run("check", project, cwd="/tmp")
        assert broken.returncode != 0 and "unknown gandr.json field" in broken.stderr
    print("starter checks passed")


if __name__ == "__main__":
    main()
