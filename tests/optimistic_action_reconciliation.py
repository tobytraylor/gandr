#!/usr/bin/env python3
"""B014 optimistic action/prefix reconciliation: native owner + generated Wasm."""
from pathlib import Path
import json, os, shutil, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/dec23-release/B014"
GEN = OUT / "generated"
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "examples/actions/Optimistic.gsx"
SERVER = ROOT / "examples/actions/OptimisticServer.gsx"
FUNCTIONS = ROOT / "examples/actions/OptimisticFunctions.gsx"
BACKEND = ROOT / "examples/actions/OptimisticBackend.goose"
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}

subprocess.run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--root", "App", "--actions",
    "--functions", str(FUNCTIONS), "--server-functions", str(SERVER), "--support", str(BACKEND),
    "--namespace", "optimistic_action_model", "--out", str(GEN)], cwd=ROOT, env=env, check=True)
manifest = json.loads((GEN / "manifest.json").read_text())
shutil.copy2(GEN / "manifest.json", OUT / "manifest.json")
fields = {f["name"]: f["field"] for f in manifest["fields"]}
field_ids = {f["name"]: f["id"] for f in manifest["fields"]}
action = manifest["actions"][0]
edit_event = next(e["id"] for e in manifest["events"] if any(i.get("field") == fields["draft"] for i in e.get("instructions", [])))
events = {"edit": edit_event, "submit": action["event"]}
assert {"draft", "proposal", "confirmed", "attempted"}.issubset(fields)

fixture = GEN / "native-conformance.goose"
fixture.write_text(f'''import std;
import os;
import optimistic_action_model;
import optimistic_action_model_owner;
import optimistic_action_model_support;
import optimistic_action_model_tasks;
import async_tasks from "{ROOT / 'packages/runtime/tasks'}";
namespace model=optimistic_action_model; namespace owner=optimistic_action_model_owner; namespace backend=optimistic_action_model_support; namespace q=async_tasks;
fn take_start(m:owner::Owner&)->q::Work {{ let work,ok=owner::take_work(m); assert(ok); assert(work.kind==q::START); return work; }}
fn drain(m:owner::Owner&) {{ loop {{ let work,ok=owner::take_work(m); if !ok {{ break; }} assert(work.kind!=q::START); }} }}
fn main() {{
    var m=owner::begin(); assert(m.published.{fields['draft']}==1 && m.published.{fields['confirmed']}==0 && backend::saved==0 && backend::calls==0);
    var image:model::State[1]=[m.published]; let argv=args(); if argv.len>1 {{ assert(write_file(argv[1],image.to_bytes())); }}
    var html:u8[>..]=[]; model::html(html,m.published); assert(write_file("{OUT / 'initial.html'}",html));
    assert(owner::stage(m,{events['submit']})!=0); owner::flush(m); assert(m.published.{fields['proposal']}==1 && m.published.{fields['attempted']}!=0);
    assert(owner::stage(m,{events['edit']})!=0); owner::flush(m); assert(m.published.{fields['draft']}==2);
    let held=to_bytes([m]); assert(owner::stage(m,{events['submit']})==0); assert(to_bytes([m])==held);
    let first=take_start(m); assert(first.request.key==1); let old=first.ticket; let failed=owner::complete(m,old,503,""); assert(failed); owner::flush(m); drain(m);
    assert(m.published.{fields['draft']}==2 && m.published.{fields['confirmed']}==0 && m.published.{fields['attempted']}!=0 && backend::saved==0 && backend::calls==0);
    assert(owner::stage(m,{events['submit']})!=0); owner::flush(m); let before=take_start(m); assert(before.request.key==2);
    assert(owner::stage(m,{events['edit']})!=0);
    assert(!owner::complete(m,old,200,"999"));
    assert(owner::complete(m,before.ticket,200,"2")); var wire:u8[>..]=[]; assert(optimistic_action_model_tasks::encode_result(wire,m.jobs[{action['target']}].program,{action['function']})); assert(write_file("{OUT / 'rpc-success.txt'}",wire)); owner::flush(m);
    assert(m.published.{fields['draft']}==3 && m.published.{fields['confirmed']}==20 && m.published.{fields['proposal']}==2 && backend::saved==20 && backend::calls==1); drain(m);
    assert(owner::stage(m,{events['submit']})!=0); owner::flush(m);
    let late=take_start(m); owner::dispose(m); assert(!owner::complete(m,late.ticket,200,"999"));
    print("PASS native optimistic prefix, failed retry, stale token and disposal");
}}
''')
native = OUT / "native-conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, env=env, check=True)
initial = OUT / "initial.bin"
run = subprocess.run([str(native), str(initial)], cwd=ROOT, env=env, capture_output=True, text=True, check=True)
(OUT / "native-output.log").write_text(run.stdout + run.stderr)
assert "PASS native optimistic" in run.stdout

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(GEN / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
(OUT / "manifest-proof.json").write_text(json.dumps({"fields": field_ids, "events": events, "action": action}, indent=2) + "\n")
subprocess.run(["node", str(ROOT / "tests/optimistic_action_reconciliation.mjs")], cwd=ROOT, env={**env, "GANDR_OPTIMISTIC_OUT": str(OUT), "GANDR_OPTIMISTIC_FIELDS": json.dumps(field_ids), "GANDR_OPTIMISTIC_EVENTS": json.dumps(events)}, check=True)

print("PASS B014 native/Wasm action reconciliation")
