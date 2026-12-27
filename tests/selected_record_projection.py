#!/usr/bin/env python3
"""B013 bounded read-only selected-record projection proof."""
from pathlib import Path
import json, os, shutil, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_SELECTED_RECORD_OUT", ROOT / "build/dec23-release/B013"))
GEN = OUT / "generated"
SOURCE = ROOT / "examples/records/SelectedRecordProjection.gsx"
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
subprocess.run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--namespace", "selected_record_projection_model", "--out", str(GEN)], cwd=ROOT, env=env, check=True)
manifest = json.loads((GEN / "manifest.json").read_text())
selected = next(f for f in manifest["fields"] if f["name"] == "selectedUser")
assert selected["kind"] == "memo"
inputs = {f["name"]: f["id"] for f in manifest["fields"] if f["name"] in ["users", "selectedIndex"]}
assert selected["deps"] == (1 << inputs["users"]) | (1 << inputs["selectedIndex"]), selected
assert len(manifest["events"]) == 4

model = GEN / "selected_record_projection_model.goose"
fixture = GEN / "fixture.goose"
fixture.write_text('''import std; import os; import selected_record_projection_model;
fn save(s: selected_record_projection_model::State&, state_path: string, html_path: string) {
    assert(selected_record_projection_model::valid(s));
    var image:selected_record_projection_model::State[1]=[s];
    assert(write_file(state_path,to_bytes(image)));
    var out:u8[>..]=[]; selected_record_projection_model::html(out,s);
    assert(write_file(html_path,out));
}
fn main() {
    let a=args(); var s=selected_record_projection_model::initial();
    save(s,a[1],a[2]);
    var q=selected_record_projection_model::Writes{};
    for i in 4 { let event:i32=i as i32; assert(selected_record_projection_model::stage(s,q,event,selected_record_projection_model::commit)!=0); selected_record_projection_model::commit(s,q); save(s,a[3+i*2],a[4+i*2]); }
}
''')
binary = OUT / "native"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
paths = []
for i in range(5):
    paths += [OUT / f"state-{i}.bin", OUT / f"state-{i}.html"]
subprocess.run([str(binary), *map(str, paths)], cwd=ROOT, env=env, check=True)
expected = [("Denver", "false"), ("Austin", "true"), ("Denver", "false"), ("Boulder", "false"), ("Boulder", "false")]
for i, (city, active) in enumerate(expected):
    markup = (OUT / f"state-{i}.html").read_text()
    assert city in markup and active in markup, (i, city, active, markup)
assert (OUT / "state-0.bin").stat().st_size > 0

client = GEN / "client.goose"
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(client), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
event_ids = {}
for event in manifest["events"]:
    code = " ".join(item.get("code", "") for item in event.get("instructions", []))
    if code.strip() == "1": event_ids["select"] = event["id"]
    elif "item_User(s.v1, 1)" in code and "Reno" not in code: event_ids["reverse"] = event["id"]
    elif "Boulder" in code: event_ids["draft"] = event["id"]
    elif "id: 3" in code or "Reno" in code: event_ids["replace"] = event["id"]
binding_ids = [item["id"] for item in manifest["bindings"] if item.get("kind") == "text"]
assert len(binding_ids) == 2 and len(event_ids) == 4, (manifest, event_ids)
(OUT / "trace.json").write_text(json.dumps({
    "eventIds": event_ids, "bindingIds": binding_ids,
    "initial": ["Denver", "false"], "expected": [list(x) for x in expected]
}, indent=2) + "\n")
subprocess.run(["node", str(ROOT / "tests/selected_record_projection.mjs")], cwd=ROOT, env={**env,
    "GANDR_SELECTED_RECORD_OUT": str(GEN.parent),
    "GANDR_SELECTED_RECORD_BINDINGS": json.dumps(binding_ids),
    "GANDR_SELECTED_RECORD_INITIAL": json.dumps(["Denver", "false"]),
    "GANDR_SELECTED_RECORD_EVENTS": json.dumps(event_ids)}, check=True)

def snapshot(folder):
    return {str(p.relative_to(folder)): p.read_bytes() for p in folder.rglob("*") if p.is_file()}
baseline = snapshot(GEN)
def reject(name, text, needle):
    folder = OUT / name; folder.mkdir(exist_ok=True)
    assert text != SOURCE.read_text(), name
    path = folder / "Bad.gsx"; path.write_text(text)
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(path), "--namespace", "selected_record_projection_model", "--out", str(GEN)], cwd=ROOT, env=env, text=True, capture_output=True)
    assert result.returncode != 0 and needle in result.stdout + result.stderr, (name, result.stdout + result.stderr)
    assert snapshot(GEN) == baseline, name

reject("reject_selected_write", SOURCE.read_text().replace("selectedIndex = 1", "selectedUser = users[1]") , "writable signal")
reject("reject_selected_field_write", SOURCE.read_text().replace("selectedIndex = 1", "selectedUser.address.city = \"bad\"") , "direct member writes are not supported in event handlers")
reject("reject_selected_update", SOURCE.read_text().replace("selectedIndex = 1", "update(selectedUser) { draft => draft.address.city = \"bad\"; }") , "writable record or bounded record-list signal")
print("PASS selected record memo source/native/Wasm artifacts and read-only rejection checks")
