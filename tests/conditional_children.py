#!/usr/bin/env python3
"""Real-source native/Wasm/ASan cases for bounded conditional components."""
from pathlib import Path
from importlib.util import spec_from_file_location,module_from_spec
import os,subprocess,sys,shutil
ROOT=Path(__file__).resolve().parents[1]
spec=spec_from_file_location('builder',ROOT/'scripts/build-conditional-children.py');builder=module_from_spec(spec);spec.loader.exec_module(builder);OUT=builder.OUT
CONFORMANCE=r'''import std;
import os;
import conditional_model;
import conditional_model_owner;
import async_tasks from "__TASKS__";
namespace model=conditional_model;namespace owner=conditional_model_owner;namespace q=async_tasks;
fn gather(m:owner::Owner&,work:q::Work[>..]&) { work.clear();loop { let w,ok=owner::take_work(m);if !ok {break;} if w.kind==q::START {work.push(w);} } }
fn answer(m:owner::Owner&,w:q::Work,status:i32=200) {var body:u8[>..]=[];format(body,w.request.key);assert(owner::complete(m,w.ticket,status,body));}
fn all(m:owner::Owner&,work:q::Work[>..]&) {for w in work {answer(m,w);}}
fn ready() -> owner::Owner {
    var m=owner::begin();var work:q::Work[>..]=[];gather(m,work);assert(work.len==2);all(m,work);
    assert(m.has_view && m.status==q::SUCCEEDED && model::valid(m.published));
    assert(m.published.branches==0 && m.published.enabled==51 && m.published.v0==0 && m.published.v3==0 && m.published.v5==94);
    owner::published(m);return m;
}
fn main() {
    var m=ready();var work:q::Work[>..]=[];
    let argv=args();if argv.len>1 {let image:model::State[1]=[m.published];assert(write_file(argv[1],to_bytes(image)));}
    print("PASS initial false branch starts no child requests and yields a valid completed image");
    let sibling=owner::child(m,2);assert(owner::child(m,1).slot<0);
    owner::stage(m,2);owner::flush(m);gather(m,work);assert(work.len==2);assert(m.current.branches==1 && m.published.branches==0);
    let first=owner::child(m,1);assert(first.generation==2);answer(m,work[0]);assert(m.published.branches==0);answer(m,work[1]);
    assert(m.published.branches==1 && m.published.v0==1 && m.published.v3==14 && m.published.branch_generation[0]==2 && model::valid(m.published));
    if argv.len>2 { let image:model::State[1]=[m.published];assert(write_file(argv[2],to_bytes(image))); }
    print("PASS mount dispatches immediately but publishes the branch only with ready coherent data");
    var html:u8[>..]=[];model::html(html,m.published);assert(find(html,"gs-branch:0:start")>=0 && find(html,"data-gs-component-generation=\"2\"")>=0);
    var restored=owner::restore(m.published);gather(restored,work);assert(work.len==0 && owner::child(restored,1).generation==2);owner::dispose(restored);
    print("PASS mounted SSR image restores matching child generations without refetch");
    owner::stage_scoped(m,0,first);owner::flush(m);gather(m,work);assert(work.len==2);all(m,work);assert(m.published.v2==1 && m.published.v3==18);
    owner::stage(m,0);owner::flush(m);gather(m,work);let late=work[0];owner::stage(m,3);owner::flush(m);gather(m,work);assert(work.len==0);
    assert(m.published.branches==0 && m.published.v0==0 && m.published.v2==0 && m.published.v3==0 && model::valid(m.published));
    assert(owner::stage_scoped(m,0,first)==0 && !owner::complete(m,late.ticket,200,"999"));assert(owner::child(m,2).generation==sibling.generation);
    print("PASS hiding cancels pending work, clears owned state and rejects stale handles without retiring the sibling");
    owner::stage(m,2);owner::flush(m);gather(m,work);assert(work.len==2);all(m,work);
    assert(m.published.v2==0 && m.published.v3==14 && owner::child(m,1).generation==3 && owner::stage_scoped(m,0,first)==0);
    print("PASS remount resets local source state and rejects an old generation even at the reused slot");
    owner::stage(m,3);owner::flush(m);gather(m,work);assert(work.len==0);
    owner::stage(m,2);owner::flush(m);gather(m,work);assert(work.len==2);let obsolete=work[0];
    owner::stage(m,3);owner::flush(m);gather(m,work);assert(work.len==0 && m.published.branches==0 && !owner::complete(m,obsolete.ticket,200,"999"));
    print("PASS an explicit hide cancels a first mount before it becomes visible");
    owner::stage(m,4);owner::flush(m);gather(m,work);assert(work.len==2);all(m,work);assert(m.published.v1==4 && m.published.v5==98 && m.published.branches==0);
    print("PASS shared input changes while hidden update only the mounted sibling");
    owner::stage(m,2);owner::flush(m);gather(m,work);let pending_left0=work[0];let pending_left1=work[1];
    owner::stage(m,1);owner::flush(m);gather(m,work);assert(work.len==2);all(m,work);assert(m.published.v4==1 && m.published.branches==0);answer(m,pending_left0);answer(m,pending_left1);
    assert(m.published.branches==1 && m.published.v3==18);
    print("PASS unrelated sibling updates publish during a pending mount without consuming its state");
    owner::stage(m,4);owner::flush(m);gather(m,work);assert(work.len==4);answer(m,work[0]);answer(m,work[1]);assert(m.published.v1==4);
    answer(m,work[2]);answer(m,work[3]);assert(m.published.v1==5 && m.published.v3==22 && m.published.v5==106);
    print("PASS a shared input change holds visible child and sibling results until both are ready");
    owner::stage(m,3);owner::flush(m);gather(m,work);owner::stage(m,2);owner::flush(m);gather(m,work);assert(work.len==2);answer(m,work[0],500);assert(m.status==q::FAILED && m.published.branches==0);
    owner::stage(m,3);owner::flush(m);gather(m,work);assert(work.len==0 && m.status==q::SUCCEEDED);owner::stage(m,2);owner::flush(m);gather(m,work);assert(work.len==2);all(m,work);assert(m.published.branches==1);
    print("PASS a failed first mount can be hidden and remounted without reviving failed work");
    for i in 10 {owner::stage(m,3);owner::flush(m);gather(m,work);assert(work.len==0);owner::stage(m,2);owner::flush(m);gather(m,work);assert(work.len==2);all(m,work);assert(m.published.v2==0 && model::valid(m.published));}
    print("PASS repeated mount-unmount cycles renew generations and preserve bounded state");
    var bad=m.published;bad.enabled=0;assert(!model::valid(bad));bad=m.published;bad.branch_generation[0]=0;assert(!model::valid(bad));bad=m.published;bad.branches|=2;assert(!model::valid(bad));owner::dispose(m);
    print("PASS malformed active masks, branch bits and generation images are rejected");
}
'''
def main():
    builder.build();(OUT/'conformance.goose').write_text(CONFORMANCE.replace('__TASKS__',str(ROOT/'packages/runtime/tasks')))
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'conformance'),str(OUT/'conformance.goose')],cwd=OUT,check=True)
    native=subprocess.check_output([str(OUT/'conformance'),str(OUT/'state.bin'),str(OUT/'state-mounted.bin')],cwd=OUT,text=True);(OUT/'native-output.txt').write_text(native);print(native,end='')
    subprocess.run([str(builder.TOOL/'bin/goosew'),str(OUT/'conformance.goose'),'--stdlib',str(builder.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(OUT/'conformance.wasm')],cwd=ROOT,check=True)
    edge=ROOT/'build/conditional_children_edge';edge.mkdir(exist_ok=True)
    subprocess.run([str(ROOT/'scripts/gsxc'),'tests/fixtures/conditional_children/Edge.gsx','--async-view','--functions','examples/async/Parallel.gsx','--support',str(OUT/'capabilities.input.goose'),'--support-namespace','conditional_support','--namespace','conditional_edge','--out',str(edge)],cwd=ROOT,check=True)
    (edge/'conformance.goose').write_text((ROOT/'tests/fixtures/conditional_children/conformance.goose').read_text().replace('../../../packages/runtime/tasks',str(ROOT/'packages/runtime/tasks')))
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(edge/'conformance'),str(edge/'conformance.goose')],cwd=ROOT,check=True)
    edge_output=subprocess.check_output([str(edge/'conformance')],text=True);(edge/'native-output.txt').write_text(edge_output);print(edge_output,end='')
    subprocess.run([str(builder.TOOL/'bin/goosew'),str(edge/'conformance.goose'),'--stdlib',str(builder.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(edge/'conformance.wasm')],cwd=ROOT,check=True)
    if '--sanitize' in sys.argv:
        cc=shutil.which('gcc');assert cc;wrapper=OUT/'cc-sanitize';wrapper.write_text('#!/bin/sh\nexec '+cc+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');wrapper.chmod(0o755)
        subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(OUT/'conformance-asan'),str(OUT/'conformance.goose')],cwd=ROOT,check=True)
        result=subprocess.run([str(OUT/'conformance-asan')],env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'),capture_output=True,text=True,check=True);assert result.stdout==native and not result.stderr,result.stderr;(OUT/'sanitizer-output.txt').write_text(result.stdout)
        subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(edge/'conformance-asan'),str(edge/'conformance.goose')],cwd=ROOT,check=True)
        actual=subprocess.run([str(edge/'conformance-asan')],env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'),capture_output=True,text=True,check=True)
        assert actual.stdout==edge_output and not actual.stderr,actual.stderr;(edge/'sanitizer-output.txt').write_text(actual.stdout)
if __name__=='__main__':main()
