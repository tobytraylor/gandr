#!/usr/bin/env python3
"""Focused CSS source-highlighting and text-content fidelity check."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
out = ROOT / "build" / "css-highlight-check"
out.mkdir(parents=True, exist_ok=True)
source = out / "sample.css"
source.write_text('/* theme */\n.card, #main { color: #ff00aa; background: url("x y.png"); margin: 2rem; }\n@media screen { .card:hover { --x: "a:b"; } }\n')
tool = out / "highlight"
subprocess.run([str(ROOT / "scripts" / "goose"), "build", "--debug", "-o", str(tool), str(ROOT / "tools" / "highlight.goose")], cwd=ROOT, check=True)
html = subprocess.check_output([str(tool), "css", str(source)], cwd=ROOT, text=True)
assert '<span class="syntax-comment">/* theme */</span>' in html
assert '<span class="syntax-selector">\n.card, #main </span>' in html
assert '<span class="syntax-property">color</span>' in html
assert '<span class="syntax-literal">#ff00aa</span>' in html
assert '<span class="syntax-string">"x y.png"</span>' in html
assert '<span class="syntax-keyword">@media</span>' in html
# Strip presentation spans and compare the browser-visible source exactly.
import re
visible = re.sub(r'<span class="syntax-[^"]*">|</span>', '', html)
assert visible == source.read_text()
print("PASS CSS lexer highlights selectors, declarations, values and preserves source text")
