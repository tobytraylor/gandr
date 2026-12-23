#!/usr/bin/env python3
"""Imported enum values may flow through synchronous ancestor context."""
from pathlib import Path
import json, os, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
ENV = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
with tempfile.TemporaryDirectory(prefix="gandr-enum-context-") as raw:
    tree = Path(raw); source_dir = tree / "source"; source_dir.mkdir()
    source = ROOT / "examples/server_enums/EnumContext.gsx"
    (source_dir / "EnumContext.gsx").write_text(source.read_text())
    (source_dir / "messages.goose").write_text((ROOT / "examples/server_enums/messages.goose").read_text())
    out = tree / "out"
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(source_dir / "EnumContext.gsx"), "--namespace", "enum_context_model", "--out", str(out)], cwd=ROOT, env=ENV, text=True, capture_output=True)
    assert result.returncode == 0, result.stderr
    manifest = json.loads((out / "manifest.json").read_text()); assert manifest["fields"][0]["type"] == "messages::Locale"
    fixture = out / "fixture.goose"
    fixture.write_text("""import std;
import os;
import messages from "../source";
import enum_context_model;
fn main() {
    let a=args(); var s=enum_context_model::initial(); var h:u8[>..]=[];
    enum_context_model::html(h,s); assert(find(h,"Locale.en")>=0); assert(write_file(a[1],h));
    let initial:enum_context_model::State[1]=[s]; assert(write_file(a[3],to_bytes(initial)));
    assert(enum_context_model::apply(s,0)!=0); h.clear(); enum_context_model::html(h,s); assert(find(h,"Locale.es")>=0); assert(write_file(a[2],h));
}
""")
    binary = out / "fixture"; subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=ENV, check=True)
    before, after, state = out / "before.html", out / "after.html", out / "state.bin"
    subprocess.run([str(binary), str(before), str(after), str(state)], cwd=ROOT, env=ENV, check=True)
    assert "Locale.en" in before.read_text() and "Locale.es" in after.read_text()
    wasm_tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"; wasm_stdlib = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web"
    subprocess.run([str(wasm_tool), str(out / "client.goose"), "--stdlib", str(wasm_stdlib), "-O2", "-o", str(out / "client.wasm")], cwd=ROOT, env=ENV, check=True)
    bad = tree / "bad.gsx"; bad.write_text('import messages from "./source"; import other from "./other"; fn Child() from (locale: messages::Locale) { return <p>{locale}</p>; } fn App(){ return <Child/>; }\n')
    other = tree / "other"; other.mkdir(); (other / "other.goose").write_text("namespace other; enum Locale { en, es }\n")
    rejected = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--namespace", "bad_context_model", "--out", str(tree / "bad-out")], cwd=ROOT, env=ENV, text=True, capture_output=True)
    assert rejected.returncode != 0
    subprocess.run(["node", str(ROOT / "tests/enum_context.mjs"), str(out)], cwd=ROOT, env=ENV, check=True)
print("PASS imported enum ancestor context compiles, updates native/Wasm, and rejects nominal mismatch")
