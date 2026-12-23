"""Focused async-view typed callback + inline flush proof."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "async-callback-flush"
OUT.mkdir(parents=True, exist_ok=True)
source = ROOT / "examples/async/CallbackFlushView.gsx"
functions = ROOT / "examples/async/CallbackFlushViewFunctions.gsx"
support = ROOT / "examples/async/signal-capabilities.goose"
namespace = "async_callback_flush"
subprocess.run([
    str(ROOT / "scripts/gsxc"), str(source), "--async-view",
    "--functions", str(functions), "--support", str(support),
    "--support-namespace", "async_signal_model_support",
    "--namespace", namespace, "--out", str(OUT),
], cwd=ROOT, check=True)

probe = OUT / "conformance.goose"
probe.write_text(f'''import std;
import os;
import async_tasks from "../../packages/runtime/tasks";
import {namespace};
import {namespace}_owner;
namespace q=async_tasks;
fn answer(m:{namespace}_owner::Owner&, work:q::Work&) {{
    var body:u8[>..]=[]; format(body, work.request.key);
    assert({namespace}_owner::complete(m, work.ticket, 200, body));
}}
fn main() {{
    var m={namespace}_owner::begin(); var rounds:i64=0; var starts:i64=0;
    loop {{
        rounds+=1; assert(rounds<1000);
        let work,ok={namespace}_owner::take_work(m);
        if ok {{ if work.kind==q::START {{ starts+=1; answer(m,work); }}
        }} else if {namespace}_owner::has_continuations(m) {{
            assert({namespace}_owner::continue_pending(m)>0);
        }} else {{ break; }}
    }}
    assert(starts==2 && m.status==q::SUCCEEDED);
    assert(m.published.v0==1 && m.published.v1==1 && m.published.v2==0 && m.published.v3==1 && m.published.v4==0);
    var html:u8[>..]=[]; {namespace}::html(html,m.published);
    let image:{namespace}::State[1]=[m.published];
    assert(write_file("{OUT}/state.bin",to_bytes(image)));
    assert(write_file("{OUT}/initial.html",html));
    var publications:i64[2]=[0;2]; var publication_count:i64=0;
    {namespace}_owner::stage_with_publish(m,0,[],false,-1) {{ ignored =>
        assert(publication_count<2); publications[publication_count]=m.published.v2; publication_count+=1;
    }};
    assert(publication_count==2 && publications[0]==1 && publications[1]==2);
    assert(m.published.v0==1 && m.published.v1==1 && m.published.v2==2 && m.published.v3==1 && m.published.v4==0);
    {namespace}_owner::stage(m,1);
    // Changing the async input retains its prior committed source/result pair
    // while the replacement is pending.
    assert(m.published.v0==1 && m.published.v1==1 && m.current.v0==2);
    print("PASS async-view typed callback inline flush native");
}}
''')
subprocess.run([
    str(ROOT / "scripts/goose"), "build", "--debug",
    "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"),
    "-o", str(OUT / "conformance"), str(probe),
], cwd=ROOT, check=True)
subprocess.run([str(OUT / "conformance")], cwd=ROOT, check=True)

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([
    str(tool / "bin/goosew"), str(OUT / "client.goose"),
    "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256",
    "-o", str(OUT / "client.wasm"),
], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_callback_flush.mjs")], cwd=ROOT, check=True)
