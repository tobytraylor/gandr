#!/usr/bin/env python3
"""Native and generated-Wasm proof for inherited callback context in keyed rows."""
from pathlib import Path
import base64, json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]; OUT = ROOT / "build/keyed-context-callbacks"; GEN = OUT
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
source = ROOT / "examples/reactivity/KeyedContextCallbacks.gsx"
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "keyed_context_callbacks", "--out", str(GEN)], cwd=ROOT, env=env, check=True)
manifest = json.loads((GEN / "manifest.json").read_text())
assert any(x["component"] == "Inherited" for x in manifest["instances"])
fixture = GEN / "fixture.goose"
fixture.write_text('''import std; import os; import base64; import keyed_context_callbacks;
fn main() { var s=keyed_context_callbacks::initial(); for i in args().len { if i==0 { continue; } let parts=args()[i]; var split:i64=-1; for c,j in parts { if c==':' { split=j; break; } } let id,ok=parse_int(parts[..split]); assert(ok); let generation,good=parse_int(parts[split+1..]); assert(good); keyed_context_callbacks::apply_scoped(s,id as i32,generation); assert(keyed_context_callbacks::valid(s)); } var out:u8[>..]=[]; format(out,keyed_context_callbacks::read(s,0)); for i in 8 { format(out,",",keyed_context_callbacks::read(s,(3+i*2) as i32)); } out.push(124); for i in keyed_context_callbacks::group_len(s,0) { if i>0 { out.push(','); } format(out,keyed_context_callbacks::group_key(s,0,i)); } out.push(124); var image:keyed_context_callbacks::State[1]=[s]; var encoded:u8[>..]=[]; base64::encode(encoded,to_bytes(image)); out.append(encoded); print(out); }
''')
binary = OUT / "fixture"; subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
def native(*events):
    text = subprocess.check_output([str(binary), *map(str, events)], cwd=ROOT, env=env, text=True).strip(); values,keys,image=text.split("|",2); return [int(x) for x in values.split(",")], [int(x) for x in keys.split(",") if x], image
initial,initial_keys,image=native(); assert initial[0]==0 and initial[1:3]==[0,0] and initial_keys==[1,2]
(OUT / "initial.b64").write_text(image)
inherited_instance = next(x["id"] for x in manifest["instances"] if x["component"] == "Inherited")
inherited = next(e["id"] for e in manifest["events"] if e["instance"] == inherited_instance)
row_instances = [x["id"] for x in manifest["instances"] if x["component"] == "UserRow"]
local = next(e["id"] for e in manifest["events"] if e["instance"] == row_instances[0])
local_second = next(e["id"] for e in manifest["events"] if e["instance"] == row_instances[1])
inherited_instances = [x["id"] for x in manifest["instances"] if x["component"] == "Inherited"]
inherited_second = next(e["id"] for e in manifest["events"] if e["instance"] == inherited_instances[1])
local_inherited_instances = [x["id"] for x in manifest["instances"] if x["component"] == "LocalInherited"]
local_inherited = next(e["id"] for e in manifest["events"] if e["instance"] == local_inherited_instances[0])
local_inherited_second = next(e["id"] for e in manifest["events"] if e["instance"] == local_inherited_instances[1])
reverse = next(e["id"] for e in manifest["events"] if e["instance"] == 1)
remove = next(e["id"] for e in manifest["events"] if e["instance"] == 1 and e["id"] != reverse)
assert native(f"{inherited}:1")[0][0] == 10, "from callback resolves nearest row callback prop, not outer provider"
assert native(f"{local_inherited}:1")[0][1] == 1, "inherited row-local callback updates its owning row"
assert native(f"{local_inherited}:1", f"{reverse}:1", f"{local_inherited}:1")[0][1] == 2, "inherited row-local callback keeps its owner after reorder"
assert native(f"{local}:1")[0][1] == 1 and native(f"{local}:1")[0][0] == 0, "row-local callback remains row-owned"
assert native(f"{local}:1", f"{reverse}:1")[0][1] == 1 and native(f"{local}:1", f"{reverse}:1")[1] == [2,1], "row state follows its key across reorder"
before = native(f"{local_second}:1", f"{inherited_second}:1", f"{local_inherited_second}:1", f"{reverse}:1", f"{remove}:1")
after = native(f"{local_second}:1", f"{inherited_second}:1", f"{local_inherited_second}:1", f"{reverse}:1", f"{remove}:1", f"{local_second}:1", f"{inherited_second}:1", f"{local_inherited_second}:1")
assert before[1] == [1] and after == before, "retired row events preserve the complete committed state image"
(OUT / "events.json").write_text(json.dumps({"inherited": inherited, "local": local, "local_inherited": local_inherited, "local_second": local_second, "inherited_second": inherited_second, "local_inherited_second": local_inherited_second, "reverse": reverse, "remove": remove}))
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"; subprocess.run([str(tool / "bin/goosew"), str(GEN / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
subprocess.run(["node", str(ROOT / "tests/keyed_context_callbacks.mjs")], cwd=ROOT, env=env, check=True)
bad = OUT / "missing.gsx"
bad.write_text("struct User { id: i64 }\nfn key(user: User) -> i64 { return user.id; }\nfn Inherited() from (onChange: fn(i64)) { return <button onClick={() => onChange(1)}>Go</button>; }\nfn UserRow(user: User) { return <li><Inherited /></li>; }\nfn App() { signal users = [User { id: 1 }]; return <For each={users} keyed={key}>{user => <UserRow user={user} />}</For>; }\n")
missing = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--namespace", "keyed_context_missing", "--out", str(OUT / "missing")], cwd=ROOT, env=env, text=True, capture_output=True)
assert missing.returncode != 0 and "missing context value" in missing.stderr.lower(), missing.stderr
print("PASS missing inherited callback context remains a compile-time error")
wrong = OUT / "wrong.gsx"
wrong.write_text("struct User { id: i64 }\nfn key(user: User) -> i64 { return user.id; }\nfn Inherited() from (onChange: fn(i64)) { return <button onClick={() => onChange(1)}>Go</button>; }\nfn UserRow<onChange: fn(bool)>(user: User) { return <li><Inherited /></li>; }\nfn App() { signal users = [User { id: 1 }]; signal total = 0; fn select(value: bool) { total = 1; } return <For each={users} keyed={key}>{user => <UserRow user={user} onChange={select} />}</For>; }\n")
wrong_result = subprocess.run([str(ROOT / "scripts/gsxc"), str(wrong), "--namespace", "keyed_context_wrong", "--out", str(OUT / "wrong")], cwd=ROOT, env=env, text=True, capture_output=True)
assert wrong_result.returncode != 0 and "context callback signature" in wrong_result.stderr.lower(), wrong_result.stderr
print("PASS keyed callback context signature mismatch remains a compile-time error")
print("PASS keyed inherited callback context, row authority, reorder retention, and retired-event rejection")
