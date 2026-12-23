#!/usr/bin/env python3
"""Native/Wasm keyed identity proof for bounded draft insertion."""
from pathlib import Path
import json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]; OUT = ROOT / "build/b010-insert-draft"; OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "examples/reactivity/CollectionInsertDraft.gsx"
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
subprocess.run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--namespace", "insert_draft_model", "--out", str(OUT / "generated")], cwd=ROOT, env=env, check=True)
manifest = json.loads((OUT / "generated/manifest.json").read_text()); assert manifest["keyed"][0]["capacity"] == 8
fixture = OUT / "generated/fixture.goose"
fixture.write_text("""import std;
import insert_draft_model;
fn main() {
    var s = insert_draft_model::initial(); assert(insert_draft_model::valid(s));
    assert(insert_draft_model::group_key(s,0,0)==1 && insert_draft_model::group_key(s,0,1)==2);
    let key_two_generation = insert_draft_model::group_generation(s,0,1);
    var child_writes = insert_draft_model::Writes{}; assert(insert_draft_model::stage(s,child_writes,2,key_two_generation,insert_draft_model::commit)!=0); insert_draft_model::commit(s, child_writes); assert(insert_draft_model::read(s,4)==1);
    insert_draft_model::apply(s,0); assert(insert_draft_model::valid(s));
    assert(insert_draft_model::group_key(s,0,0)==1 && insert_draft_model::group_key(s,0,1)==3 && insert_draft_model::group_key(s,0,2)==2);
    assert(insert_draft_model::read(s,4)==1);
    print("PASS keyed insert_at shifts rows and retains existing key state");
}
""")
binary = OUT / "fixture"; subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
subprocess.run([str(binary)], cwd=ROOT, env=env, check=True)
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"; client = OUT / "generated/client.goose"
client.write_text(client.read_text().replace("fn main() {}", "export fn test_seed() { image[0] = insert_draft_model::initial(); resumed = true; }\nfn main() {}"))
subprocess.run([str(tool / "bin/goosew"), str(client), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
subprocess.run(["node", str(ROOT / "tests/collection_insert_draft.mjs")], cwd=ROOT, env=env, check=True)
