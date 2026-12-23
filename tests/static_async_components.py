#!/usr/bin/env python3
"""Build the canonical multi-instance async-view source and parity fixtures."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "examples/async/StaticComponents.gsx"
OUT = ROOT / "build/static_async_components"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"

CONFORMANCE = r'''import std;
import os;
import static_async_model;
import static_async_model_owner;
import async_tasks from "__TASKS_PATH__";
namespace model=static_async_model; namespace owner=static_async_model_owner; namespace q=async_tasks;
fn gather(m:owner::Owner&,out:q::Work[>..]&) { out.clear(); loop { let work,ok=owner::take_work(m); if !ok { break; } if work.kind==q::START { out.push(work); } } }
fn answer(m:owner::Owner&,work:q::Work,status:i32=200) { var bytes:u8[>..]=[]; format(bytes,work.request.key); assert(owner::complete(m,work.ticket,status,bytes)); }
fn answer_all(m:owner::Owner&,work:q::Work[>..]&) { for w in work { answer(m,w); } }
fn ready() -> owner::Owner {
    var m=owner::begin(); var work:q::Work[>..]=[]; owner::stage(m,0); gather(m,work); assert(work.len==4); answer_all(m,work);
    assert(m.has_view && m.status==q::SUCCEEDED && model::valid(m.published));
    assert(m.published.v0==3 && m.published.v1==14 && m.published.v2==17 && m.published.v3==70);
    return m;
}
fn main() {
    var m=ready(); print("PASS static child and independent sibling publish one initial page");
    let argv=args(); if argv.len>1 { var image:model::State[1]=[m.published]; assert(write_file(argv[1],to_bytes(image))); }
    var work:q::Work[>..]=[];
    owner::stage(m,0); owner::flush(m); gather(m,work); assert(work.len==2); answer_all(m,work);
    assert(m.published.v0==4 && m.published.v1==18 && m.published.v2==17 && m.published.v3==70);
    print("PASS parent prop refresh updates the child while the independent sibling remains stable");
    owner::stage(m,0); owner::flush(m); gather(m,work); assert(work.len==2); let stale=work[0];
    owner::stage(m,0); owner::flush(m); gather(m,work); assert(work.len==2); assert(!owner::complete(m,stale.ticket,200,"999")); answer_all(m,work);
    assert(m.published.v0==6 && m.published.v1==26 && m.published.v2==17 && m.published.v3==70);
    print("PASS superseded static-instance work is rejected and the latest page refresh wins");
    owner::stage(m,0); owner::flush(m); gather(m,work); assert(work.len==2); let prior=m.published; assert(owner::complete(m,work[0].ticket,500,""));
    assert(m.status==q::FAILED && m.published.v0==prior.v0 && m.published.v1==prior.v1 && m.published.v2==prior.v2 && m.published.v3==prior.v3);
    print("PASS one sibling failure retains the prior coherent whole-page view");
    owner::stage(m,0); owner::flush(m); gather(m,work); assert(work.len==2); answer_all(m,work); assert(m.status==q::SUCCEEDED);
    print("PASS a later page refresh recovers after the failed sibling");
    owner::stage(m,0); owner::flush(m); gather(m,work); let late=work[0]; owner::dispose(m); assert(!owner::complete(m,late.ticket,200,"999"));
    print("PASS disposing the page owner rejects late static-child completion");
}
'''

def build(out: Path):
    out.mkdir(parents=True, exist_ok=True)
    subprocess.run(["python3", str(ROOT / "scripts/build-static-async.py"),
                    "--out", str(out), "--target", str(out / "client.wasm")],
                   cwd=ROOT, check=True)
    (out / "conformance.goose").write_text(CONFORMANCE.replace("__TASKS_PATH__", str(ROOT / "packages/runtime/tasks")))
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(out / "conformance"), str(out / "conformance.goose")], cwd=out, check=True)
    subprocess.run([str(TOOL / "bin/goosew"), str(out / "conformance.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "-o", str(out / "conformance.wasm")], cwd=ROOT, check=True)
    subprocess.run([str(TOOL / "bin/goosew"), str(out / "client.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(out / "client.wasm")], cwd=ROOT, check=True)
    image = out / "state.bin"
    native_output = subprocess.check_output([str(out / "conformance"), str(image)], cwd=out, text=True)
    (out / "native-output.txt").write_text(native_output)
    assert image.stat().st_size > 0

def main():
    build(OUT)
    print("static async component native/Wasm build checks passed")

if __name__ == "__main__":
    main()
