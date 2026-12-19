#!/usr/bin/env python3
"""Focused conditional-class object compiler and native SSR check."""
from pathlib import Path
import json
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "conditional-classes"
COMPILER = ROOT / "scripts" / "gsxc"
WASM = ROOT / ".tools" / "goose-to-wasm-v2026.6-10-linux-x64"

subprocess.run([str(COMPILER), str(ROOT / "examples/reactivity/ConditionalClasses.gsx"), "--out", str(OUT)], check=True)
manifest = json.loads((OUT / "manifest.json").read_text())
assert [b["kind"] for b in manifest["bindings"]] == ["class", "class"]
assert [b["name"] for b in manifest["bindings"]] == ["active highlighted", "disabled"]

(OUT / "fixture.goose").write_text(f'''import std;
import os;
import solid_model;
fn main() {{
    let argv = args();
    var state = solid_model::initial();
    var html: u8[>..] = [];
    solid_model::html(html, state);
    assert(write_file(argv[1], html));
    solid_model::apply(state, 0);
    var next: u8[>..] = [];
    solid_model::html(next, state);
    assert(write_file(argv[2], next));
}}
''')
subprocess.run([str(ROOT / "scripts" / "goose"), "build", "--debug", "-o", str(OUT / "fixture"), str(OUT / "fixture.goose")], cwd=ROOT, check=True)
subprocess.run([str(OUT / "fixture"), str(OUT / "initial.html"), str(OUT / "toggled.html")], cwd=ROOT, check=True)
initial = (OUT / "initial.html").read_text()
toggled = (OUT / "toggled.html").read_text()
assert 'class="base disabled "' in initial and 'active' not in initial
assert 'class="base active highlighted "' in toggled and 'disabled' not in toggled

# Duplicate/overlapping tokens are rejected rather than allowing one binding
# to remove a token requested by another source.
duplicate = OUT / "duplicate.gsx"
duplicate.write_text('fn App() { signal active = true; return (<div class={["base", { base: active }]} />); }')
bad = subprocess.run([str(COMPILER), str(duplicate), "--out", str(OUT / "duplicate-out")], capture_output=True, text=True)
assert bad.returncode == 1 and "duplicate or overlapping class token" in bad.stderr
nonbool = OUT / "nonbool.gsx"
nonbool.write_text('fn App() { return (<div class={{ active: 1 }} />); }')
bad = subprocess.run([str(COMPILER), str(nonbool), "--out", str(OUT / "nonbool-out")], capture_output=True, text=True)
assert bad.returncode == 1 and "conditional class values must be boolean" in bad.stderr
directive = OUT / "directive.gsx"
directive.write_text('fn App() { signal active = true; return (<div class:active={active} />); }')
bad = subprocess.run([str(COMPILER), str(directive), "--out", str(OUT / "directive-out")], capture_output=True, text=True)
assert bad.returncode == 1

subprocess.run([str(WASM / "bin" / "goosew"), str(OUT / "client.goose"), "--stdlib", str(WASM / "stdlib-web"), "-O2", "-o", str(OUT / "client.wasm")], cwd=ROOT, check=True)
print("PASS conditional class objects compile, preserve SSR output, and compile to Wasm")
