#!/usr/bin/env python3
"""Native and generated-Wasm proof for keyed callback flush scopes."""
from pathlib import Path
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/keyed-callback-flush"
source = ROOT / "examples/reactivity/KeyedCallbackFlush.gsx"
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "keyed_callback_flush", "--out", str(OUT)], cwd=ROOT, env=env, check=True)
manifest = json.loads((OUT / "manifest.json").read_text())
assert len(manifest["events"]) >= 2

fixture = OUT / "fixture.goose"
fixture.write_text("""import std;
import os;
import base64;
import keyed_callback_flush;
fn main() {
    var s = keyed_callback_flush::initial();
    for i in args().len {
        if i == 0 { continue; }
        let id, ok = parse_int(args()[i]); assert(ok);
        keyed_callback_flush::apply_scoped(s, id as i32, 1);
        assert(keyed_callback_flush::valid(s));
    }
    let image: keyed_callback_flush::State[1] = [s];
    var encoded: u8[>..] = []; base64::encode(encoded, to_bytes(image));
    var out: u8[>..] = []; out.append("{\\"total\\":"); format(out, keyed_callback_flush::read(s, 0)); out.append(",\\"local\\":"); format(out, keyed_callback_flush::read(s, 3)); out.append(",\\"state\\":\\""); out.append(encoded); out.append("\\"}"); print(out);
}
""")
binary = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
def native_json(*commands):
    output = subprocess.check_output([str(binary), *commands], cwd=ROOT, env=env, text=True)
    return json.loads(output.strip().splitlines()[-1])

initial = native_json()
assert initial["total"] == 0 and initial["local"] == 0, initial
parent = native_json("2")
assert parent["total"] == 3, parent
row = native_json("3")
assert row["local"] == 3, row
stale = native_json("1", "3")
assert stale["local"] == 0, stale
sequence = native_json("0", "3", "2", "3")
assert sequence["total"] == 3 and sequence["local"] == 0, sequence
retire = native_json("4")
assert retire["total"] == 3 and retire["local"] == 0, retire
(OUT / "initial.json").write_text(json.dumps(initial))
print("PASS keyed callback flush native generation guard and staged publication")

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
assert (OUT / "app.wasm").stat().st_size > 0
subprocess.run(["node", str(ROOT / "tests/keyed_callback_flush.mjs")], cwd=ROOT, env=env, check=True)
