#!/usr/bin/env python3
"""Focused B288 proof: filesystem route layouts and Markdown invalidate Wasm inputs."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
GOOSE = ROOT / ".tools/goose-v2026.6-linux-x64"
WASM = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"


def run(project: Path, out: Path, check=False):
    env = os.environ.copy()
    env.update({
        "GANDR_GSXC": str(ROOT / "scripts/gsxc"),
        "GANDR_GSROUTES": str(ROOT / "scripts/gsroutes"),
        "GANDR_GOOSE": str(GOOSE / "goose"),
        "GANDR_NATIVE_STDLIB": str(GOOSE / "stdlib"),
        "GANDR_WASM": str(WASM / "bin/goosew"),
        "GANDR_WASM_STDLIB": str(WASM / "stdlib-web"),
    })
    args = [str(ROOT / "scripts/gsitebuild")]
    if check:
        args.append("--check")
    args += [str(project), "routes", "components.gsx", str(out), str(out / "public/pages")]
    return subprocess.run(args, cwd=ROOT, env=env, text=True, capture_output=True)


with tempfile.TemporaryDirectory(prefix="gandr-site-layout-", dir=ROOT / "build") as temporary:
    project = Path(temporary) / "site"
    shutil.copytree(ROOT / "examples/apps/filesystem-site", project,
                    ignore=shutil.ignore_patterns("build", "README.md"))
    out = project / "build" / "gandr"

    first = run(project, out)
    assert first.returncode == 0, first.stderr
    plan = json.loads((out / "plan.json").read_text())
    routes = {item["path"]: item for item in plan["routes"]}
    assert len(routes) == 7
    assert len(routes["/learn"]["layouts"]) == 1
    assert len(routes["/learn/article"]["layouts"]) == 2
    article = routes["/learn/article"]["module"]
    article_manifest = json.loads((out / article / "manifest.json").read_text())
    assert article_manifest["routeLayouts"] == 1
    assert (out / article / "route-inputs.txt").exists()
    assert "built:" in first.stdout

    second = run(project, out)
    assert second.returncode == 0, second.stderr
    assert "reused:" in second.stdout

    article_model = out / article / f"{article}.goose"
    before_layout = article_model.stat().st_mtime_ns
    layout = project / "routes/learn.gsx"
    layout.write_text(layout.read_text().replace("class=\"learn-shell\"", "class=\"learn-shell changed\""))
    layout_run = run(project, out)
    assert layout_run.returncode == 0, layout_run.stderr
    assert layout_run.stdout.count("built:") == 1  # only /learn/counter is interactive
    assert layout_run.stdout.count("reused:") == 1  # unrelated /counter remains cached
    assert article_model.stat().st_mtime_ns != before_layout

    before_markdown = article_model.stat().st_mtime_ns
    markdown = project / "routes/learn/article/(article).md"
    markdown.write_text(markdown.read_text().replace("A Markdown article", "A Changed Markdown article"))
    markdown_run = run(project, out)
    assert markdown_run.returncode == 0, markdown_run.stderr
    assert "reused:" in markdown_run.stdout
    assert article_model.stat().st_mtime_ns != before_markdown

    missing_title = markdown.read_text().replace("title: A Changed Markdown article\n", "")
    markdown.write_text(missing_title)
    rejected = run(project, out, check=True)
    assert rejected.returncode != 0
    assert "frontmatter" in rejected.stderr or "title" in rejected.stderr

print("PASS filesystem-site ordered GSX/Markdown layouts and cache fingerprints")
