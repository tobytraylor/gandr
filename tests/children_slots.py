#!/usr/bin/env python3
"""Focused required-slot contract: real native/Wasm execution and diagnostics."""
from pathlib import Path
import subprocess,json
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/children-slots';OUT.mkdir(exist_ok=True)
TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64';checks=[]
def run(cmd,**kwargs):return subprocess.run([str(x) for x in cmd],cwd=ROOT,check=True,**kwargs)
def compile_source(source,name,options=()):
 out=OUT/name;run([ROOT/'scripts/gsxc',source,'--namespace',name,'--out',out,*options]);return out
def conformance(out,source):
 file=out/'conformance.goose';file.write_text(source.replace('__TASKS__',str(ROOT/'packages/runtime/tasks')))
 run([ROOT/'scripts/goose','build','--debug','-o',out/'conformance',file])
 result=subprocess.check_output([str(out/'conformance')],cwd=ROOT);(out/'native-output.txt').write_bytes(result)
 run([TOOL/'bin/goosew',file,'--stdlib',TOOL/'stdlib-web','-O2','--wasm-max-pages','1024','-o',out/'conformance.wasm'])
 run(['node','tests/children_slots.mjs',out/'conformance.wasm',out/'native-output.txt']);checks.append(out.name+' native/Wasm execution')
base=compile_source(ROOT/'examples/reactivity/Children.gsx','slot_model')
conformance(base,'''import std;
import slot_model;
namespace model=slot_model;
fn main(){var s=model::initial();assert(s.v0==0&&s.v1==10);model::apply(s,1);model::apply(s,0);assert(s.v0==1&&s.v1==11);model::apply(s,0);assert(s.v0==2&&s.v1==11);print("PASS forwarded/nested siblings preserve live parent reads and retained child state");}
''')
shadow=OUT/'lexical.gsx';shadow.write_text('''fn Add<onAdd: fn(i64)>() {return <button onClick={() => onAdd(2)}>Add</button>;}
fn Frame(children:Children) {signal count=100; fn add(step:i64){count+=step;} return <section><p>{count}</p>{children}</section>;}
fn App(){signal count=0;fn add(step:i64){count+=step;}return <Frame><Add onAdd={add}/><button onClick={() => count++}>Increment</button><p>{count}</p></Frame>;}
''')
lexical=compile_source(shadow,'lexical_model');conformance(lexical,'''import std;
import lexical_model;
fn main(){var s=lexical_model::initial();assert(s.v0==0&&s.v1==100);lexical_model::apply(s,0);assert(s.v0==2&&s.v1==100);lexical_model::apply(s,1);assert(s.v0==3&&s.v1==100);print("PASS slots use caller signal/handler bindings through a shadowing receiver");}
''')
support=OUT/'capabilities.goose';support.write_text((ROOT/'examples/async/signal-capabilities.goose').read_text().replace('namespace async_signal_model_support;','namespace children_support;',1))
async_out=compile_source(ROOT/'examples/async/Children.gsx','children_async_model',['--async-view','--functions','examples/async/Parallel.gsx','--support',support,'--support-namespace','children_support'])
conformance(async_out,'''import std;
import children_async_model;
import children_async_model_owner;
import async_tasks from "__TASKS__";
import async_tasks.component_scopes;
namespace model=children_async_model;namespace owner=children_async_model_owner;namespace q=async_tasks;namespace life=component_scopes;
fn gather(m:owner::Owner&,work:q::Work[>..]&){work.clear();loop{let w,ok=owner::take_work(m);if !ok{break;}if w.kind==q::START{work.push(w);}}}
fn answer(m:owner::Owner&,work:q::Work[>..]&){for w in work{var bytes:u8[>..]=[];format(bytes,w.request.key);assert(owner::complete(m,w.ticket,200,bytes));}}
fn main(){
 var m=owner::begin();var work:q::Work[>..]=[];gather(m,work);assert(work.len==6);
 assert(m.children.nodes[1].parent==0&&m.children.nodes[2].parent==1&&m.children.nodes[3].parent==2&&m.children.nodes[4].parent==2&&m.children.nodes[5].parent==0);
 answer(m,work);assert(m.has_view&&model::valid(m.published)&&m.published.v2==14&&m.published.v4==14&&m.published.v6==14);
 print("PASS all eligible async siblings dispatch before completion through forwarding slots");
 owner::stage(m,0);owner::flush(m);gather(m,work);assert(work.len==2);let stale=work[0];
 owner::stage(m,1);owner::flush(m);gather(m,work);assert(work.len==2);answer(m,work);assert(m.published.v1==1&&m.published.v3==2&&m.published.v4==18);
 print("PASS wrapped siblings retain independent owned async publication");
 assert(owner::dispose_child(m,owner::child(m,1)));assert(!life::live(m.children,3)&&!life::live(m.children,4)&&life::live(m.children,5));
 assert(!owner::complete(m,stale.ticket,200,"999"));assert(owner::stage(m,0)==0&&owner::stage(m,1)==0);
 owner::stage(m,2);owner::flush(m);gather(m,work);assert(work.len==2);answer(m,work);assert(m.published.v5==2&&m.published.v6==18);
 owner::dispose(m);print("PASS retiring a receiving wrapper cancels descendants and stale events while an outside sibling stays usable");
}
''')
for out in [base,async_out]:assert json.loads((out/'manifest.json').read_text())['childrenSlots']==1
checks.append('matched Children metadata on synchronous and async profiles')
frame='fn Frame(children:Children){return <section>__BODY__</section>;}\n'
cases=[
 ('missing','fn Frame(children:Children){return <p>{children}</p>;} fn App(){return <Frame/>;}','requires nested Children'),
 ('undeclared','fn Frame(){return <p/>;}fn App(){return <Frame><p/></Frame>;}','requires a Children parameter'),
 ('dropped',frame.replace('__BODY__','nothing')+'fn App(){return <Frame><p/></Frame>;}','must be placed exactly once'),
 ('duplicate',frame.replace('__BODY__','{children}{children}')+'fn App(){return <Frame><p/></Frame>;}','may be placed only once'),
 ('named-missing','fn Panel(heading:Children,children:Children){return <>{heading}{children}</>;}fn App(){return <Panel><p/></Panel>;}','Children content or a markup-valued Children prop'),
 ('named-duplicate','fn Panel(heading:Children,children:Children){return <>{heading}{heading}{children}</>;}fn App(){return <Panel heading={<h1/>}><p/></Panel>;}','may be placed only once'),
 ('nonempty-default','fn Panel(heading:Children=<h1>bad</h1>){return <>{heading}</>;}fn App(){return <Panel/>;}','Children defaults must be an empty fragment'),
 ('scalar','fn Frame(children:Children){signal invalid=children;return <p>{children}</p>;} fn App(){return <Frame><p/></Frame>;}','may only be placed'),
 ('attribute',frame.replace('__BODY__','{children}')+'fn App(){return <Frame children={0}><p/></Frame>;}','Children props require GSX markup values')]
for name,source,message in cases:
 path=OUT/(name+'.gsx');path.write_text(source);p=subprocess.run([str(ROOT/'scripts/gsxc'),str(path),'--out',str(OUT/('reject-'+name))],cwd=ROOT,capture_output=True,text=True)
 (OUT/(name+'.log')).write_text(p.stdout+p.stderr);assert p.returncode!=0 and message in p.stderr,(name,p.stdout,p.stderr);checks.append(name)
(OUT/'checks.json').write_text(json.dumps({'checks':checks,'fullSuiteRun':False,'benchmarksRun':False},indent=2)+'\n');print(len(checks),'children-slot checks passed')
