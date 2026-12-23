#!/usr/bin/env python3
"""Native/Wasm proof that untrack clears all leaf publication metadata."""
from pathlib import Path
import json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/untrack-leaf-tracking"
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
source = ROOT / "examples/reactivity/UntrackLeafTracking.gsx"
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "untrack_leaf_tracking", "--out", str(OUT / "generated")], cwd=ROOT, env=env, check=True)
manifest = json.loads((OUT / "generated/manifest.json").read_text())
codes = [binding["code"] for binding in manifest["bindings"]]
assert codes[:5] == ["(s.v0).age", "(s.v0).age", "(((s.v0).age) + (s.v1))", "(((s.v0).age) + (s.v1))", "((s.v0).name).len"]
fixture = OUT / "generated/fixture.goose"
fixture.write_text('''import std;\nimport os;\nimport base64;\nimport untrack_leaf_tracking;\nfn main() { var s = untrack_leaf_tracking::initial(); let argv = args(); for i in argv.len { if i == 0 { continue; } let id,ok=parse_int(argv[i]); assert(ok); untrack_leaf_tracking::apply(s,id as i32); assert(untrack_leaf_tracking::valid(s)); } var image: untrack_leaf_tracking::State[1] = [s]; var out:u8[>..]=[]; base64::encode(out, to_bytes(image)); print(out); }\n''')
native = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, env=env, check=True)
initial = subprocess.check_output([str(native)], cwd=ROOT, env=env, text=True).strip()
(OUT / "initial.b64").write_text(initial)
events = {"age": 0, "name": 1, "offset": 2}
(OUT / "events.json").write_text(json.dumps(events))
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(OUT / "generated/client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
subprocess.run(["node", str(ROOT / "tests/untrack_leaf_tracking.mjs")], cwd=ROOT, env=env, check=True)
print("PASS native state image and generated Wasm untrack leaf regression")
