#!/usr/bin/env python3
"""Focused native/Wasm compile proof for bounded owned-text keyed identity."""
from pathlib import Path
import os, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/b010_keyed_text_keys"
subprocess.run([
    str(ROOT / "scripts/gsxc"), str(ROOT / "examples/reactivity/KeyedTextKeys.gsx"),
    "--out", str(OUT), "--namespace", "keyed_text_keys",
], cwd=ROOT, check=True)
fixture = OUT / "fixture.goose"
fixture.write_text('''import std;
import os;
import keyed_text_keys;
fn main() {
    let a=args(); var s=keyed_text_keys::initial();
    for i in a.len { if i<3 { continue; } let event,ok=parse_int(a[i]); assert(ok); keyed_text_keys::apply(s,event as i32); }
    assert(keyed_text_keys::valid(s)); var image:keyed_text_keys::State[1]=[s]; assert(write_file(a[1],to_bytes(image)));
    var html:u8[>..]=[]; keyed_text_keys::html(html,s); assert(write_file(a[2],html));
}
''')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "fixture"), str(fixture)], cwd=ROOT, check=True)
initial = OUT / "initial.bin"; initial_html = OUT / "initial.html"
subprocess.run([str(OUT / "fixture"), str(initial), str(initial_html)], cwd=ROOT, check=True)
reversed_state = OUT / "reversed.bin"; reversed_html = OUT / "reversed.html"
subprocess.run([str(OUT / "fixture"), str(reversed_state), str(reversed_html), "0"], cwd=ROOT, check=True)
renamed_state = OUT / "renamed.bin"; renamed_html = OUT / "renamed.html"
subprocess.run([str(OUT / "fixture"), str(renamed_state), str(renamed_html), "1"], cwd=ROOT, check=True)
duplicate_state = OUT / "duplicate.bin"; duplicate_html = OUT / "duplicate.html"
subprocess.run([str(OUT / "fixture"), str(duplicate_state), str(duplicate_html), "2"], cwd=ROOT, check=True)
assert "ada π" in initial_html.read_text() and "grace 🪿" in initial_html.read_text()
assert reversed_html.read_text().index("grace 🪿") < reversed_html.read_text().index("ada π")
assert "Lovelace" in renamed_html.read_text() and "ada renamed π" in renamed_html.read_text()
assert duplicate_html.read_text() == initial_html.read_text()
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"; wasm = OUT / "app.wasm"
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
subprocess.run([str(tool / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(wasm)], cwd=ROOT, env=env, check=True)
subprocess.run(["node", str(ROOT / "tests/keyed_text_keys.mjs")], cwd=ROOT, env=env, check=True)
print("PASS keyed text native/Wasm Unicode, reorder and fresh-key proofs")
