"""Focused native/Wasm proof for async-dependent latest owner projection."""
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
APP = (ROOT / "examples/async_latest/Component.gsx").read_text()
MULTI_APP = APP.replace("fn App()", "fn Child()", 1) + "\nfn App(){return (<Child/>);}\n"
PROBE = r'''import std;
import async_signal_model;
import async_signal_model_owner;
import async_tasks from "../../packages/runtime/tasks";
namespace model=async_signal_model; namespace owner=async_signal_model_owner; namespace q=async_tasks;
fn gather(m:owner::Owner&,out:q::Work[>..]&) { out.clear();loop{let work,ok=owner::take_work(m);if !ok{break;}if work.kind==q::START{out.push(work);}} }
fn answer(m:owner::Owner&,work:q::Work){var bytes:u8[>..]=[];format(bytes,work.request.key);assert(owner::complete(m,work.ticket,200,bytes));}
fn answer_delta(m:owner::Owner&,work:q::Work,delta:i64){var bytes:u8[>..]=[];format(bytes,work.request.key+delta);assert(owner::complete(m,work.ticket,200,bytes));}
fn main(){
    var missing=owner::begin(); missing.writes.mask=1; missing.writes.p0=23; let queued=missing.writes; assert(owner::stage(missing,0)==0 && missing.writes.mask==queued.mask && missing.writes.p0==23);
    var m=owner::begin();var work:q::Work[>..]=[];assert(owner::stage(m,0)==0&&m.writes.mask==0);gather(m,work);assert(work.len==4);for i in work.len{answer(m,work[i]);}assert(m.has_view&&m.published.v1==70&&m.published.v2==74);
    owner::stage(m,0);owner::flush(m);gather(m,work);assert(work.len==4);let stale=work[0].ticket;owner::stage(m,0);owner::flush(m);gather(m,work);assert(work.len==4&&!owner::complete(m,stale,200,"999"));answer_delta(m,work[0],100);answer_delta(m,work[1],100);
    assert(m.status==q::PENDING&&m.current.ready & (1 as u64)<<1 != 0&&m.current.ready & (1 as u64)<<2 == 0);
    owner::stage(m,0);assert(m.writes.mask!=0&&m.writes.p3==470&&m.writes.p4==74&&m.published.v3==0);
    answer(m,work[2]);answer(m,work[3]);assert(m.published.v3==0&&m.writes.p3==470&&m.writes.p4==74);owner::stage(m,1);assert(m.writes.p0==18&&m.writes.p3==470&&m.writes.p6==36);print("PASS async-dependent latest reads a ready fast result, retained settled sibling, source-write projection and source-only memo");
}'''

with tempfile.TemporaryDirectory(prefix="gandr-async-latest-", dir=ROOT / "build") as name:
    out = Path(name)
    functions = ROOT / "examples/async/Parallel.gsx"
    support = ROOT / "examples/async/signal-capabilities.goose"
    source = Path(name) / "App.gsx"; source.write_text(APP)
    subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--async-view", "--functions", str(functions), "--support", str(support), "--namespace", "async_signal_model", "--out", str(out)], cwd=ROOT, check=True)
    probe = out / "conformance.goose"; probe.write_text(PROBE)
    native = out / "conformance"
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(probe)], cwd=ROOT, check=True)
    run = subprocess.run([str(native)], cwd=ROOT, text=True, capture_output=True)
    assert run.returncode == 0, run.stderr + run.stdout
    assert "PASS async-dependent latest" in run.stdout
    (out / "native.txt").write_text(run.stdout)
    wasm = out / "conformance.wasm"
    subprocess.run([str(TOOL / "bin/goosew"), str(probe), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(wasm)], cwd=ROOT, check=True)
    assert wasm.read_bytes()[:4] == b"\0asm"
    subprocess.run(["node", str(ROOT / "tests/async_latest.mjs")], cwd=ROOT, env={**__import__('os').environ, "GANDR_ASYNC_LATEST_OUT": str(out)}, check=True)
    multi = Path(name) / "multi"; multi.mkdir()
    multi_source = multi / "App.gsx"; multi_source.write_text(MULTI_APP)
    subprocess.run([str(ROOT / "scripts/gsxc"), str(multi_source), "--async-view", "--functions", str(functions), "--support", str(support), "--namespace", "async_signal_model", "--out", str(multi)], cwd=ROOT, check=True)
    assert "stage_projected" in (multi / "async_signal_model_owner.goose").read_text()
    subprocess.run([str(ROOT / "scripts/goose"), "check", str(multi / "async_signal_model_owner.goose")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_latest_js.mjs")], cwd=ROOT, check=True)
print("PASS async-dependent latest native execution, Wasm build parity and multi-owner generation")
