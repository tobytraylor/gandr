import std;
import os;
import __MODEL__;
import __MODEL___owner;
import async_tasks from "__TASKS__";
namespace model=__MODEL__;namespace owner=__MODEL___owner;namespace q=async_tasks;
fn check(v:bool,s:const u8[:]){assert(v);print("PASS ",s);}
fn gather(m:owner::Owner&,work:q::Work[>..]&){work.clear();loop{let w,ok=owner::take_work(m);if !ok{break;}if w.kind==q::START{work.push(w);}}}
__ANSWER__
fn all(m:owner::Owner&,work:const q::Work[:]){for w in work{answer(m,w);}}
fn event(m:owner::Owner&,id:i32){owner::stage(m,id);owner::flush(m);}
fn save(m:const owner::Owner&,path:const u8[:]){let s:model::State[1]=[m.published];assert(write_file(path,s.to_bytes()));}
// Match the browser host: one long-lived owner, with bounded transient frames.
var m=owner::empty();
fn main(){let argv=args();m=owner::begin();var work:q::Work[>..]=[];gather(m,work);
check(work.len==9,"dashboard starts nine independent backend or browser RPC calls");if argv.len>1{save(m,argv[1]);}
all(m,work);var rendered:u8[>..]=[];model::html(rendered,m.published);assert(find(rendered,"data-gs-input=\"10\" data-gs-component=\"6\" data-gs-component-generation=\"1\"")>=0);check(model::valid(m.published)&&m.published.v2==82&&m.published.v4==122&&m.published.v5==162&&m.published.v6==202,"all four panel values agree across native and browser dispatch");
event(m,4);check(m.published.v3==1,"local adjustment is owned by the revenue panel");event(m,5);gather(m,work);check(work.len==2&&m.published.loading_content==31,"same-input refresh starts only revenue work and retains all visible panels");all(m,work);check(m.published.v3==1&&m.published.v2==82,"successful refresh keeps local state");
event(m,1);gather(m,work);check(work.len==2,"failure input invalidates only revenue work");answer(m,work[0],500);check(m.published.error_visible==1&&model::valid(m.published)&&m.published.v4==122,"safe failure replaces only revenue while siblings remain valid");if argv.len>3{save(m,argv[3]);}
// Completed success/error resumption is checked through the actual client Wasm,
// separately from this lifecycle run; keep one owner in the harness.
event(m,6);gather(m,work);check(work.len==2&&m.published.error_visible==1,"reset retries the same input and retains the error output");let stale=work[0];event(m,2);gather(m,work);check(work.len==2&&!owner::complete(m,stale.ticket,200,"999"),"source repair cancels a pending retry and rejects its stale result");all(m,work);check(m.published.error_visible==0&&m.published.v3==1&&model::valid(m.published),"repair restores revenue with its owned adjustment");if argv.len>2{save(m,argv[2]);}
event(m,3);gather(m,work);check(work.len==6,"shared sibling input fans out six calls while revenue stays untouched");all(m,work);check(m.published.v2==82&&m.published.v4==126&&m.published.v5==166&&m.published.v6==206,"sibling group publishes coherent results independently of revenue");check(m.published.v8==20,"lookup starts from an owned string argument");
owner::stage(m,10,"orders",true);owner::flush(m);gather(m,work);check(work.len==1,"text input dispatches only lookup work");let stale_lookup=work[0];owner::stage(m,10,"inventory",true);owner::flush(m);gather(m,work);check(work.len==1&&!owner::complete(m,stale_lookup.ticket,200,"30"),"new text input cancels a previous lookup and rejects its stale reply");all(m,work);check(av::view(m.published.v7)=="inventory"&&m.published.v8==50,"latest lookup publishes owned text and its matching result");
event(m,11);gather(m,work);all(m,work);check(av::view(m.published.v7)==""&&m.published.v8==0,"empty string arguments remain valid and can clear the lookup");
owner::dispose(m);check(owner::stage(m,1)==0,"dashboard disposal revokes event authority");}
