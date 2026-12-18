import std;
import context_reads_owner from "../../../build/context-reads/generated";
import async_tasks from "../../../packages/runtime/tasks";
namespace view = context_reads_owner;
namespace q = async_tasks;
fn starts(m: view::Owner&) -> q::Work[>..] {
    var work: q::Work[>..] = [];
    loop { let next, ok = view::take_work(m); if !ok { break; } if next.kind == q::START { work.push(next); } }
    return work;
}
fn main() {
    var first = view::begin(0, 101);
    var second = view::begin(0, 202);
    let a = starts(first); let b = starts(second);
    assert(a.len == 2 && b.len == 2);
    assert(first.status == q::PENDING && second.status == q::PENDING);
    for next in b { assert(view::complete(second, next.ticket, 200, "3")); }
    assert(second.status == q::SUCCEEDED);
    assert(second.published.v1 == 205 && second.published.v2 == 205);
    assert(first.status == q::PENDING);
    for next in a { assert(view::complete(first, next.ticket, 200, "3")); }
    assert(first.status == q::SUCCEEDED);
    assert(first.published.v1 == 104 && first.published.v2 == 104);
    assert(view::begin().closed);
    view::dispose(first); view::dispose(second);
    print("PASS independent SSR owners retain hidden context through direct and wrapped async reads");
}
