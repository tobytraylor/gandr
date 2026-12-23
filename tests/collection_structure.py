#!/usr/bin/env python3
"""Native/Wasm proof for bounded list-draft push/remove_at operations."""
from pathlib import Path
import json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/b010-collection-structure"
SOURCE = ROOT / "examples/reactivity/CollectionStructure.gsx"
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
subprocess.run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--namespace", "collection_structure_model", "--out", str(OUT / "generated")], cwd=ROOT, env=env, check=True)
manifest = json.loads((OUT / "generated/manifest.json").read_text())
assert len(manifest["events"]) == 2
fixture = OUT / "generated/fixture.goose"
fixture.write_text("""import std;
import os;
import collection_structure_model;
fn main() {
    let argv = args(); var state = collection_structure_model::initial();
    var before: u8[>..] = []; collection_structure_model::html(before, state);
    var writes = collection_structure_model::Writes{};
    collection_structure_model::stage(state, writes, 0, collection_structure_model::commit); collection_structure_model::commit(state, writes);
    var pushed: u8[>..] = []; collection_structure_model::html(pushed, state);
    writes = collection_structure_model::Writes{};
    collection_structure_model::stage(state, writes, 1, collection_structure_model::commit); collection_structure_model::commit(state, writes);
    var removed: u8[>..] = []; collection_structure_model::html(removed, state);
    assert(write_file(argv[1], before)); assert(write_file(argv[2], pushed)); assert(write_file(argv[3], removed));
}
""")
binary = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
paths = [OUT / name for name in ("before.html", "pushed.html", "removed.html")]
subprocess.run([str(binary), *(str(path) for path in paths)], cwd=ROOT, env=env, check=True)
before, pushed, removed = (path.read_text() for path in paths)
assert ">2<" in before and ">3<" in pushed and ">2<" in removed
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
client = OUT / "generated/client.goose"
client.write_text(client.read_text().replace("fn main() {}", "export fn test_seed() { image[0] = collection_structure_model::initial(); resumed = true; }\nfn main() {}"))
subprocess.run([str(tool / "bin/goosew"), str(client), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
assert (OUT / "app.wasm").stat().st_size > 0
subprocess.run(["node", str(ROOT / "tests/collection_structure.mjs")], cwd=ROOT, env=env, check=True)
print("PASS bounded list draft push/remove_at compiles native/Wasm")
