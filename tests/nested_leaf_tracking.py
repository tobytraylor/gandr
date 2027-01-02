#!/usr/bin/env python3
"""Native/Wasm proof for bounded nested record leaf publication."""
from pathlib import Path
import base64, json, os, re, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/nested-leaf-tracking"; GEN = OUT / "generated"
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
source = ROOT / "examples/reactivity/NestedLeafTracking.gsx"
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "nested_leaf_tracking", "--out", str(GEN)], cwd=ROOT, env=env, check=True)
manifest = json.loads((GEN / "manifest.json").read_text()); assert len(manifest["events"]) == 4; assert len(manifest["bindings"]) == 5
fixture = GEN / "fixture.goose"
memo = next(field["id"] for field in manifest["fields"] if field["name"] == "localZip")
# A sentinel distinguishes skipped evaluation from recalculating an equal value.
fixture.write_text(f"""
import std;
import os;
import base64;
import nested_leaf_tracking;

fn check_memo() {{
    var s = nested_leaf_tracking::initial();
    s.v{memo} = -1;
    nested_leaf_tracking::apply(s, 0);
    assert(s.v{memo} == -1);
    nested_leaf_tracking::apply(s, 1);
    assert(s.v{memo} == 401);
}}

fn main() {{
    check_memo();
    var s = nested_leaf_tracking::initial();
    let argv = args();
    for i in argv.len {{
        if i > 0 {{
            let id, ok = parse_int(argv[i]);
            assert(ok);
            nested_leaf_tracking::apply(s, id as i32);
            assert(nested_leaf_tracking::valid(s));
        }}
    }}
    var image: nested_leaf_tracking::State[1] = [s];
    var out: u8[>..] = [];
    base64::encode(out, to_bytes(image));
    out.push(124);
    var html: u8[>..] = [];
    nested_leaf_tracking::html(html, s);
    out.append(html);
    print(out);
}}
""")
binary = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
def native(*events): return subprocess.check_output([str(binary), *map(str, events)], cwd=ROOT, env=env, text=True).strip().split("|", 1)
def paragraphs(markup): return re.findall(r'<p[^>]*><span[^>]*>(.*?)</span></p>', markup)
image, initial = native(); assert base64.b64decode(image); assert paragraphs(initial) == ["Boulder", "80302", "Denver", "true", "302"]
assert paragraphs(native(0)[1]) == ["Golden", "80302", "Denver", "true", "302"]
assert paragraphs(native(1)[1]) == ["Boulder", "80401", "Denver", "true", "401"]
assert paragraphs(native(2)[1]) == ["Boulder", "80302", "Golden", "true", "302"]
assert paragraphs(native(3)[1]) == ["Boulder", "80302", "Denver", "false", "302"]
(OUT / "initial.b64").write_text(image)
ids = {}
for key, needle in [("home_city", "home: Record_Address {city: av::text(\"Golden\")"), ("home_zip", "zip: 80401"), ("office_city", "office: Record_Address {city: av::text(\"Golden\")"), ("active", "active: (if false")]: ids[key] = next(e["id"] for e in manifest["events"] if needle in e["instructions"][0]["code"])
(OUT / "events.json").write_text(json.dumps(ids))
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(GEN / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
subprocess.run(["node", str(ROOT / "tests/nested_leaf_tracking.mjs")], cwd=ROOT, env=env, check=True)
print("PASS native and generated Wasm nested record leaf publication")
