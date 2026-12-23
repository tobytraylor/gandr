import std;
import async_tasks from "../packages/runtime/tasks";
namespace q = async_tasks;

fn chain() {
    var s = q::scope();
    var pool = q::store(s, 0 as i64);
    let first = q::start(s, pool, q::request(1, "chain"));
    let start_work, has_start = q::take_work(s);
    assert(has_start && start_work.kind == q::START);
    var current = first.ticket;
    for i in 31 {
        let ticket, error = q::join(s, [current]);
        assert(error.kind == 0);
        current = ticket;
    }
    assert(q::state(s, current) == q::PENDING);
    assert(q::resolve(s, pool, first.ticket, 41));
    let leaf_result = q::read(s, pool, first);
    assert(leaf_result.status == q::SUCCEEDED && leaf_result.value == 41);
    assert(q::state(s, current) == q::SUCCEEDED);
    print("PASS 31-level acyclic join chain settles in order");
}

fn reverse_chain() {
    var s = q::scope();
    var pool = q::store(s, 0 as i64);
    var tasks: q::Task<i64>[32] = [q::Task<i64> {}; 32];
    for i in 32 { tasks[i] = q::start(s, pool, q::request(1, "reverse")); }
    let leaf = tasks[31];
    var current = leaf.ticket;
    for offset in 31 {
        let slot = 30 - offset;
        assert(q::cancel(s, tasks[slot]));
        assert(q::release(s, pool, tasks[slot]));
        let ticket, error = q::join(s, [current]);
        assert(error.kind == 0 && ticket.slot == slot);
        current = ticket;
    }
    assert(q::state(s, current) == q::PENDING);
    let leaf_work, has_leaf = q::take_work(s);
    assert(has_leaf && q::same(leaf_work.ticket, leaf.ticket));
    assert(q::resolve(s, pool, leaf.ticket, 73));
    assert(q::state(s, current) == q::SUCCEEDED);
    print("PASS reverse-slot 31-level join chain propagates at full depth");
}

fn capacity_and_cleanup() {
    var s = q::scope();
    var pool = q::store(s, 0 as i64);
    var tasks: q::Task<i64>[32] = [q::Task<i64> {}; 32];
    for i in 32 {
        tasks[i] = q::start(s, pool, q::request(1, "capacity"));
        assert(tasks[i].admission.kind == 0);
    }
    let rejected = q::start(s, pool, q::request(1, "overflow"));
    assert(rejected.admission.kind == q::CAPACITY && s.active);
    let rejected_result = q::read(s, pool, rejected);
    assert(rejected_result.status == q::FAILED && rejected_result.error.kind == q::CAPACITY);
    let failed_group = q::all(s, tasks[0], rejected);
    assert(failed_group.admission.kind == q::CAPACITY);
    assert(q::resolve(s, pool, tasks[0].ticket, 23));
    let admitted = q::read(s, pool, tasks[0]);
    assert(admitted.status == q::SUCCEEDED && admitted.value == 23);
    q::dispose(s);
    let cancelled, has_cancel = q::take_work(s);
    assert(has_cancel && cancelled.kind == q::CANCEL_SCOPE && !s.active);
    print("PASS task admission capacity is structured and disposal cleans work");
}

fn generations_and_isolation() {
    var first_scope = q::scope();
    var first_pool = q::store(first_scope, 0 as i64);
    let old = q::start(first_scope, first_pool, q::request(1, "old"));
    assert(q::cancel(first_scope, old));
    assert(q::release(first_scope, first_pool, old));
    let fresh = q::start(first_scope, first_pool, q::request(1, "fresh"));
    assert(fresh.admission.kind == 0);
    assert(!q::resolve(first_scope, first_pool, old.ticket, 9));

    var other_scope = q::scope();
    var other_pool = q::store(other_scope, 0 as i64);
    let unrelated = q::start(other_scope, other_pool, q::request(1, "other"));
    assert(!q::resolve(other_scope, other_pool, old.ticket, 8));
    assert(q::resolve(other_scope, other_pool, unrelated.ticket, 17));
    let result = q::read(other_scope, other_pool, unrelated);
    assert(result.status == q::SUCCEEDED && result.value == 17);
    q::dispose(first_scope);
    q::dispose(other_scope);
    print("PASS stale generations, foreign owners and unrelated progress are isolated");
}

fn main() {
    chain();
    reverse_chain();
    capacity_and_cleanup();
    generations_and_isolation();
}
