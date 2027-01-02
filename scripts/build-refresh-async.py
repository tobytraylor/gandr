#!/usr/bin/env python3
"""Build the canonical fire-and-forget async refresh example and parity fixtures."""
from pathlib import Path
import subprocess
import shutil
from example_profile import capture, finish, output_path, build_test_fixtures

ROOT = Path(__file__).resolve().parents[1]
before_raw, plan = capture(ROOT, "async-refresh")
OUT = output_path(ROOT, plan, "out")
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
SUPPORT_NS = plan["supportNamespace"]

CONFORMANCE = r'''import std;
import os;
import refresh_model;
import refresh_model_owner;
import async_tasks from "__PROJECT_ROOT__/packages/runtime/tasks";
namespace model=refresh_model; namespace owner=refresh_model_owner; namespace q=async_tasks;
fn gather(m:owner::Owner&,out:q::Work[>..]&) { out.clear(); loop { let work,ok=owner::take_work(m); if !ok { break; } out.push(work); } }
fn answer(m:owner::Owner&,w:q::Work,status:i32=200) { var b:u8[>..]=[]; format(b,w.request.key); assert(owner::complete(m,w.ticket,status,b)); }
fn answer_all(m:owner::Owner&,w:q::Work[>..]&) { for x in w { if x.kind==q::START { answer(m,x); } } }
fn ready() -> owner::Owner { var m=owner::begin(); var w:q::Work[>..]=[]; owner::stage(m,0); gather(m,w); assert(w.len==3); answer_all(m,w); assert(m.has_view && m.published.v0==3 && m.published.v1==7 && m.published.v2==9); return m; }
fn main() {
    var m=ready(); var invalid=ready(); owner::stage(invalid,2); assert(!owner::refresh(invalid,99)); assert(invalid.writes.mask!=0 && invalid.published.v0==3); print("PASS invalid refresh target is rejected before flushing queued input"); print("PASS initial async refresh page becomes coherent"); let argv=args(); if argv.len>1 { var image:model::State[1]=[m.published]; assert(write_file(argv[1],to_bytes(image))); }
    assert(owner::refresh(m,2)); var w:q::Work[>..]=[]; gather(m,w); var starts=0; for x in w { if x.kind==q::START { starts++; } } assert(starts==1); answer_all(m,w); assert(m.published.v2==9); print("PASS same-input zero-argument refresh retries without changing the view");
    var independent=ready(); gather(independent,w);
    assert(owner::refresh(independent,2)); gather(independent,w);
    assert(w.len==1 && w[0].kind==q::START && w[0].request.key==9); let defaults=w[0];
    owner::stage(independent,2); owner::flush(independent); gather(independent,w);
    assert(w.len==2); for x in w { assert(x.kind==q::START && x.request.key!=9); }
    let obsolete=w[0];
    owner::stage(independent,2); owner::flush(independent); gather(independent,w);
    var cancelled=0; var restarted=0;
    for x in w {
        if x.kind==q::CANCEL_SCOPE { assert(x.ticket.owner==obsolete.ticket.owner); cancelled++; }
        if x.kind==q::START { assert(x.request.key==5 || x.request.key==6); restarted++; }
    }
    assert(cancelled==1 && restarted==2 && !owner::complete(independent,obsolete.ticket,200,"999"));
    answer_all(independent,w);
    assert(independent.published.v0==3 && independent.published.v1==7 && independent.published.v2==9);
    assert(owner::complete(independent,defaults.ticket,200,"12"));
    assert(independent.status==q::SUCCEEDED && independent.published.v0==5 && independent.published.v1==11 && independent.published.v2==12);
    print("PASS successive edits restart only the dependent request and publish with the original independent refresh");
    var staged=ready(); assert(owner::refresh(staged,1)); gather(staged,w); var old=q::Work{}; for x in w { if x.kind==q::START { old=x; } } owner::stage(staged,0); assert(owner::complete(staged,old.ticket,200,"7")); assert(staged.writes.refresh_mask!=0 && staged.published.v1==7); owner::flush(staged); gather(staged,w); var retry_starts=0; for x in w { if x.kind==q::START { retry_starts++; } } assert(retry_starts>=1); answer_all(staged,w); assert(staged.published.v1==7); print("PASS queued refresh survives completion before the microtask flush");
    owner::stage(m,2); assert(owner::refresh(m,1)); gather(m,w); var starts=0; for x in w { if x.kind==q::START { starts++; } } assert(starts==2); answer_all(m,w); assert(m.published.v0==4 && m.published.v1==9 && m.published.v2==9); print("PASS refresh honors a newer queued source and leaves unrelated ready data unchanged");
    owner::stage(m,2); owner::flush(m); gather(m,w); var starts=0; for x in w { if x.kind==q::START { starts++; } } assert(starts==2); let prior=m.published; var failed=false; for x in w { if x.kind==q::START && !failed { assert(owner::complete(m,x.ticket,500,"")); failed=true; } } assert(m.status==q::FAILED && m.published.v0==prior.v0 && m.published.v1==prior.v1 && m.published.v2==prior.v2); print("PASS failed refresh retains the prior coherent whole-page view");
    assert(owner::refresh(m,1)); gather(m,w); answer_all(m,w); assert(m.status==q::SUCCEEDED && m.published.v0==5 && m.published.v1==11); print("PASS same-input refresh retries a failed target");
    owner::stage(m,2); owner::flush(m); gather(m,w); let stale=w[0]; assert(owner::refresh(m,1)); gather(m,w); assert(!owner::complete(m,stale.ticket,200,"999")); answer_all(m,w); print("PASS stale refresh completion is rejected after supersession");
    owner::stage(m,2); owner::flush(m); gather(m,w); let late=w[0]; owner::dispose(m); assert(!owner::complete(m,late.ticket,200,"999")); print("PASS disposed owner rejects late refresh completion");
}
'''

