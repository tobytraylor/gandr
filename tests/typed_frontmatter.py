#!/usr/bin/env python3
"""Focused native proof for typed Markdown frontmatter (B227)."""
from pathlib import Path
import shutil, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
GSXC = ROOT / "scripts/gsxc"
GOOSE = ROOT / "scripts/goose"

with tempfile.TemporaryDirectory(prefix="typed-frontmatter-", dir=ROOT / "build") as tmp:
    d = Path(tmp); out = d / "out"; out.mkdir()
    layout = d / "TypedMeta.gsx"; page = d / "typed-meta.md"
    layout.write_text((ROOT / "examples/content/TypedMeta.gsx").read_text())
    page.write_text((ROOT / "examples/content/typed-meta.md").read_text())
    def compile_page(expected=True):
        result = subprocess.run([str(GSXC), str(page), "--layout", str(layout), "--root", "Page", "--namespace", "typed_meta", "--out", str(out)], cwd=ROOT, capture_output=True, text=True)
        assert (result.returncode == 0) == expected, result.stdout + result.stderr
        return result
    compile_page()
    render_source = d / "render.goose"
    render_source.write_text('import std; import typed_meta from "' + str(out) + '"; fn main() { var html:u8[>..]=[]; let state=typed_meta::initial(); typed_meta::html(html,state); print(html); }\n')
    subprocess.run([str(GOOSE), "build", "--debug", "-o", str(d / "render"), str(render_source)], cwd=ROOT, check=True)
    html = subprocess.run([str(d / "render")], cwd=ROOT, check=True, capture_output=True, text=True).stdout
    assert 'data-draft="true"' in html and '>3<' in html and 'Draft content' in html and 'Typed frontmatter' in html
    print("PASS typed frontmatter native rendering")
    cases = [
        ("missing required bool", page.read_text().replace("draft: true\n", ""), "missing required frontmatter field draft"),
        ("wrong bool kind", page.read_text().replace("draft: true", 'draft: "true"'), "frontmatter field type mismatch for draft"),
        ("wrong integer kind", page.read_text().replace("order: 3", 'order: "3"'), "frontmatter field type mismatch for order"),
        ("not an integer", page.read_text().replace("order: 3", "order: 3rd"), "frontmatter integer must be a decimal literal"),
    ]
    for name, source, diagnostic in cases:
        page.write_text(source); result = compile_page(False)
        assert diagnostic in result.stderr, name + ": " + result.stderr
        assert str(page) in result.stderr, name + " missing source location"
        print("PASS typed frontmatter", name)
