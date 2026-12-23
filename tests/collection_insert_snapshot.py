#!/usr/bin/env python3
from pathlib import Path
import os, subprocess

ROOT = Path(__file__).resolve().parents[1]; OUT = ROOT / "build/b010-insert-snapshot"; OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "examples/reactivity/CollectionInsertSnapshot.gsx"; env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
subprocess.run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--namespace", "insert_snapshot_model", "--out", str(OUT / "generated")], cwd=ROOT, env=env, check=True)
fixture = OUT / "generated/fixture.goose"; fixture.write_text("""import std;
import os;
import insert_snapshot_model;
fn main() {
    let argv = args(); var s = insert_snapshot_model::initial(); var out: u8[>..] = [];
    insert_snapshot_model::html(out,s); assert(write_file(argv[1],out)); var w=insert_snapshot_model::Writes{}; assert(insert_snapshot_model::stage(s,w,0,insert_snapshot_model::commit)!=0); insert_snapshot_model::commit(s,w); out.clear(); insert_snapshot_model::html(out,s); assert(write_file(argv[2],out));
}
""")
binary = OUT / "fixture"; subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
before, after = OUT / "before.html", OUT / "after.html"; subprocess.run([str(binary), str(before), str(after)], cwd=ROOT, env=env, check=True)
assert ">1</span>" in before.read_text() and ">2</span>" in before.read_text()
assert after.read_text().find(">2</span>") < after.read_text().find(">1</span>"), "insert_at must snapshot draft[1] before shifting"
print("PASS insert_at snapshots draft-sourced value before shifting")