DEPENDENT_CONFORMANCE = r'''import std;
import refresh_dependent_model;
import refresh_dependent_model_owner;
import async_tasks from "__PROJECT_ROOT__/packages/runtime/tasks";
namespace model=refresh_dependent_model; namespace owner=refresh_dependent_model_owner; namespace q=async_tasks;
fn gather(m:owner::Owner&,out:q::Work[>..]&) { out.clear(); loop { let work,ok=owner::take_work(m); if !ok { break; } out.push(work); } }
fn answer(m:owner::Owner&,w:q::Work,status:i32=200) { var b:u8[>..]=[]; format(b,w.request.key); assert(owner::complete(m,w.ticket,status,b)); }
fn answer_all(m:owner::Owner&,w:q::Work[>..]&) { for x in w { if x.kind==q::START { answer(m,x); } } }
fn main() {
    var m=owner::begin(); var w:q::Work[>..]=[]; owner::stage(m,0); gather(m,w); answer_all(m,w); gather(m,w); answer_all(m,w); assert(m.has_view && m.published.v1==7 && m.published.v2==15 && m.published.v3==9);
    assert(owner::refresh(m,1)); gather(m,w); answer_all(m,w); gather(m,w); assert(w.len>=2); let stale=w[1]; assert(stale.kind==q::START);
    assert(owner::refresh(m,1)); gather(m,w); var starts=0; var cancelled=false; for x in w { if x.kind==q::START { starts++; } if x.kind==q::CANCEL_SCOPE { cancelled=true; } } assert(starts==2 && cancelled); for x in w { if x.kind==q::START { answer(m,x); } } assert(!owner::complete(m,stale.ticket,200,"999")); gather(m,w); answer_all(m,w); assert(m.published.v1==7 && m.published.v2==15 && m.published.v3==9);
    print("PASS refresh cancels transitive dependent work before restarting it");
}
'''

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    support = OUT / (SUPPORT_NS + ".goose")
    support.write_text((ROOT / plan["capabilityTemplate"]).read_text().replace("namespace async_signal_model_support;", "namespace " + SUPPORT_NS + ";", 1))
    subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / plan["entry"]), "--async-view", "--functions", str(ROOT / plan["functions"]), "--support", str(support), "--support-namespace", SUPPORT_NS, "--namespace", plan["namespace"], "--out", str(OUT)], cwd=ROOT, check=True)
    if build_test_fixtures():
        (OUT / "conformance.goose").write_text(CONFORMANCE.replace("__PROJECT_ROOT__", ROOT.as_posix()))
        subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "conformance"), str(OUT / "conformance.goose")], cwd=OUT, check=True)
    for source, target, pages in [("conformance.goose", "conformance.wasm", "1024"), ("client.goose", "client.wasm", "256")]:
        if source == "conformance.goose" and not build_test_fixtures():
            continue
        subprocess.run([str(TOOL / "bin/goosew"), str(OUT / source), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", pages, "-o", str(OUT / target)], cwd=ROOT, check=True)
    public = ROOT / "build/public"; public.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(OUT / "client.wasm", output_path(ROOT, plan, "publicWasm"))
    # Reuse the authored native HTTP adapter while giving this generated
    # example its own Goose namespaces and route. This is specialization, not
    # a second server implementation.
    adapter = (ROOT / plan["serverTemplate"]).read_text()
    adapter = adapter.replace("async_signal_server", "refresh_async_server", 1)
    adapter = adapter.replace("async_signal_model", plan["namespace"])
    adapter = adapter.replace("/async-signals", "/refresh-async")
    adapter = adapter.replace("Compiled async signals", "Async refresh and retry")
    adapter = adapter.replace("build/public/async-signals.wasm", "build/public/refresh-async.wasm")
    adapter = adapter.replace("/examples/refresh-async", "/examples/async-refresh")
    (OUT / "refresh_async_server.goose").write_text(adapter)
    if not build_test_fixtures():
        finish(ROOT, "async-refresh", before_raw, plan)
        return
    image=OUT / "state.bin"
    output=subprocess.check_output([str(OUT / "conformance"), str(image)], cwd=OUT, text=True)
    (OUT / "native-output.txt").write_text(output)
    dependent=ROOT / "build/refresh_async_dependent"; dependent.mkdir(parents=True, exist_ok=True)
    dependent_support = dependent / (SUPPORT_NS + ".goose")
    dependent_support.write_text((ROOT / "examples/async/signal-capabilities.goose").read_text().replace("namespace async_signal_model_support;", "namespace " + SUPPORT_NS + ";", 1))
    subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/async/RefreshDependent.gsx"), "--async-view", "--functions", str(ROOT / "examples/async/RefreshFunctions.gsx"), "--support", str(dependent_support), "--support-namespace", SUPPORT_NS, "--namespace", "refresh_dependent_model", "--out", str(dependent)], cwd=ROOT, check=True)
    (dependent / "conformance.goose").write_text(DEPENDENT_CONFORMANCE.replace("__PROJECT_ROOT__", ROOT.as_posix()))
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(dependent / "conformance"), str(dependent / "conformance.goose")], cwd=dependent, check=True)
    for source, target in [("conformance.goose", "conformance.wasm")]:
        subprocess.run([str(TOOL / "bin/goosew"), str(dependent / source), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "1024", "-o", str(dependent / target)], cwd=ROOT, check=True)
    dependent_output=subprocess.check_output([str(dependent / "conformance")], cwd=dependent, text=True)
    (dependent / "native-output.txt").write_text(dependent_output)
    finish(ROOT, "async-refresh", before_raw, plan)
    print("refresh async native/Wasm build checks passed")

if __name__ == "__main__": main()
