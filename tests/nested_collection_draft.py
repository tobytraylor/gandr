#!/usr/bin/env python3
"""Focused native/Wasm compile and native HTML proof for nested list drafts."""
from pathlib import Path
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/b009-nested-collection-draft"
SOURCE = ROOT / "examples/records/NestedCollectionDraft.gsx"
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
subprocess.run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--namespace",
                "nested_collection_draft_model", "--out", str(OUT / "generated")],
               cwd=ROOT, env=env, check=True)
manifest = json.loads((OUT / "generated/manifest.json").read_text())
assert manifest["fields"][-1]["type"].startswith("List_")
model = OUT / "generated/nested_collection_draft_model.goose"
assert "fn commit" in model.read_text()

fixture = OUT / "generated/fixture.goose"
fixture.write_text("""import std;
import os;
import nested_collection_draft_model;
fn main() {
    let argv = args();
    var state = nested_collection_draft_model::initial();
    var before: u8[>..] = []; nested_collection_draft_model::html(before, state);
    var writes = nested_collection_draft_model::Writes{};
    nested_collection_draft_model::stage(state, writes, 0, nested_collection_draft_model::commit);
    nested_collection_draft_model::commit(state, writes);
    var after: u8[>..] = []; nested_collection_draft_model::html(after, state);
    assert(write_file(argv[1], before)); assert(write_file(argv[2], after));
}
""")
binary = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)],
               cwd=ROOT, env=env, check=True)
before = OUT / "before.html"; after = OUT / "after.html"
subprocess.run([str(binary), str(before), str(after)], cwd=ROOT, env=env, check=True)
before_text = before.read_text(); after_text = after.read_text()
assert "Denver" in before_text and "false" in before_text
assert "Boulder" in after_text and "true" in after_text

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
wasm = OUT / "app.wasm"
subprocess.run([str(tool / "bin/goosew"), str(OUT / "generated/client.goose"),
                "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(wasm)],
               cwd=ROOT, env=env, check=True)
# Seed the generated client directly so this focused proof exercises the actual
# Wasm event/flush path without requiring the browser snapshot transport.
client = OUT / "generated/client.goose"
client.write_text(client.read_text().replace(
    "fn main() {}",
    "export fn test_seed() { image[0] = nested_collection_draft_model::initial(); resumed = true; }\nfn main() {}",
))
subprocess.run([str(tool / "bin/goosew"), str(client), "--stdlib", str(tool / "stdlib-web"),
                "-O2", "-o", str(wasm)], cwd=ROOT, env=env, check=True)
assert wasm.stat().st_size > 0
subprocess.run(["node", str(ROOT / "tests/nested_collection_draft.mjs")], cwd=ROOT, env=env, check=True)
print("PASS nested collection draft compiles native/Wasm and publishes nested leaves")
