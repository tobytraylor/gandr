#!/usr/bin/env python3
"""Native/Wasm proof for bounded record-leaf invalidation."""
from pathlib import Path
import json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/leaf-tracking"
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
source = ROOT / "examples/reactivity/LeafTracking.gsx"
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "leaf_tracking", "--out", str(OUT / "generated")], cwd=ROOT, env=env, check=True)
manifest = json.loads((OUT / "generated/manifest.json").read_text())
assert [b["code"] for b in manifest["bindings"][:2]] == ["(s.v0).name", "(s.v0).age"]
fixture = OUT / "generated/fixture.goose"
fixture.write_text('''import std;\nimport os;\nimport base64;\nimport leaf_tracking;\nfn main() {\n    var s = leaf_tracking::initial(); let argv = args();\n    for i in argv.len { if i == 0 { continue; } let id,ok=parse_int(argv[i]); assert(ok); leaf_tracking::apply(s,id as i32); assert(leaf_tracking::valid(s)); }\n    var image: leaf_tracking::State[1] = [s]; var out:u8[>..]=[]; base64::encode(out, to_bytes(image)); print(out);\n}\n''')
binary = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
def state(*events):
    return subprocess.check_output([str(binary), *map(str, events)], cwd=ROOT, env=env, text=True).strip()
initial = state()
(OUT / "initial.b64").write_text(initial)
age = next(e["id"] for e in manifest["events"] if e["id"] == 0)
name = next(e["id"] for e in manifest["events"] if e["id"] == 1)
offset = next(e["id"] for e in manifest["events"] if e["id"] == 2)
(OUT / "events.json").write_text(json.dumps({"age": age, "name": name, "offset": offset}))
assert state(age) != initial and state(name) != initial
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(OUT / "generated/client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
subprocess.run(["node", str(ROOT / "tests/leaf_tracking.mjs")], cwd=ROOT, env=env, check=True)
print("PASS native source changes and generated Wasm leaf publication proof")
