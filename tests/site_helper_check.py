#!/usr/bin/env python3
"""Installed filesystem-site regression for ordinary Goose helper packages."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess


ROOT = Path(__file__).resolve().parents[1]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle", type=Path, default=ROOT / "build/tool-dist")
    args = parser.parse_args()
    bundle = args.bundle.resolve()
    assert (bundle / "gandr").is_file(), bundle
    evidence = ROOT / "build/record-text-integration/site-helper-test"
    if evidence.exists():
        shutil.rmtree(evidence)
    evidence.mkdir(parents=True)
    prerequisites = evidence / "prerequisites"
    prerequisites.mkdir()
    for name in ("bash", "dirname", "uname", "pkg-config", "gcc", "as", "ld", "sed", "cp", "mkdir", "mktemp", "rm", "tee"):
        source = shutil.which(name)
        assert source, name
        (prerequisites / name).symlink_to(source)
    consumer_path = str(prerequisites)
    env = {**os.environ, "PATH": consumer_path, "GANDR_REPO_ROOT": "", "GANDR_TEST_RESULTS_DIR": str(ROOT / "build")}
    assert shutil.which("python3", path=consumer_path) is None
    assert shutil.which("node", path=consumer_path) is None
    project = evidence / "app"

    def run(label: str, *command: str) -> None:
        result = subprocess.run(command, cwd=evidence, env=env, capture_output=True, text=True)
        (evidence / f"{label}.stdout").write_text(result.stdout)
        (evidence / f"{label}.stderr").write_text(result.stderr)
        assert result.returncode == 0, f"{label}: {result.stderr}"

    run("new", str(bundle / "gandr"), "new", str(project), "--template=filesystem-site")
    route = project / "routes/index.gsx"
    source = (ROOT / "examples/modules/record-text/App.gsx").read_text()
    route.write_text(source.replace("fn App()", "fn Page()", 1))
    helper = project / "routes/helpers/people.goose"
    helper.parent.mkdir(parents=True)
    shutil.copy2(ROOT / "examples/modules/record-text/helpers/people.goose", helper)
    run("check", str(bundle / "gandr"), "check", str(project))
    run("build", str(bundle / "gandr"), "build", str(project))
    run("export", str(bundle / "gandr"), "export", str(project))

    html = (project / "build/gandr/static/index.html").read_text()
    assert "Gandr" in html and ">2<" in html
    wasm = list((project / "build/gandr/public/pages").glob("*.wasm"))
    assert wasm and all(item.stat().st_size > 0 for item in wasm)
    manifest = json.loads((project / "build/gandr/manifest.json").read_text())
    route_manifest = next(item for item in manifest["routes"] if item["path"] == "/")
    expected_route = hashlib.sha256(route.read_bytes()).hexdigest()
    expected_helper = hashlib.sha256(helper.read_bytes()).hexdigest()
    sources = {item["path"]: item["sha256"] for item in route_manifest["sources"]}
    assert sources["routes/index.gsx"] == expected_route
    assert sources["routes/helpers/people.goose"] == expected_helper
    report = {"format": 1, "kind": "installed-site-helper", "consumerPythonNode": False, "listenerStarted": False, "routeSourceSha256": expected_route, "helperSourceSha256": expected_helper, "wasmBytes": [item.stat().st_size for item in wasm]}
    (evidence / "report.json").write_text(json.dumps(report, indent=2) + "\n")
    print("PASS installed filesystem-site ordinary Goose helper")


if __name__ == "__main__":
    main()
