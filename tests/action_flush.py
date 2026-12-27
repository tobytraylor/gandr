#!/usr/bin/env python3
"""B002 action-owner inline flush proof: native and actual O2 Wasm."""
from pathlib import Path
import hashlib, json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_ACTION_FLUSH_OUT", ROOT / "build/action-flush"))
SOURCE = ROOT / "examples/actions/ActionFlush.gsx"
FUNCTIONS = ROOT / "examples/actions/OptimisticFunctions.gsx"
SERVER = ROOT / "examples/actions/OptimisticServer.gsx"
BACKEND = ROOT / "examples/actions/OptimisticBackend.goose"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
ENV = {**os.environ, "GANDR_PROJECT_ROOT": str(ROOT), "GANDR_REPO_ROOT": str(ROOT)}
OUT.mkdir(parents=True, exist_ok=True)
GEN = OUT / "generated"

def tree(root):
    return {str(p.relative_to(root)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in sorted(root.rglob("*")) if p.is_file()}

subprocess.run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--root", "App", "--actions",
    "--functions", str(FUNCTIONS), "--server-functions", str(SERVER), "--support", str(BACKEND), "--support-namespace", "optimistic_action_model_support",
    "--namespace", "action_flush_model", "--out", str(GEN)], cwd=ROOT, env=ENV, check=True)
bad = OUT / "prefix-flush.gsx"
bad.write_text('''fn App() {
    signal draft = 1;
    signal proposal = 0;
    signal confirmed = 0;
    return <button onClick={() => { proposal = draft; flush(); confirmed = saveCount(draft); }}>Save</button>;
}
''')
before = tree(GEN)
rejected = subprocess.run([str(ROOT / "build/gsxc"), str(bad), "--root", "App", "--actions",
    "--functions", str(FUNCTIONS), "--server-functions", str(SERVER), "--support", str(BACKEND), "--support-namespace", "optimistic_action_model_support",
    "--namespace", "action_flush_model", "--out", str(GEN), "--diagnostics", "json"],
    cwd=ROOT, env=ENV, capture_output=True, text=True)
diagnostics = json.loads(rejected.stdout)
assert rejected.returncode != 0
assert diagnostics["message"] == "server-action prefixes may contain only scalar signal assignments"
assert diagnostics["location"]["file"] == str(bad)
bad_line = bad.read_text().splitlines()[4]
assert diagnostics["location"]["line"] == 5
assert diagnostics["location"]["column"] == bad_line.index("saveCount") + 1
assert tree(GEN) == before
manifest = json.loads((GEN / "manifest.json").read_text())
assert manifest["profile"] == "actions-v1"
fields = {f["name"]: int(str(f["field"]).removeprefix("v")) for f in manifest["fields"]}
text_ids = [b["id"] for b in manifest["bindings"] if b.get("kind") == "text"]
assert {"draft", "proposal", "confirmed", "local", "seen"}.issubset(fields)
events = {}
for name, field in (("save", fields["proposal"]), ("flush", fields["local"])):
    events[name] = next(e["id"] for e in manifest["events"] if any(i.get("field") == f"v{field}" for i in e.get("instructions", [])))
action = manifest["actions"][0]
(OUT / "plan.json").write_text(json.dumps({"fields": fields, "textBindings": text_ids, "events": events, "action": action}, indent=2) + "\n")

fixture = GEN / "native-conformance.goose"
fixture.write_text(f'''import std;
import os;
import action_flush_model;
import action_flush_model_tasks;
import action_flush_model_owner;
import optimistic_action_model_support;
import async_tasks from "{ROOT / 'packages/runtime/tasks'}";
namespace model=action_flush_model; namespace owner=action_flush_model_owner; namespace support=optimistic_action_model_support; namespace q=async_tasks;
var callbacks:i64=0;
fn take_start(m:owner::Owner&)->q::Work {{ let work,ok=owner::take_work(m); assert(ok && work.kind==q::START); return work; }}
fn drain(m:owner::Owner&) {{ loop {{ let work,ok=owner::take_work(m); if !ok {{ break; }} assert(work.kind!=q::START); }} }}
fn main() {{
    var m=owner::begin(); assert(m.published.v{fields['draft']}==1 && m.published.v{fields['confirmed']}==0);
    var image:model::State[1]=[m.published]; let argv=args(); if argv.len>1 {{ assert(write_file(argv[1],image.to_bytes())); }}
    var html:u8[>..]=[]; model::html(html,m.published); assert(write_file("{OUT / 'initial.html'}",html));
    assert(owner::stage_with_publish(m,{events['save']},[],false,-1) {{ ignored => assert(ignored==0); callbacks++; }} != 0); owner::flush(m); assert(m.published.v{fields['proposal']}==1 && m.published.v{fields['confirmed']}==0); let request=take_start(m); assert(request.request.key==1);
    let before_busy=to_bytes([m]);
    assert(owner::stage_with_publish(m,{events['save']},[],false,-1) {{ ignored => callbacks++; }} == 0); assert(to_bytes([m])==before_busy);
    assert(owner::stage_with_publish(m,{events['flush']},[],false,-1) {{ ignored => assert(ignored==0); callbacks++; assert(m.published.v{fields['local']}==callbacks && m.published.v{fields['seen']}==0 && m.status==q::PENDING && m.published.v{fields['confirmed']}==0); }} != 0);
    assert(m.published.v{fields['local']}==2 && m.published.v{fields['seen']}==0 && callbacks==2); let projected=model::project(m.published,m.writes); assert(projected.v{fields['seen']}==2); assert(owner::pending(m)!=0); assert(owner::complete(m,request.ticket,200,"1")); var wire:u8[>..]=[]; assert(action_flush_model_tasks::encode_result(wire,m.jobs[{action['target']}].program,{action['function']})); assert(write_file("{OUT / 'rpc-success.txt'}",wire)); owner::flush(m); drain(m); assert(m.published.v{fields['confirmed']}==10 && m.published.v{fields['local']}==2 && m.published.v{fields['seen']}==2);
    assert(owner::stage_with_publish(m,{events['save']},[],false,-1) {{ ignored => assert(ignored==0); callbacks++; }} != 0); owner::flush(m); let late=take_start(m); owner::dispose(m); assert(!owner::complete(m,late.ticket,200,"2")); assert(owner::stage_with_publish(m,{events['flush']},[],false,-1) {{ ignored => callbacks++; }} == 0);
    var d=owner::begin(); var disposal_callbacks:i64=0; let disposed_mask=owner::stage_with_publish(d,{events['flush']},[],false,-1) {{ ignored => disposal_callbacks++; owner::dispose(d); }}; assert(disposed_mask==0 && d.closed && disposal_callbacks==1 && d.published.v{fields['local']}==1 && d.writes.mask==0);
    print("PASS action pending request, inline flush callback, tail writes and disposal");
}}
''')
native = OUT / "native-conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, env=ENV, check=True)
initial = OUT / "initial.bin"
run = subprocess.run([str(native), str(initial)], cwd=ROOT, env=ENV, capture_output=True, text=True, check=True)
(OUT / "native-output.log").write_text(run.stdout + run.stderr)
assert "PASS action pending" in run.stdout
subprocess.run([str(TOOL / "bin/goosew"), str(GEN / "client.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=ENV, check=True)
subprocess.run(["node", str(ROOT / "tests/action_flush.mjs")], cwd=ROOT, env={**ENV, "GANDR_ACTION_FLUSH_OUT": str(OUT)}, check=True)
print("PASS B002 action inline flush native/O2 Wasm proof")
