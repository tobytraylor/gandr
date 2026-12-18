#!/usr/bin/env python3
"""Focused real-source native/Wasm lifecycle fixtures for B007/B004."""
from pathlib import Path
import subprocess,sys,os,shutil
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'scripts'))
from importlib.util import spec_from_file_location,module_from_spec
spec=spec_from_file_location('child_builder',ROOT/'scripts/build-independent-children.py');builder=module_from_spec(spec);spec.loader.exec_module(builder)
OUT=builder.OUT
CONFORMANCE=r'''import std;
import os;
import independent_children_model;
import independent_children_model_owner;
import async_tasks from "__TASKS__";
import async_tasks.component_scopes;
namespace model=independent_children_model; namespace owner=independent_children_model_owner; namespace q=async_tasks; namespace life=component_scopes;
fn gather(m:owner::Owner&,out:q::Work[>..]&) { out.clear(); loop { let w,ok=owner::take_work(m); if !ok { break; } if w.kind==q::START { out.push(w); } } }
fn answer(m:owner::Owner&,w:q::Work,status:i32=200) { var bytes:u8[>..]=[]; format(bytes,w.request.key); assert(owner::complete(m,w.ticket,status,bytes)); }
fn all(m:owner::Owner&,work:q::Work[>..]&) { for w in work { answer(m,w); } }
fn ready() -> owner::Owner {
    var m=owner::begin(); var work:q::Work[>..]=[]; gather(m,work); assert(work.len==4);
    assert(m.children.nodes[0].initial_complete && life::live(m.children,1) && life::live(m.children,2));
    all(m,work); assert(m.has_view && m.status==q::SUCCEEDED && model::valid(m.published));
    assert(m.published.v0==10 && m.published.v1==3 && m.published.v2==54 && m.published.v3==3 && m.published.v4==54);
    return m;
}
fn main() {
    var m=ready(); print("PASS eligible siblings start together; parent setup completion keeps children alive");
    let argv=args(); if argv.len>1 { let image:model::State[1]=[m.published]; assert(write_file(argv[1],bytes_of(image))); }
    var work:q::Work[>..]=[];
    owner::stage(m,0); owner::flush(m); gather(m,work); assert(work.len==2); let slow0=work[0]; let slow1=work[1];
    owner::stage(m,2); owner::flush(m); gather(m,work); assert(work.len==2); all(m,work);
    assert(m.status==q::PENDING && m.published.v1==3 && m.published.v2==54 && m.published.v3==4 && m.published.v4==58);
    answer(m,slow0); answer(m,slow1); assert(m.status==q::SUCCEEDED && m.published.v1==4 && m.published.v2==58);
    print("PASS disjoint child updates publish independently without cancelling pending sibling work");
    owner::stage(m,4); owner::flush(m); gather(m,work); assert(work.len==4);
    answer(m,work[0]); answer(m,work[1]); assert(m.published.v0==10 && m.published.v2==58 && m.published.v4==58);
    answer(m,work[2]); answer(m,work[3]); assert(m.published.v0==11 && m.published.v2==62 && m.published.v4==62);
    print("PASS one shared-input update publishes both children and source atomically");
    owner::stage(m,0); owner::stage(m,2); owner::flush(m); gather(m,work); assert(work.len==4);
    answer(m,work[0]); answer(m,work[1]); assert(m.published.v1==4 && m.published.v3==4);
    answer(m,work[2]); answer(m,work[3]); assert(m.published.v1==5 && m.published.v3==5);
    print("PASS disjoint writes within the same flush stay in one logical transaction");
    owner::stage(m,0); owner::flush(m); gather(m,work); assert(work.len==2); let stale0=work[0];
    owner::stage(m,0); owner::flush(m); gather(m,work); assert(work.len==2 && work[0].ticket.owner!=stale0.ticket.owner);
    assert(!owner::complete(m,stale0.ticket,200,"999")); all(m,work); assert(m.published.v1==7);
    print("PASS supersession drains cancellation before reusing program storage and rejects old tickets");
    owner::stage(m,0); owner::flush(m); gather(m,work); assert(work.len==2); let late0=work[0];let late1=work[1];
    let left=owner::child(m,1); let right=owner::child(m,2);
    assert(owner::dispose_child(m,left)); assert(!owner::dispose_child(m,left)); assert(!life::accepts(m.children,left)); assert(life::accepts(m.children,right));
    assert(!owner::complete(m,late0.ticket,200,"999") && !owner::complete(m,late1.ticket,200,"999"));
    assert(owner::stage_scoped(m,0,left)==0 && owner::stage(m,0)==0 && !owner::refresh(m,2));
    gather(m,work); assert(work.len==0);
    owner::stage(m,2); owner::flush(m); gather(m,work); assert(work.len==2); all(m,work);
    assert(m.published.v1==7 && m.published.v3==6 && model::valid(m.published));
    print("PASS retiring one child cancels its tasks and rejects its events while the sibling remains usable");
    owner::dispose(m); assert(!life::accepts(m.children,right) && m.closed); print("PASS parent disposal retires all descendant lifetimes");
    var other=ready(); assert(owner::stage_scoped(other,2,right)==0); assert(!owner::dispose_child(other,right)); owner::dispose(other);
    print("PASS handles from a prior page owner cannot operate on a new owner");
    var failed=ready(); owner::stage(failed,0); owner::flush(failed); gather(failed,work); answer(failed,work[0],500);
    assert(failed.status==q::FAILED && failed.published.v1==3);
    owner::stage(failed,2); owner::flush(failed); gather(failed,work); assert(work.len==2); all(failed,work);
    assert(failed.status==q::FAILED && failed.published.v3==4 && failed.published.v4==58 && failed.published.v2==54);
    assert(owner::refresh(failed,2)); gather(failed,work); assert(work.len==2); all(failed,work); assert(failed.status==q::SUCCEEDED && failed.published.v1==4);
    owner::dispose(failed); print("PASS a failed child retains its last view without blocking an independent sibling; refresh recovers");
    var removed_failure=ready(); owner::stage(removed_failure,4); owner::flush(removed_failure); gather(removed_failure,work); assert(work.len==4); answer(removed_failure,work[0],500);
    gather(removed_failure,work);assert(work.len==0);assert(removed_failure.status==q::FAILED);
    assert(owner::dispose_child(removed_failure,owner::child(removed_failure,1)));gather(removed_failure,work);assert(work.len==2);all(removed_failure,work);
    assert(removed_failure.status==q::SUCCEEDED && removed_failure.published.v0==11 && removed_failure.published.v4==58);owner::dispose(removed_failure);
    print("PASS retiring the failed child unblocks a shared update without retrying dead work");
    var queued=ready(); owner::stage(queued,0); owner::flush(queued); gather(queued,work); owner::stage(queued,0); all(queued,work);
    assert(queued.published.v1==3 && queued.writes.mask!=0); owner::flush(queued); gather(queued,work); all(queued,work); assert(queued.published.v1==5);
    owner::dispose(queued); print("PASS newer unflushed writes prevent an obsolete cohort publication and survive it");
    var revert=ready(); owner::stage(revert,0); owner::flush(revert); gather(revert,work);
    revert.writes.p1=3;revert.writes.mask &= ~(2 as u64);owner::flush(revert);gather(revert,work);assert(work.len==0 && revert.status==q::SUCCEEDED && revert.published.v1==3);
    owner::dispose(revert);print("PASS reverting to committed source cancels pending work without a refetch");
    for i in 12 { var repeated=ready(); owner::stage(repeated,0);owner::flush(repeated);gather(repeated,work);let late=work[0];owner::dispose(repeated);assert(!owner::complete(repeated,late.ticket,200,"999"));gather(repeated,work);assert(work.len==0); }
    print("PASS repeated create-pending-dispose lifetimes drain without accepting stale work");
}
'''
def main():
    builder.build()
    (OUT/'conformance.goose').write_text(CONFORMANCE.replace('__TASKS__',str(ROOT/'packages/runtime/tasks')))
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'conformance'),str(OUT/'conformance.goose')],cwd=OUT,check=True)
    native=subprocess.check_output([str(OUT/'conformance'),str(OUT/'state.bin')],cwd=OUT,text=True);(OUT/'native-output.txt').write_text(native);print(native,end='')
    subprocess.run([str(builder.TOOL/'bin/goosew'),str(OUT/'conformance.goose'),'--stdlib',str(builder.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(OUT/'conformance.wasm')],cwd=ROOT,check=True)
    nested=ROOT/'build/independent_children_nested';nested.mkdir(exist_ok=True)
    subprocess.run([str(ROOT/'scripts/gsxc'),'tests/fixtures/async_owners/Nested.gsx','--async-view','--functions','tests/fixtures/async_owners/Functions.gsx','--support',str(OUT/'capabilities.input.goose'),'--support-namespace','independent_children_support','--namespace','nested_owner_model','--out',str(nested)],cwd=ROOT,check=True)
    (nested/'conformance.goose').write_text((ROOT/'tests/fixtures/async_owners/conformance.goose').read_text().replace('../../../packages/runtime/tasks',str(ROOT/'packages/runtime/tasks')))
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(nested/'conformance'),str(nested/'conformance.goose')],cwd=ROOT,check=True)
    nested_output=subprocess.check_output([str(nested/'conformance')],text=True);(nested/'native-output.txt').write_text(nested_output);print(nested_output,end='')
    subprocess.run([str(builder.TOOL/'bin/goosew'),str(nested/'conformance.goose'),'--stdlib',str(builder.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(nested/'conformance.wasm')],cwd=ROOT,check=True)
    if '--sanitize' in sys.argv:
        cc=shutil.which('gcc');assert cc
        wrapper=OUT/'cc-sanitize';wrapper.write_text('#!/bin/sh\nexec '+cc+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');wrapper.chmod(0o755)
        subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(OUT/'conformance-asan'),str(OUT/'conformance.goose')],cwd=ROOT,check=True)
        actual=subprocess.run([str(OUT/'conformance-asan')],env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'),capture_output=True,text=True,check=True)
        assert actual.stdout==native and not actual.stderr,actual.stderr
        (OUT/'sanitizer-output.txt').write_text(actual.stdout)
        subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(nested/'conformance-asan'),str(nested/'conformance.goose')],cwd=ROOT,check=True)
        actual_nested=subprocess.run([str(nested/'conformance-asan')],env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'),capture_output=True,text=True,check=True)
        assert actual_nested.stdout==nested_output and not actual_nested.stderr,actual_nested.stderr
        (nested/'sanitizer-output.txt').write_text(actual_nested.stdout)
if __name__=='__main__':main()
