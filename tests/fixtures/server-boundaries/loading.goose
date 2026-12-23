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
fn main(){let argv=args();var m=owner::begin();var work:q::Work[>..]=[];gather(m,work);
check(work.len==4&&m.published.loading_content==0,"native capabilities or browser RPCs fan out before first readiness");if argv.len>1{save(m,argv[1]);}
answer(m,work[0]);answer(m,work[1]);check(m.published.loading_content==1&&m.published.v3==82,"one completed panel publishes without waiting for its independent sibling");
answer(m,work[2]);answer(m,work[3]);check(model::valid(m.published)&&m.published.loading_content==3&&m.published.v5==122,"both server results agree across native and browser implementations");if argv.len>2{save(m,argv[2]);}
var restored=owner::restore(m.published);var none:q::Work[>..]=[];gather(restored,none);check(none.len==0&&!restored.closed,"native completed image restores without backend or RPC work");owner::dispose(restored);
event(m,0);check(m.published.v2==1,"panel local state updates independently");event(m,1);gather(m,work);check(work.len==2&&m.published.loading_content==3&&m.published.v3==82,"same-input refresh retains the previous coherent panel");all(m,work);check(m.published.v2==1&&m.published.v3==82,"refresh preserves local state and the same value");
event(m,6);gather(m,work);let stale=work[0];event(m,6);gather(m,work);check(work.len==2&&!owner::complete(m,stale.ticket,200,"999"),"superseded backend or RPC reply cannot commit");all(m,work);check(m.published.v5==130&&m.published.v3==82,"sibling source updates preserve unrelated panel data");
event(m,1);gather(m,work);let late=work[0];owner::dispose(m);check(!owner::complete(m,late.ticket,200,"999")&&owner::stage(m,0)==0,"disposal revokes events and outstanding completions");}
