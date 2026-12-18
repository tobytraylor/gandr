import std;
import __MODEL__;
import __MODEL___owner;
import async_tasks from "__TASKS__";
namespace model=__MODEL__;namespace owner=__MODEL___owner;namespace q=async_tasks;
fn check(v:bool,s:const u8[:]){assert(v);print("PASS ",s);}
fn gather(m:owner::Owner&,work:q::Work[>..]&){work.clear();loop{let w,ok=owner::take_work(m);if !ok{break;}if w.kind==q::START{work.push(w);}}}
fn answer(m:owner::Owner&,w:q::Work,status:i32=200){var body:u8[>..]=[];format(body,w.request.key);assert(owner::complete(m,w.ticket,status,body));}
fn main(){var m=owner::begin();var work:q::Work[>..]=[];gather(m,work);check(work.len==4,"edge composition starts all work eagerly");answer(m,work[0],500);
__CHECKS__
owner::dispose(m);}
