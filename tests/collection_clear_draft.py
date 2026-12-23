#!/usr/bin/env python3
"""Native/Wasm proof for transactional clear and keyed repopulation."""
from pathlib import Path
import json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]; OUT = ROOT / "build/b010-clear-draft"; OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "examples/reactivity/CollectionClearDraft.gsx"; env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
subprocess.run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--namespace", "clear_draft_model", "--out", str(OUT / "generated")], cwd=ROOT, env=env, check=True)
manifest = json.loads((OUT / "generated/manifest.json").read_text()); assert manifest["keyed"][0]["capacity"] == 8
fixture = OUT / "generated/fixture.goose"; fixture.write_text("""import std;
import clear_draft_model;
fn main() {
    var s = clear_draft_model::initial(); assert(clear_draft_model::valid(s));
    let old_generation = clear_draft_model::group_generation(s,0,0); var row = clear_draft_model::Writes{};
    assert(clear_draft_model::stage(s,row,2,old_generation,clear_draft_model::commit)!=0); clear_draft_model::commit(s,row); assert(clear_draft_model::read(s,2)==1);
    clear_draft_model::apply(s,0); assert(clear_draft_model::valid(s)); assert(clear_draft_model::group_len(s,0)==0);
    var stale = clear_draft_model::Writes{}; assert(clear_draft_model::stage(s,stale,2,old_generation,clear_draft_model::commit)==0);
    clear_draft_model::apply(s,1); assert(clear_draft_model::valid(s)); assert(clear_draft_model::group_len(s,0)==1 && clear_draft_model::group_key(s,0,0)==1);
    assert(clear_draft_model::group_generation(s,0,0) != old_generation && clear_draft_model::read(s,2)==0);
    print("PASS clear empties keyed rows and repopulation gets fresh state");
}
""")
binary = OUT / "fixture"; subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True); subprocess.run([str(binary)], cwd=ROOT, env=env, check=True)
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"; client = OUT / "generated/client.goose"; client.write_text(client.read_text().replace("fn main() {}", "export fn test_seed() { image[0] = clear_draft_model::initial(); resumed = true; }\nfn main() {}"))
subprocess.run([str(tool / "bin/goosew"), str(client), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True); subprocess.run(["node", str(ROOT / "tests/collection_clear_draft.mjs")], cwd=ROOT, env=env, check=True)
