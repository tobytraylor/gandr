#!/usr/bin/env python3
"""Keyed identity proof for structural list drafts."""
from pathlib import Path
import json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]; OUT = ROOT / "build/b010-keyed-draft"; OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "examples/reactivity/CollectionKeyedDraft.gsx"
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
subprocess.run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--namespace", "keyed_draft_model", "--out", str(OUT / "generated")], cwd=ROOT, env=env, check=True)
manifest = json.loads((OUT / "generated/manifest.json").read_text()); assert manifest["keyed"][0]["capacity"] == 8
fixture = OUT / "generated/fixture.goose"
fixture.write_text("""import std;
import keyed_draft_model;
fn main() {
    var s = keyed_draft_model::initial(); assert(keyed_draft_model::valid(s));
    assert(keyed_draft_model::group_key(s,0,0)==1 && keyed_draft_model::group_key(s,0,1)==2);
    let key_one_generation = keyed_draft_model::group_generation(s,0,0);
    let key_two_generation = keyed_draft_model::group_generation(s,0,1);
    var child_writes = keyed_draft_model::Writes{}; assert(keyed_draft_model::stage(s,child_writes,3,key_two_generation,keyed_draft_model::commit)!=0); keyed_draft_model::commit(s,child_writes); assert(keyed_draft_model::read(s,4)==1);
    keyed_draft_model::apply(s,0); assert(keyed_draft_model::valid(s));
    assert(keyed_draft_model::group_key(s,0,2)==3 && keyed_draft_model::read(s,4)==1);
    keyed_draft_model::apply(s,1); assert(keyed_draft_model::valid(s));
    assert(keyed_draft_model::group_key(s,0,0)==2 && keyed_draft_model::group_key(s,0,1)==3);
    assert(keyed_draft_model::read(s,4)==1);
    var stale = keyed_draft_model::Writes{};
    assert(keyed_draft_model::stage(s,stale,2,key_one_generation,keyed_draft_model::commit)==0);
    print("PASS keyed structural drafts retain key state and reject stale removed-row events");
}
""")
binary = OUT / "fixture"; subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
subprocess.run([str(binary)], cwd=ROOT, env=env, check=True)
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"; client = OUT / "generated/client.goose"
client.write_text(client.read_text().replace("fn main() {}", "export fn test_seed() { image[0] = keyed_draft_model::initial(); resumed = true; }\nfn main() {}"))
subprocess.run([str(tool / "bin/goosew"), str(client), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
subprocess.run(["node", str(ROOT / "tests/collection_keyed_draft.mjs")], cwd=ROOT, env=env, check=True)
