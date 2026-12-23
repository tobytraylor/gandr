#!/usr/bin/env python3
"""Native/Wasm compiler proof for named and optional Children props."""
from pathlib import Path
import json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/b011-named-children"
SOURCE = ROOT / "examples/reactivity/NamedChildren.gsx"
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
subprocess.run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--namespace", "named_children_model", "--out", str(OUT / "generated")], cwd=ROOT, env=env, check=True)
manifest = json.loads((OUT / "generated/manifest.json").read_text())
assert manifest.get("childrenSlots", 0) == 1
assert any(item["component"] == "Frame" and "heading" in item["props"] for item in manifest["instances"])
fixture = OUT / "generated/fixture.goose"
fixture.write_text("""import std;
import os;
import named_children_model;
fn main() {
    let argv = args(); var state = named_children_model::initial();
    var out: u8[>..] = []; named_children_model::html(out, state);
    assert(write_file(argv[1], out));
}
""")
binary = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
html = OUT / "output.html"
subprocess.run([str(binary), str(html)], cwd=ROOT, env=env, check=True)
text = html.read_text()
assert "Named heading" in text and "Badge " in text and "Nested body " in text
assert "<header" in text and text.index("<header") < text.index("Named heading")
assert "<h1" in text and text.index("<h1") < text.index("Named heading") < text.index("</h1>")
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
client = OUT / "generated/client.goose"
client.write_text(client.read_text().replace(
    "fn main() {}",
    "export fn test_seed() { image[0] = named_children_model::initial(); resumed = true; }\nfn main() {}",
))
subprocess.run([str(tool / "bin/goosew"), str(client), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
assert (OUT / "app.wasm").stat().st_size > 0
subprocess.run(["node", str(ROOT / "tests/named_children.mjs")], cwd=ROOT, env=env, check=True)
print("PASS named Children props and optional empty default compile native/Wasm")
