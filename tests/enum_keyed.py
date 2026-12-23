#!/usr/bin/env python3
"""Imported enum fields in the bounded synchronous keyed collection profile."""
from pathlib import Path
import json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]; OUT = ROOT / "build/enum-keyed"; OUT.mkdir(parents=True, exist_ok=True)
ENV = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
source = ROOT / "examples/server_enums/KeyedEnum.gsx"
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "enum_keyed_model", "--out", str(OUT)], cwd=ROOT, env=ENV, check=True)
manifest = json.loads((OUT / "manifest.json").read_text()); assert any(field["type"].startswith("List_") for field in manifest["fields"])
fixture = OUT / "fixture.goose"; fixture.write_text("""import std;
import os;
import messages from "../../examples/server_enums";
import enum_keyed_model;
fn main() {
    let a=args(); var state=enum_keyed_model::initial();
    for i in a.len { if i<3 { continue; } let event,ok=parse_int(a[i]); assert(ok); enum_keyed_model::apply(state,event as i32); }
    assert(enum_keyed_model::valid(state)); var image:enum_keyed_model::State[1]=[state]; assert(write_file(a[1],to_bytes(image)));
    var html:u8[>..]=[]; enum_keyed_model::html(html,state); assert(write_file(a[2],html));
}
""")
binary = OUT / "fixture"; subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=ENV, check=True)
initial_state, initial_html = OUT / "initial.bin", OUT / "initial.html"
subprocess.run([str(binary), str(initial_state), str(initial_html)], cwd=ROOT, env=ENV, check=True)
updated_state, updated_html = OUT / "updated.bin", OUT / "updated.html"
subprocess.run([str(binary), str(updated_state), str(updated_html), "0"], cwd=ROOT, env=ENV, check=True)
reordered_state, reordered_html = OUT / "reordered.bin", OUT / "reordered.html"
subprocess.run([str(binary), str(reordered_state), str(reordered_html), "1"], cwd=ROOT, env=ENV, check=True)
assert "Locale.en" in initial_html.read_text() and "Locale.es" in updated_html.read_text()
assert "Locale.fr" in reordered_html.read_text()
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"; wasm = OUT / "app.wasm"
subprocess.run([str(tool / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(wasm)], cwd=ROOT, env=ENV, check=True)
subprocess.run(["node", str(ROOT / "tests/enum_keyed.mjs")], cwd=ROOT, env=ENV, check=True)
print("PASS keyed enum fields render, update and reorder in native/Wasm")
