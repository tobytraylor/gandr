"""Owner-aware event flush: native committed reads and real Wasm publication."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/async-view-flush"
OUT.mkdir(parents=True, exist_ok=True)
subprocess.run([
    str(ROOT / "scripts/gsxc"), str(ROOT / "examples/async/FlushView.gsx"),
    "--async-view", "--functions", str(ROOT / "examples/async/FlushViewFunctions.gsx"),
    "--support", str(ROOT / "examples/async/signal-capabilities.goose"),
    "--support-namespace", "async_signal_model_support",
    "--namespace", "async_flush_model", "--out", str(OUT),
], cwd=ROOT, check=True)

probe = OUT / "conformance.goose"
probe.write_text(r'''import std;
import os;
import async_flush_model;
import async_flush_model_owner;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
namespace model=async_flush_model; namespace owner=async_flush_model_owner; namespace q=async_tasks; namespace av=async_values;
fn gather(m:owner::Owner&,work:q::Work[>..]&) {
    work.clear(); loop { let item,ok=owner::take_work(m); if !ok {break;} if item.kind==q::START {work.push(item);} }
}
fn answer(m:owner::Owner&,item:q::Work) {
    var body:u8[>..]=[];format(body,item.request.key*10);assert(owner::complete(m,item.ticket,200,body));
}
fn main() {
    var m=owner::begin();var work:q::Work[>..]=[];gather(m,work);assert(work.len==1);answer(m,work[0]);
    assert(model::valid(m.published)&&m.published.v0==1&&m.published.v1==10);
    let image:model::State[1]=[m.published];assert(write_file("build/async-view-flush/state.frame",image.to_bytes()));
    var html:u8[>..]=[];model::html(html,m.published);assert(write_file("build/async-view-flush/initial.html",html));
    owner::stage(m,0);assert(m.published.v2==2&&m.published.v3==1&&m.writes.p4==2);
    owner::flush(m);assert(m.published.v4==2);
    owner::stage(m,3);assert(m.published.v2==7&&m.published.v3==5&&m.writes.p4==5);
    owner::flush(m);assert(m.published.v4==5);
    owner::stage(m,4);assert(av::view(m.published.v5)=="Bea π 🪿"&&av::view(m.writes.p6)=="Ada π 🪿");
    owner::flush(m);assert(av::view(m.published.v6)=="Ada π 🪿");
    owner::stage(m,1);gather(m,work);assert(work.len==1&&work[0].request.key==2);
    let stale=work[0].ticket;
    assert(m.published.v0==1&&m.published.v1==10&&m.writes.p0==3&&m.writes.p3==1);
    owner::flush(m);gather(m,work);assert(work.len==1&&work[0].request.key==3);
    assert(!owner::complete(m,stale,200,"999"));answer(m,work[0]);
    assert(model::valid(m.published)&&m.published.v0==3&&m.published.v1==30&&m.published.v3==1);
    print("PASS owner-aware flush preserves committed reads, replacement writes and stale rejection");
}
''')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "conformance"), str(probe)], cwd=ROOT, check=True)
subprocess.run([str(OUT / "conformance")], cwd=ROOT, check=True)
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(tool / "stdlib-web"),
                "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "client.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_view_flush.mjs")], cwd=ROOT, check=True)
