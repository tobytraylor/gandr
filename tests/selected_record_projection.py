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
GSXC = Path(os.environ.get("GANDR_GSXC", ROOT / "scripts/gsxc"))
subprocess.run([str(GSXC), str(SOURCE), "--namespace", "selected_record_projection_model", "--out", str(GEN)], cwd=ROOT, env=env, check=True)
if "GANDR_GSXC" not in os.environ:
    GSXC = ROOT / "build/gsxc"
manifest = json.loads((GEN / "manifest.json").read_text())
selected = next(f for f in manifest["fields"] if f["name"] == "selectedUser")
assert selected["kind"] == "memo"
inputs = {f["name"]: f["id"] for f in manifest["fields"] if f["name"] in ["users", "selectedIndex"]}
assert selected["deps"] == (1 << inputs["users"]) | (1 << inputs["selectedIndex"]), selected
assert len(manifest["events"]) == 8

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
    assert(selected_record_projection_model::stage(s,q,1,selected_record_projection_model::commit)!=0); selected_record_projection_model::commit(s,q); save(s,a[3],a[4]);
    selected_record_projection_model::stage(s,q,0,selected_record_projection_model::commit); selected_record_projection_model::commit(s,q); save(s,a[5],a[6]);
    assert(selected_record_projection_model::stage(s,q,2,selected_record_projection_model::commit)!=0); selected_record_projection_model::commit(s,q); save(s,a[7],a[8]);
    assert(selected_record_projection_model::stage(s,q,3,selected_record_projection_model::commit)!=0); selected_record_projection_model::commit(s,q); save(s,a[9],a[10]);
    assert(selected_record_projection_model::stage(s,q,4,selected_record_projection_model::commit)!=0); selected_record_projection_model::commit(s,q); save(s,a[11],a[12]);
    assert(selected_record_projection_model::stage(s,q,5,selected_record_projection_model::commit)==0); save(s,a[13],a[14]);
    assert(selected_record_projection_model::stage(s,q,6,selected_record_projection_model::commit)==0); save(s,a[15],a[16]);
    assert(selected_record_projection_model::stage(s,q,7,selected_record_projection_model::commit)!=0); selected_record_projection_model::commit(s,q); save(s,a[17],a[18]);
    var bad=s; bad.v0=9; assert(!selected_record_projection_model::valid(bad)); assert(write_file(a[19],to_bytes([bad])));
}
''')
binary = OUT / "native"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
paths = []
for i in range(9):
    paths += [OUT / f"state-{i}.bin", OUT / f"state-{i}.html"]
paths.append(OUT / "bad-frame.bin")
subprocess.run([str(binary), *map(str, paths)], cwd=ROOT, env=env, check=True)
expected = [("Denver", "false"), ("Austin", "true"), ("Austin", "true"), ("Denver", "false"), ("Boulder", "false"), ("Boulder", "false"), ("Boulder", "false"), ("Boulder", "false"), ("Reno", "false")]
for i, (city, active) in enumerate(expected):
    markup = (OUT / f"state-{i}.html").read_text()
    assert city in markup and active in markup, (i, city, active, markup)
assert (OUT / "state-6.html").read_bytes() == (OUT / "state-5.html").read_bytes()
assert (OUT / "state-7.html").read_bytes() == (OUT / "state-5.html").read_bytes()
assert (OUT / "state-0.bin").stat().st_size > 0

client = GEN / "client.goose"
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(client), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
event_ids = {}
for event in manifest["events"]:
    code = " ".join(item.get("code", "") for item in event.get("instructions", []))
    if code.strip() == "1": event_ids["select"] = event["id"]
    elif "__gsx_callback_arg" in code: event_ids["callback"] = event["id"]
    elif code.strip() == "9": event_ids["bad"] = event["id"]
    elif "__gsx_remove" in code: event_ids["shrink"] = event["id"]
    elif code.strip() == "0": event_ids["recover"] = event["id"]
    elif "item_User(s.v1, 1)" in code and "Reno" not in code: event_ids["reverse"] = event["id"]
    elif "Boulder" in code: event_ids["draft"] = event["id"]
    elif "id: 3" in code or "Reno" in code: event_ids["replace"] = event["id"]
binding_ids = [item["id"] for item in manifest["bindings"] if item.get("kind") == "text"]
assert len(binding_ids) == 2 and len(event_ids) == 8, (manifest, event_ids)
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
    result = subprocess.run([str(GSXC), str(path), "--namespace", "selected_record_projection_model", "--out", str(GEN)], cwd=ROOT, env=env, text=True, capture_output=True)
    assert result.returncode != 0 and needle in result.stdout + result.stderr, (name, result.stdout + result.stderr)
    assert snapshot(GEN) == baseline, name

reject("reject_selected_write", SOURCE.read_text().replace("selectedIndex = 1", "selectedUser = users[1]") , "writable signal")
reject("reject_selected_field_write", SOURCE.read_text().replace("selectedIndex = 1", "selectedUser.address.city = \"bad\"") , "direct member writes are not supported in event handlers")
reject("reject_selected_update", SOURCE.read_text().replace("selectedIndex = 1", "update(selectedUser) { draft => draft.address.city = \"bad\"; }") , "writable record or bounded record-list signal")

# Independent indices make each direct member path prove its own bounds guard.
direct = OUT / "direct-fields"; direct.mkdir(exist_ok=True)
direct_source = direct / "DirectFields.gsx"
direct_source.write_text('import conditional_helpers from ' + json.dumps(os.path.relpath(ROOT / 'examples/reactivity/conditional_helpers', direct)) + ';\n' + '''struct Address { city: string }
struct User { id: i64, address: Address, active: bool }
fn App() {
    signal users = [User { id: 1, address: Address { city: "Denver" }, active: true }];
    signal idIndex = 0; signal cityIndex = 0; signal lengthIndex = 0;
    signal seedIndex = 0; signal snapshot = untrack(users[seedIndex]);
    signal snapshotId = snapshot.id;
    signal selectedId = -users[idIndex].id;
    signal selectedCity = users[cityIndex].address.city;
    signal selectedLength = users[lengthIndex].address.city.len * 2;
    signal formulaLeft = 0; signal formulaRight = 0;
    signal inlineIndex = 0; signal propertyIndex = 0; signal helperIndex = 0;
    signal lazyIndex = 9; signal choose = false; signal effectIndex = 0;
    signal pendingCount = 0; signal eagerIndex = 0; signal otherIndex = 0;
    signal gateAnd = false; signal gateOr = true; signal rightIndex = 9;
    fn activateThenFlush() { choose = true; flush(); }
    effect(users[effectIndex].id * 4) { value => print(value); }
    signal total = users[formulaLeft].id + users[formulaRight].id;
    signal helperValue = conditional_helpers::trace(users[helperIndex].id > 0);
    signal lazyValue = choose ? users[lazyIndex].id : 7;
    signal eagerPair = choose ? users[eagerIndex].id : 8;
    signal alwaysRead = users[eagerIndex].id;
    signal otherValue = choose ? 9 : users[otherIndex].id;
    signal guardedAnd = gateAnd && users[rightIndex].active;
    signal guardedOr = gateOr || users[rightIndex].active;
    signal lazyAnd = false && users[lazyIndex].id > 0;
    signal lazyOr = true || users[lazyIndex].id > 0;
    return <main><p>{selectedId}</p><p>{selectedCity}</p><p>{selectedLength}</p>
        <p>{users[inlineIndex].id + 100}</p>
        <button disabled={users[propertyIndex].id > 9}>Property</button>
        <button onClick={() => idIndex = 9}>Bad id</button>
        <button onClick={() => cityIndex = 9}>Bad city</button>
        <button onClick={() => lengthIndex = 9}>Bad length</button>
        <button onClick={() => formulaLeft = 9}>Bad left</button>
        <button onClick={() => formulaRight = 9}>Bad right</button>
        <button onClick={() => inlineIndex = 9}>Bad inline</button>
        <button onClick={() => propertyIndex = 9}>Bad property</button>
        <button onClick={() => helperIndex = 9}>Bad helper</button>
        <button onClick={() => effectIndex = 9}>Bad effect trigger</button>
        <button onClick={() => seedIndex = 9}>Move untracked index</button>
        <button onClick={() => lazyIndex = 8}>Move inactive index</button>
        <button onClick={() => activateThenFlush()}>Activate invalid selection</button>
        <button onClick={() => lazyIndex = 0}>Repair index</button>
        <button onClick={() => choose = true}>Activate selection</button>
        <button onClick={() => pendingCount++}>Stage unrelated write</button>
        <button onClick={() => eagerIndex = 9}>Invalid eager pair</button>
        <button onClick={() => choose = flush() { true }}>Flush then assign selection</button>
        <button onClick={() => otherIndex = 9}>Move inactive false-arm index</button>
        <button onClick={() => choose = false}>Activate false arm</button>
        <button onClick={() => rightIndex = 10}>Move inactive right operand</button>
        <button onClick={() => gateAnd = true}>Activate AND operand</button>
        <button onClick={() => gateOr = false}>Activate OR operand</button>
        <button onClick={() => rightIndex = 0}>Repair right operand</button></main>;
}
''')
direct_gen = direct / "generated"
subprocess.run([str(GSXC), str(direct_source), "--namespace", "direct_selection_model", "--out", str(direct_gen)], cwd=ROOT, env=env, check=True)
direct_manifest = json.loads((direct_gen / "manifest.json").read_text())
direct_fields = {field["name"]: field["id"] for field in direct_manifest["fields"]}
direct_probe = direct / "fixture.goose"
direct_probe.write_text('import conditional_helpers from ' + json.dumps(os.path.relpath(ROOT / 'examples/reactivity/conditional_helpers', direct)) + ';\n' + '''import std; import direct_selection_model from "./generated";
fn main() {
    var s=direct_selection_model::initial(); var q=direct_selection_model::Writes{};
    assert(direct_selection_model::valid(s));
    for event in 9 {
        assert(direct_selection_model::stage(s,q,event as i32,direct_selection_model::commit)==0);
        assert(s.list_error==1 && q.mask==0 && direct_selection_model::valid(s));
    }
    assert(s.v__ID__==(-1) && s.v__LENGTH__==12 && s.v__TOTAL__==2);
    assert(direct_selection_model::stage(s,q,9,direct_selection_model::commit)!=0);
    direct_selection_model::commit(s,q);
    assert(s.list_error==0 && s.v__SEED_INDEX__==9 && s.v__SNAPSHOT__==1 && direct_selection_model::valid(s));
    assert(direct_selection_model::stage(s,q,10,direct_selection_model::commit)!=0);
    direct_selection_model::commit(s,q);
    assert(s.v__LAZY_INDEX__==8 && s.v__LAZY_VALUE__==7 && s.v__LAZY_AND__==0 && s.v__LAZY_OR__==1 && direct_selection_model::valid(s));
    // An eager read still guards the pair when a preceding lazy read is inactive.
    assert(direct_selection_model::stage(s,q,15,direct_selection_model::commit)==0);
    assert(s.list_error==1 && q.mask==0 && s.v__EAGER_INDEX__==0);
    assert(direct_selection_model::stage(s,q,14,direct_selection_model::commit)!=0);
    let prior = q.mask;
    assert(direct_selection_model::stage(s,q,13,direct_selection_model::commit)==0);
    assert(s.list_error==1 && q.mask==prior && s.v__COUNT__==0);
    assert(direct_selection_model::stage(s,q,11,direct_selection_model::commit)==0);
    assert(s.v__LAZY_INDEX__==8 && s.v__CHOOSE__==0 && s.list_error==1 && q.mask==prior && direct_selection_model::valid(s));
    // A flush result write rejects after publishing the prior unrelated write.
    assert(direct_selection_model::stage(s,q,16,direct_selection_model::commit)==prior);
    assert(s.v__CHOOSE__==0 && s.v__COUNT__==1 && q.mask==0 && s.list_error==1);
    assert(direct_selection_model::stage(s,q,12,direct_selection_model::commit)!=0); direct_selection_model::commit(s,q);
    assert(s.v__LAZY_INDEX__==0 && s.v__CHOOSE__==0 && direct_selection_model::valid(s));
    assert(direct_selection_model::stage(s,q,13,direct_selection_model::commit)!=0); direct_selection_model::commit(s,q);
    assert(s.v__CHOOSE__==1 && s.v__LAZY_VALUE__==1 && direct_selection_model::valid(s));
    var forged=s; forged.v__LAZY_INDEX__=9; assert(!direct_selection_model::valid(forged));
    assert(direct_selection_model::stage(s,q,17,direct_selection_model::commit)!=0);
    direct_selection_model::commit(s,q);
    assert(s.v__OTHER_INDEX__==9 && s.v__OTHER_VALUE__==9 && s.v__CHOOSE__==1);
    assert(direct_selection_model::stage(s,q,18,direct_selection_model::commit)==0);
    assert(s.v__CHOOSE__==1 && s.list_error==1 && q.mask==0 && direct_selection_model::valid(s));
    assert(direct_selection_model::stage(s,q,19,direct_selection_model::commit)!=0);
    direct_selection_model::commit(s,q);
    assert(s.v__RIGHT_INDEX__==10 && s.v__GUARDED_AND__==0 && s.v__GUARDED_OR__==1);
    for event in [20,21] {
        assert(direct_selection_model::stage(s,q,event as i32,direct_selection_model::commit)==0);
        assert(s.list_error==1 && direct_selection_model::valid(s));
    }
    assert(direct_selection_model::stage(s,q,22,direct_selection_model::commit)!=0);
    assert(direct_selection_model::stage(s,q,20,direct_selection_model::commit)!=0);
    assert(direct_selection_model::stage(s,q,21,direct_selection_model::commit)!=0);
    direct_selection_model::commit(s,q);
    assert(s.v__RIGHT_INDEX__==0 && s.v__GUARDED_AND__==1 && s.v__GUARDED_OR__==1 && direct_selection_model::valid(s));
    print("PASS eager bounds, guarded ternary and logical reads, state validation, and write rejection");
}
'''.replace('__ID__',str(direct_fields['selectedId'])).replace('__LENGTH__',str(direct_fields['selectedLength'])).replace('__SEED_INDEX__',str(direct_fields['seedIndex'])).replace('__SNAPSHOT__',str(direct_fields['snapshotId'])).replace('__TOTAL__',str(direct_fields['total'])).replace('__LAZY_INDEX__',str(direct_fields['lazyIndex'])).replace('__LAZY_VALUE__',str(direct_fields['lazyValue'])).replace('__LAZY_AND__',str(direct_fields['lazyAnd'])).replace('__LAZY_OR__',str(direct_fields['lazyOr'])).replace('__CHOOSE__',str(direct_fields['choose']))
   .replace('__EAGER_INDEX__',str(direct_fields['eagerIndex'])).replace('__COUNT__',str(direct_fields['pendingCount']))
   .replace('__OTHER_INDEX__',str(direct_fields['otherIndex'])).replace('__OTHER_VALUE__',str(direct_fields['otherValue']))
   .replace('__RIGHT_INDEX__',str(direct_fields['rightIndex'])).replace('__GUARDED_AND__',str(direct_fields['guardedAnd']))
   .replace('__GUARDED_OR__',str(direct_fields['guardedOr'])))
direct_binary = direct / "native"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(direct_binary), str(direct_probe)], cwd=ROOT, env=env, check=True)
direct_stdout = direct / "native.txt"
with direct_stdout.open("w") as stream:
    subprocess.run([str(direct_binary)], cwd=ROOT, env=env, check=True, stdout=stream)
assert direct_stdout.read_text().splitlines().count('selector') == 1, 'bounds admission must not execute the helper'
direct_wasm = direct / "conformance.wasm"
subprocess.run([str(tool / "bin/goosew"), str(direct_probe), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(direct_wasm)], cwd=ROOT, env=env, check=True)
subprocess.run(["node", str(ROOT / "tests/wasm_stdout_parity.mjs"), str(direct_wasm), str(direct_stdout)], cwd=ROOT, env=env, check=True)
active_initial = direct / "BadInitial.gsx"
invalid = direct_source.read_text().replace("signal choose = false", "signal choose = true")
active_initial.write_text(invalid)
before = snapshot(direct_gen)
result = subprocess.run([
    str(GSXC), str(active_initial), "--namespace", "direct_selection_model",
    "--out", str(direct_gen), "--diagnostics", "json",
], cwd=ROOT, env=env, capture_output=True, text=True)
assert result.returncode == 1 and not result.stderr, result.stdout + result.stderr
diagnostic = json.loads(result.stdout)
line, text = next((i, line) for i, line in enumerate(invalid.splitlines(), 1) if "signal lazyIndex = 9;" in line)
column = text.index("9;") + 1
assert diagnostic["message"] == "initial selection index 9 is outside the 1-item list; initialize a valid index or keep the branch inactive", diagnostic
assert diagnostic["location"] == {"file": str(active_initial), "line": line, "column": column,
                                  "columnUnit": "unicode-codepoint"}, diagnostic
assert diagnostic["excerpt"] == {"text": text, "caretColumn": column, "columnUnit": "unicode-codepoint"}, diagnostic
assert snapshot(direct_gen) == before
print("PASS active invalid literal initialization rejects at the authored index")
print("PASS selected record memo source/native/Wasm artifacts and read-only rejection checks")
