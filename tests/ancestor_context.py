#!/usr/bin/env python3
"""Native and generated-Wasm proof for nominal ancestor context values."""
from pathlib import Path
import json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/b011-ancestor-context"
SOURCE = ROOT / "examples/reactivity/AncestorContext.gsx"
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
subprocess.run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--namespace", "ancestor_context_model", "--out", str(OUT / "generated")], cwd=ROOT, env=env, check=True)
manifest = json.loads((OUT / "generated/manifest.json").read_text())
assert len(manifest["events"]) == 5, manifest["events"]
greeting = next(item for item in manifest["instances"] if item["component"] == "Greeting")
assert greeting["props"]["locale"]["code"] == "s.v1", greeting
assert greeting["props"]["locale"]["deps"] == 2, greeting
record_greeting = next(item for item in manifest["instances"] if item["component"] == "RecordGreeting")
assert record_greeting["props"]["locale"]["code"] == "s.v2", record_greeting
assert record_greeting["props"]["locale"]["deps"] == 4, record_greeting
primitive_greeting = next(item for item in manifest["instances"] if item["component"] == "PrimitiveGreeting")
assert primitive_greeting["props"]["label"]["code"] == "s.v3", primitive_greeting
assert primitive_greeting["props"]["active"]["code"] == "(s.v4 != 0)", primitive_greeting
fixture = OUT / "generated/fixture.goose"
fixture.write_text("""import std;
import os;
import ancestor_context_model;
fn main() {
    let argv = args(); var state = ancestor_context_model::initial();
    var out: u8[>..] = []; ancestor_context_model::html(out, state);
    assert(write_file(argv[1], out)); let image:ancestor_context_model::State[1] = [state]; assert(write_file(argv[2], to_bytes(image)));
}
""")
binary = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
html = OUT / "output.html"
state_image = OUT / "generated/state.bin"
subprocess.run([str(binary), str(html), str(state_image)], cwd=ROOT, env=env, check=True)
text = html.read_text()
assert "Locale: " in text and ">2</span>" in text
assert "Record locale: " in text and ">8</span>" in text
assert "Label: " in text and "Active: " in text and "Ada" in text and "false" in text
assert "<p" in text

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
client = OUT / "generated/client.goose"
client.write_text(client.read_text().replace(
    "fn main() {}",
    "export fn test_render() { publish(30, ~(0 as u64)); }\nfn main() {}",
))
subprocess.run([str(tool / "bin/goosew"), str(client), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
assert (OUT / "app.wasm").stat().st_size > 0
subprocess.run(["node", str(ROOT / "tests/ancestor_context.mjs")], cwd=ROOT, env=env, check=True)
print("PASS ancestor context compiles native and executes generated Wasm")
