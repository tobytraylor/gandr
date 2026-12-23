import std;
import os;
import memo_selector_model_owner from "../../../build/b006-memo-selector";
import memo_selector_model_owner.memo_selector_model;
import async_tasks from "../../../packages/runtime/tasks";
namespace owner = memo_selector_model_owner; namespace model = memo_selector_model; namespace q = async_tasks;
fn gather(m: owner::Owner&, out: q::Work[>..]&) { out.clear(); loop { let work, ok = owner::take_work(m); if !ok { break; } out.push(work); } }
fn answer(m: owner::Owner&, work: q::Work) { var bytes: u8[>..] = []; format(bytes, work.request.key); assert(owner::complete(m, work.ticket, 200, bytes)); loop { let cleanup, ok = owner::take_work(m); if !ok { break; } assert(cleanup.kind != q::START); } }
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work);
    assert(work.len == 1 && work[0].kind == q::START && work[0].request.key == 1); answer(m, work[0]);
    assert(m.status == q::SUCCEEDED && m.published.v1 == 1 && m.published.v4 == 10);
    print("PASS derived memo selector starts left branch");
    owner::stage(m, 0); owner::flush(m); gather(m, work);
    assert(work.len == 1 && work[0].kind == q::START && work[0].request.key == 2);
    let right_work = work[0];
    owner::stage(m, 1); owner::flush(m); gather(m, work);
    assert(work.len == 0 && m.status == q::PENDING && m.published.v2 == 1 && m.published.v4 == 10);
    assert(owner::complete(m, right_work.ticket, 200, "2"));
    loop { let cleanup, ok = owner::take_work(m); if !ok { break; } assert(cleanup.kind != q::START); }
    assert(m.published.v0 == -1 && m.published.v1 == 0 && m.published.v2 == 2 && m.published.v4 == 200);
    print("PASS memo selector switches and restarts right branch");
    print("PASS inactive branch edit preserves the pending selected work");
    owner::stage(m, 2); owner::flush(m); gather(m, work);
    assert(work.len == 1 && work[0].kind == q::START && work[0].request.key == 3); answer(m, work[0]);
    assert(m.published.v3 == 3 && m.published.v4 == 300);
    owner::stage(m, 0); owner::flush(m); gather(m, work);
    assert(work.len == 1 && work[0].kind == q::START && work[0].request.key == 2);
    let left_work=work[0];
    owner::stage(m,3); owner::flush(m); gather(m,work);
    assert(work.len==0 && m.status==q::PENDING);
    assert(owner::complete(m,left_work.ticket,200,"2"));
    loop { let cleanup,ok=owner::take_work(m); if !ok {break;} assert(cleanup.kind!=q::START); }
    assert(m.published.v0 == 2 && m.published.v1 == 1 && m.published.v4 == 20);
    print("PASS unchanged memo selection preserves the pending original ticket");
    owner::dispose(m); assert(!owner::complete(m, left_work.ticket, 200, "late"));
    print("PASS memo selector disposal rejects late completion");
}
