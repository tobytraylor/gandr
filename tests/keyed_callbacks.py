#!/usr/bin/env python3
"""Native/Wasm source-backed proof for callback props in keyed rows."""
from pathlib import Path
import json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/keyed_callbacks"
source = ROOT / "examples/reactivity/KeyedCallbacks.gsx"
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "keyed_callbacks", "--out", str(OUT)], cwd=ROOT, env=env, check=True)
manifest = json.loads((OUT / "manifest.json").read_text())
assert any(x["component"] == "Forward" for x in manifest["instances"])
fixture = OUT / "fixture.goose"
fixture.write_text(r'''import std;
import os;
import json;
import base64;
import keyed_callbacks;
fn main() {
    var s = keyed_callbacks::initial();
    for i in args().len {
        if i == 0 { continue; }
        let command = args()[i]; var split: i64 = -1;
        for c,j in command { if c == ':' { split = j; break; } }
        if split < 0 { let id,ok = parse_int(command); assert(ok); keyed_callbacks::apply(s, id as i32); }
        else { let id,ok = parse_int(command[..split]); assert(ok); let gen,good = parse_int(command[split+1..]); assert(good); keyed_callbacks::apply_scoped(s, id as i32, gen); }
        assert(keyed_callbacks::valid(s));
    }
    var out: u8[>..] = []; out.append("{\"total\":"); format(out, keyed_callbacks::read(s, 0));
    out.append(",\"rows\":[");
    for i in 8 { if i > 0 { out.append(","); } format(out, keyed_callbacks::read(s, (3 + i * 2) as i32)); }
    out.append("],\"keys\":[");
    for i in keyed_callbacks::group_len(s, 0) { if i > 0 { out.append(","); } format(out, keyed_callbacks::group_key(s, 0, i)); }
    let image: keyed_callbacks::State[1] = [s]; var encoded: u8[>..] = []; base64::encode(encoded, to_bytes(image));
    out.append("],\"state\":\""); out.append(encoded); out.append("\"}"); print(out);
}
''')
binary = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
def native(*commands):
    return json.loads(subprocess.check_output([str(binary), *map(str, commands)], cwd=ROOT, env=env, text=True))

initial = native(); assert initial["total"] == 0 and initial["keys"] == [1, 2]
(OUT / "initial.json").write_text(json.dumps(initial))
# Forwarded callback event in row 0 increments the parent's total; local click stays row-owned.
forward0 = next(e["id"] for e in manifest["events"] if e["instance"] == 2)
local0 = next(e["id"] for e in manifest["events"] if e["instance"] == 1)
row_local0 = next(e["id"] for e in manifest["events"] if e["instance"] == 3)
row_local1 = next(e["id"] for e in manifest["events"] if e["instance"] == 6)
assert native(f"{forward0}:1")["total"] == 1 and native(f"{forward0}:1")["rows"][0] == 0
assert native(f"{local0}:1")["rows"][0] == 1 and native(f"{local0}:1")["total"] == 0
assert native(f"{row_local0}:1")["rows"][0] == 1 and native(f"{row_local0}:1")["total"] == 0
reverse = next(e["id"] for e in manifest["events"] if e["instance"] == 0)
removed = next(e["id"] for e in manifest["events"] if e["instance"] == 0 and e["id"] != reverse)
assert native(f"{local0}:1", f"{row_local0}:1", reverse)["keys"] == [2, 1] and native(f"{local0}:1", f"{row_local0}:1", reverse)["rows"][0] == 2
before = native(f"{local0}:1", f"{row_local0}:1", reverse, removed)
assert before["keys"] == [1] and before["rows"][0] == 2
assert native(f"{local0}:1", f"{row_local0}:1", reverse, removed, f"{row_local1}:1") == before
print("PASS keyed callback forwarding, retained row state, and retired scoped event rejection")
subprocess.run(["node", str(ROOT / "tests/keyed_callbacks.mjs")], cwd=ROOT, env=env, check=True)
bad = OUT / "from_keyed.gsx"
bad.write_text("struct User { id: i64 }\nfn key(user: User) -> i64 { return user.id; }\nfn Provider<onSelect: fn(i64)>(children: Children) { return <>{children}</>; }\nfn Consumer() from (onSelect: fn(i64)) { return <button onClick={() => onSelect(1)}>Go</button>; }\nfn App() { signal users = [User { id: 1 }]; signal total = 0; fn select(value: i64) { total += value; } return <Provider onSelect={select}><For each={users} keyed={key}>{ user => <Consumer /> }</For></Provider>; }\n")
accepted = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--namespace", "keyed_from_accepted", "--out", str(OUT / "from_keyed")], cwd=ROOT, env=env, text=True, capture_output=True)
assert accepted.returncode == 0, accepted.stderr
print("PASS inherited callback context compiles inside keyed output ancestry")
