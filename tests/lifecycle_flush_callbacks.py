#!/usr/bin/env python3
"""Focused B002 lifecycle callback native/O2-Wasm proof."""
from pathlib import Path
import hashlib, json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_LIFECYCLE_OUT", ROOT / "build/lifecycle-flush-callbacks"))
SOURCE = ROOT / "examples/async/LifecycleFlushCallbacks.gsx"
FUNCTIONS = ROOT / "examples/async/CallbackFlushViewFunctions.gsx"
SUPPORT = ROOT / "examples/async/signal-capabilities.goose"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
GSXC = Path(os.environ.get("GANDR_GSXC", ROOT / "scripts/gsxc"))
ENV = {**os.environ, "GANDR_PROJECT_ROOT": str(ROOT), "GANDR_REPO_ROOT": str(ROOT)}
GEN = OUT / "generated"

def tree(root):
    return {str(p.relative_to(root)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in sorted(root.rglob("*")) if p.is_file()}

OUT.mkdir(parents=True, exist_ok=True)
subprocess.run([str(GSXC), str(SOURCE), "--root", "App", "--async-view",
    "--functions", str(FUNCTIONS), "--support", str(SUPPORT), "--support-namespace", "async_signal_model_support", "--namespace", "lifecycle_flush_model",
    "--out", str(GEN)], cwd=ROOT, env=ENV, check=True)
manifest = json.loads((GEN / "manifest.json").read_text())
fields = {f["name"]: int(str(f["field"]).removeprefix("v")) for f in manifest["fields"]}
assert {"input", "value", "local", "order", "settled", "seen", "setup"}.issubset(fields)
event = next(e["id"] for e in manifest["events"] if any("register_lifecycle" in i.get("code", "") for i in e.get("instructions", [])))
local_text = next(b["id"] for b in manifest.get("bindings", []) if b.get("code") == f"s.v{fields['local']}")
plan = {"fields": fields, "event": event, "localText": local_text, "profile": manifest.get("profile"), "manifest": tree(GEN)}
(OUT / "plan.json").write_text(json.dumps(plan, indent=2) + "\n")

# Negative is a direct gsxc invocation against the already-prepared compiler;
# the positive launcher output is never rebuilt or overwritten.
bad = OUT / "flush-in-onsettled.gsx"
bad.write_text(SOURCE.read_text().replace("onSettled() { settled += 1; seen = settled; }",
    "onSettled() { settled += 1; flush(); seen = settled; }"))
before = tree(GEN)
rejection_compiler = GSXC if os.environ.get("GANDR_GSXC") else ROOT / "build/gsxc"
rejected = subprocess.run([str(rejection_compiler), str(bad), "--root", "App", "--async-view",
    "--functions", str(FUNCTIONS), "--support", str(SUPPORT), "--support-namespace", "async_signal_model_support", "--namespace", "lifecycle_flush_model",
    "--out", str(GEN), "--diagnostics", "json"], cwd=ROOT, env=ENV, capture_output=True, text=True)
if rejected.returncode == 0:
    raise AssertionError("flush inside onSettled was admitted")
diagnostic = json.loads(rejected.stdout)
assert "flush" in diagnostic["message"] and diagnostic["location"]["file"] == str(bad)
assert tree(GEN) == before

fixture = GEN / "native-conformance.goose"
fixture.write_text(f'''import std;
import os;
import lifecycle_flush_model;
import lifecycle_flush_model_owner;
import async_tasks from "{ROOT / 'packages/runtime/tasks'}";
namespace model=lifecycle_flush_model; namespace owner=lifecycle_flush_model_owner; namespace q=async_tasks;
fn take_start(m:owner::Owner&)->q::Work {{ let work,ok=owner::take_work(m); assert(ok && work.kind==q::START); return work; }}
fn drain(m:owner::Owner&) {{ loop {{ let work,ok=owner::take_work(m); if !ok {{ break; }} assert(work.kind!=q::START); }} }}
fn main() {{
    var m=owner::begin(); let initial=take_start(m); assert(owner::complete(m,initial.ticket,200,"1")); owner::flush(m); drain(m);
    var image:model::State[1]=[m.published]; let argv=args(); if argv.len>1 {{ assert(write_file(argv[1],image.to_bytes())); }} var html:u8[>..]=[]; model::html(html,m.published); assert(write_file("{OUT / 'initial.html'}",html));
    let idle=owner::drain_lifecycle(m) {{ ignored => 0 }}; assert(m.published.v{fields['setup']}==0 && idle == 0);
    assert(owner::activate_lifecycle(m)); let setup_dirty=owner::drain_lifecycle(m) {{ ignored => 0 }}; assert(setup_dirty!=0 && m.published.v{fields['setup']}==1);
    assert(owner::stage(m,{event})!=0); owner::flush(m); let pending=take_start(m); let held=m.published; assert(held.v{fields['input']}==1 && held.v{fields['value']}==1 && held.v{fields['local']}==0 && held.v{fields['order']}==0 && held.v{fields['settled']}==0);
    let inline=owner::drain_lifecycle(m) {{ ignored => 0 }}; assert(inline!=0 && m.published.v{fields['local']}==2 && m.published.v{fields['order']}==12 && m.published.v{fields['settled']}==0);
    assert(owner::complete(m,pending.ticket,200,"2")); owner::flush(m); let settled=owner::drain_lifecycle(m) {{ ignored => 0 }}; assert(settled!=0 && m.published.v{fields['value']}==2 && m.published.v{fields['settled']}==1 && m.published.v{fields['seen']}==0);
    owner::dispose(m); let disposed=owner::drain_lifecycle(m) {{ ignored => 0 }}; assert(disposed == 0); print("PASS lifecycle callbacks native trace");
}}
''')
native = OUT / "native-conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, env=ENV, check=True)
initial = OUT / "initial.bin"
run = subprocess.run([str(native), str(initial)], cwd=ROOT, env=ENV, capture_output=True, text=True, check=True)
(OUT / "native-output.log").write_text(run.stdout + run.stderr)
assert "PASS lifecycle callbacks" in run.stdout
subprocess.run([str(TOOL / "bin/goosew"), str(GEN / "client.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=ENV, check=True)
subprocess.run(["node", str(ROOT / "tests/lifecycle_flush_callbacks.mjs")], cwd=ROOT, env={**ENV, "GANDR_LIFECYCLE_OUT": str(OUT)}, check=True)
print("PASS lifecycle callbacks native/O2 Wasm proof")
