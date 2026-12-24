#!/usr/bin/env python3
"""Focused proof for bounded computed integer keyed selectors (B010)."""
from pathlib import Path
import json, os, re, shutil, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/b010_computed_keyed_keys"
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "examples/reactivity/ComputedKeys.gsx"
subprocess.run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--out", str(OUT), "--namespace", "computed_keyed_keys"], cwd=ROOT, check=True)
manifest = json.loads((OUT / "manifest.json").read_text())
assert len(manifest["keyed"]) == 1, manifest
assert manifest["keyed"][0]["keyField"] == ""
assert "item" in manifest["keyed"][0]["keyExpression"]
item_fields = manifest["keyed"][0]["itemFields"]

def event_id(needle):
    for event in manifest["events"]:
        if any(needle in instruction.get("code", "") for instruction in event.get("instructions", [])):
            return event["id"]
    raise AssertionError(f"missing event: {needle}")

reverse = event_id("item_Row(s.v0, 1)")
same = event_id("Ada updated")
changed = event_id("Ada remounted")
duplicate = event_id("Ada duplicate")
click = next(field["id"] for field in manifest["fields"] if field["name"] == "clicks")

fixture = OUT / "fixture.goose"
fixture.write_text(f'''import std;
import os;
import computed_keyed_keys;
fn main() {{
    let a=args(); var s=computed_keyed_keys::initial();
    assert(computed_keyed_keys::group_key(s,0,0)==-97 && computed_keyed_keys::group_key(s,0,1)==-195);
    for i in a.len {{ if i<3 {{ continue; }} let event,ok=parse_int(a[i]); assert(ok); computed_keyed_keys::apply(s,event as i32); }}
    assert(computed_keyed_keys::valid(s));
    if a.len>3 && a[3]=="{duplicate}" {{ var before=computed_keyed_keys::initial(); before.list_error=s.list_error; assert(to_bytes([before])==to_bytes([s])); }}
    var image:computed_keyed_keys::State[1]=[s]; assert(write_file(a[1],to_bytes(image)));
    var html:u8[>..]=[]; computed_keyed_keys::html(html,s); assert(write_file(a[2],html));
    var forged=computed_keyed_keys::initial(); forged.v0.items[1].group=2; forged.v0.items[1].rank=52; forged.v{item_fields[1]}=forged.v0.items[1];
    assert(computed_keyed_keys::valid_List_Row(forged.v0)); assert(forged.v{item_fields[0]}==forged.v0.items[0] && forged.v{item_fields[1]}==forged.v0.items[1]);
    assert(!computed_keyed_keys::keys_group0(forged.v0));
    assert(!computed_keyed_keys::valid(forged)); var bad_image:computed_keyed_keys::State[1]=[forged]; assert(write_file("{OUT}/bad-key.bin",to_bytes(bad_image)));
}}
''')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "fixture"), str(fixture)], cwd=ROOT, check=True)

def native(name, events):
    state, html = OUT / f"{name}.bin", OUT / f"{name}.html"
    subprocess.run([str(OUT / "fixture"), str(state), str(html), *map(str, events)], cwd=ROOT, check=True)
    return state.read_bytes(), html.read_text()

initial, initial_html = native("initial", [])
reordered, reordered_html = native("reordered", [reverse])
same_state, same_html = native("same-key", [same])
changed_state, changed_html = native("changed-key", [changed])
duplicate_state, duplicate_html = native("duplicate", [duplicate])
assert "Ada" in initial_html and "Grace" in initial_html
assert reordered_html.index("Grace") < reordered_html.index("Ada")
assert "Ada updated" in same_html and "99" in same_html
assert duplicate_html == initial_html
assert changed_state != initial

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "app.wasm")], cwd=ROOT, check=True)
env = {**os.environ, "GANDR_COMPUTED_KEYED_OUT": str(OUT), "GANDR_COMPUTED_KEYED_REVERSE": str(reverse), "GANDR_COMPUTED_KEYED_SAME": str(same), "GANDR_COMPUTED_KEYED_CHANGED": str(changed), "GANDR_COMPUTED_KEYED_DUPLICATE": str(duplicate), "GANDR_COMPUTED_KEYED_CLICK": str(click)}
subprocess.run(["node", str(ROOT / "tests/computed_keyed_keys.mjs")], cwd=ROOT, env=env, check=True)

valid_bytes = initial
bad_dir = OUT.parent / "b010_computed_keyed_keys-negative"
bad_dir.mkdir(exist_ok=True)
def snapshot_outputs():
    return {str(p.relative_to(OUT)): p.read_bytes() for p in OUT.rglob("*")
            if p.is_file()}

source = SOURCE.read_text()
cases = [
    ("call", "return row.group * -100 + row.rank * 2 - 1;", "return helper(row.group);"),
    ("conditional", "return row.group * -100 + row.rank * 2 - 1;", "return row.rank > 0 ? row.group : row.rank;"),
    ("text", "return row.group * -100 + row.rank * 2 - 1;", "return row.label;"),
    ("division", "return row.group * -100 + row.rank * 2 - 1;", "return row.group / row.rank;"),
    ("modulo", "return row.group * -100 + row.rank * 2 - 1;", "return row.group % row.rank;"),
    ("logical", "return row.group * -100 + row.rank * 2 - 1;", "return row.group && row.rank;"),
    ("depth", "return row.group * -100 + row.rank * 2 - 1;", "return " + " + ".join(["row.group"] * 70) + ";"),
]
for name, old, replacement in cases:
    bad = bad_dir / f"{name}.gsx"
    bad.write_text(source.replace(old, replacement))
    before = snapshot_outputs()
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--out", str(OUT), "--namespace", "computed_keyed_keys", "--diagnostics", "json"], cwd=ROOT, text=True, capture_output=True)
    assert result.returncode != 0, (name, result.stdout, result.stderr)
    assert not result.stderr, (name, result.stderr)
    diagnostic = json.loads(result.stdout)
    expected = "key functions must return an i64 or string field matching the selected record member" if name == "text" else "key functions require a direct i64 or string field, or pure integer arithmetic"
    assert diagnostic["message"] == expected, (name, diagnostic)
    location = diagnostic["location"]
    assert location["file"] == str(bad) and location["line"] > 0, (name, diagnostic)
    assert snapshot_outputs() == before, name

(OUT / "qualification.json").write_text(json.dumps({"native": True, "wasmExecuted": True, "compositeExpression": "group * -100 + rank * 2 - 1", "duplicateRejected": True, "sourceLocatedRejections": len(cases), "fullSuiteRun": False}, indent=2) + "\n")
print("PASS computed integer keyed native/Wasm, reorder, same-key update, remount, stale/duplicate and rejection proofs")
