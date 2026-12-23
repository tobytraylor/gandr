"""Focused stale child callback proof for async-view owner retirement."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "async-callback-retire"
OUT.mkdir(parents=True, exist_ok=True)
source = ROOT / "examples/async/CallbackRetireView.gsx"
functions = ROOT / "examples/async/CallbackFlushViewFunctions.gsx"
support = ROOT / "examples/async/signal-capabilities.goose"
namespace = "async_callback_retire"
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--async-view", "--functions", str(functions), "--support", str(support), "--support-namespace", "async_signal_model_support", "--namespace", namespace, "--out", str(OUT)], cwd=ROOT, check=True)
probe = OUT / "conformance.goose"
probe.write_text(f'''import std;
import os;
import async_tasks from "../../packages/runtime/tasks";
import {namespace};
import {namespace}_owner;
namespace q=async_tasks;
fn answer(m:{namespace}_owner::Owner&, work:q::Work&) {{ var body:u8[>..]=[]; format(body,work.request.key); assert({namespace}_owner::complete(m,work.ticket,200,body)); }}
fn main() {{
    var m={namespace}_owner::begin(); var starts:i64=0; var rounds:i64=0;
    loop {{ rounds+=1; assert(rounds<1000); let work,ok={namespace}_owner::take_work(m); if ok {{ if work.kind==q::START {{ starts+=1; answer(m,work); }} }} else if {namespace}_owner::has_continuations(m) {{ assert({namespace}_owner::continue_pending(m)>0); }} else {{ break; }} }}
    assert(starts==1 && m.status==q::SUCCEEDED);
    let before={namespace}_owner::child(m,1); assert(before.generation>0);
    let image:{namespace}::State[1]=[m.published]; assert(write_file("{OUT}/state.bin",to_bytes(image)));
    var html:u8[>..]=[]; {namespace}::html(html,m.published); assert(write_file("{OUT}/initial.html",html));
    {namespace}_owner::stage(m,0);
    assert(m.published.v0==0 && m.published.v1==1 && m.current.v2==0);
    assert(!{namespace}_owner::dispose_child(m,before));
    print("PASS async-view callback retirement native");
}}
''')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(OUT / "conformance"), str(probe)], cwd=ROOT, check=True)
subprocess.run([str(OUT / "conformance")], cwd=ROOT, check=True)
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "client.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_callback_retire.mjs")], cwd=ROOT, check=True)
