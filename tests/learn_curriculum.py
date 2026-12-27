#!/usr/bin/env python3
"""Verify Learn curriculum extraction against the independently rendered sidebar."""
from __future__ import annotations

import json
import os
from html.parser import HTMLParser
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/dec25-release/learn-alignment/nav"
CURRICULUM = OUT / "learn-curriculum.json"
SIDEBAR = ROOT / "build/dec25-release/learn-alignment/sidebar-proof/render/sidebar.html"


class LearnLinks(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.in_learn = False
        self.nav_depth = 0
        self.aggregate_depth = 0
        self.links: list[tuple[str, str]] = []
        self.anchor: list[str] | None = None

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        values = dict(attrs)
        if tag == "nav" and values.get("aria-label") == "Learn topics":
            self.in_learn = True
            self.nav_depth = 1
            return
        if not self.in_learn:
            return
        self.nav_depth += 1
        if tag == "details" and "docs-example-links" in (values.get("class") or "").split():
            self.aggregate_depth = 1
        elif self.aggregate_depth and tag == "details":
            self.aggregate_depth += 1
        if tag == "a" and not self.aggregate_depth:
            self.anchor = [values.get("href") or ""]

    def handle_data(self, data: str) -> None:
        if self.anchor is not None:
            self.anchor.append(data)

    def handle_endtag(self, tag: str) -> None:
        if not self.in_learn:
            return
        if tag == "a" and self.anchor is not None:
            self.links.append((self.anchor[0], "".join(self.anchor[1:]).strip()))
            self.anchor = None
        if tag == "details" and self.aggregate_depth:
            self.aggregate_depth -= 1
        self.nav_depth -= 1
        if tag == "nav" and self.nav_depth == 0:
            self.in_learn = False


def links_from_html(path: Path) -> list[tuple[str, str]]:
    parser = LearnLinks()
    parser.feed(path.read_text(encoding="utf-8"))
    return parser.links


def links_from_json(data: dict) -> list[tuple[str, str]]:
    return [
        (lesson["url"], lesson["title"])
        for section in data["sections"]
        for group in section["groups"]
        for lesson in group["lessons"]
    ]


def run_extract(source: Path, output: Path) -> None:
    subprocess.run(
        [str(ROOT / "scripts/gslearn"), str(source), str(output)],
        cwd=ROOT,
        check=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
    )


def run_inspect(source: Path, output: Path) -> None:
    subprocess.run(
        [str(ROOT / "scripts/gslearn"), "--inspect", str(source), str(output)],
        cwd=ROOT,
        check=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
    )


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    run_extract(ROOT / "website/components.gsx", CURRICULUM)
    proof = ROOT / "build/learn-curriculum-native"
    proof.mkdir(parents=True, exist_ok=True)
    pinned = ROOT / "build/dec25-release/project-root-fix/sdk-candidate"
    sdk = Path(os.environ.get("GANDR_LEARN_SDK", str(pinned if pinned.is_dir() else ROOT / "build/tool-dist"))).resolve()
    if not (sdk / "gandr").is_file() and sdk == ROOT / "build/tool-dist":
        subprocess.run(["python3", ROOT / "scripts/package-tool-dist.py"], cwd=ROOT, check=True)
    def checked(command, name, env=None):
        result = subprocess.run([str(v) for v in command], cwd=ROOT, env=env,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        (proof / name).write_bytes(result.stdout)
        assert result.returncode == 0, result.stdout.decode()
    generated = proof / "generated"
    checked([sdk / "bin/gsxc", "website/components.gsx", "--include", "build/site-examples/examples.gsx",
             "--root", "DocsSidebar", "--namespace", "learn_nav_model", "--out", generated],
            "compile.log", dict(os.environ, GANDR_PROJECT_ROOT=str(sdk / "framework")))
    render = generated / "render.goose"
    render.write_text('import std; import os; import learn_nav_model; fn main() { var state=learn_nav_model::initial(); var html: u8[>..]=[]; learn_nav_model::html(html,state); assert(write_file(args()[1],html)); }\n')
    checked([ROOT / "scripts/goose", "build", "--debug", "-o", proof / "render", render], "native-build.log")
    global SIDEBAR
    SIDEBAR = proof / "sidebar.html"
    checked([proof / "render", SIDEBAR], "native-render.log")
    current = json.loads(CURRICULUM.read_text(encoding="utf-8"))
    assert [section["title"] for section in current["sections"]] == [
        "Getting Started", "Concepts", "Building Apps", "Contributing",
        "First-party extensions", "Further Reading",
    ]
    assert len(current["sections"]) == 6
    assert len(links_from_json(current)) == 73
    assert links_from_json(current) == links_from_html(SIDEBAR), "AST curriculum differs from rendered DocsSidebar"

    # A small source mutation must be reflected by the extractor. This guards
    # against silently replacing the AST walk with a fixed lesson table/count.
    with tempfile.TemporaryDirectory(prefix="learn-curriculum-", dir=OUT) as temp:
        source = Path(temp) / "components.gsx"
        output = Path(temp) / "curriculum.json"
        body = (ROOT / "website/components.gsx").read_text(encoding="utf-8")
        marker = '                        <a href="/learn/why-gandr">Why Gandr</a>'
        replacement = marker + '\n                        <a href="/learn/added-fixture">Added fixture lesson</a>'
        assert body.count(marker) == 1
        source.write_text(body.replace(marker, replacement), encoding="utf-8")
        run_extract(source, output)
        modified = json.loads(output.read_text(encoding="utf-8"))
        modified_links = links_from_json(modified)
        assert len(modified_links) == 74
        assert modified_links[2] == ("/learn/added-fixture", "Added fixture lesson")
        assert modified_links[:2] == links_from_json(current)[:2]
        assert modified_links[3:] == links_from_json(current)[2:]

    with tempfile.TemporaryDirectory(prefix="learn-inspect-", dir=OUT) as temp:
        inspected_path = Path(temp) / "minimal.json"
        run_inspect(ROOT / "templates/minimal/src/App.gsx", inspected_path)
        inspected = json.loads(inspected_path.read_text(encoding="utf-8"))
        names = [component["name"] for component in inspected["components"]]
        assert names == ["Counter", "App"]
        assert any(path.endswith("templates/minimal/src/helpers/math.goose") for path in inspected["moduleLoaded"])
        assert any(module["alias"] == "math" and module["path"].endswith("templates/minimal/src/helpers") for module in inspected["importedModules"])

    print("PASS Learn curriculum AST/render parity: 6 sections, 73 lessons; source mutation follows")


if __name__ == "__main__":
    main()
