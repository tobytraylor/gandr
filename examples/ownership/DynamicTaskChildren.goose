import std;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.component_owners;
import async_tasks.component_scopes;
import streams from "../../packages/runtime/streams";
import async_tasks.component_streams;
namespace q = async_tasks;
namespace owners = component_owners;
namespace scopes = component_scopes;
namespace stream = streams;
namespace stream_owner = component_streams;

fn take_start(s: q::Scope&, expected: q::Token) {
    var found = false;
    for i in 64 {
        let w, ok = q::take_work(s);
        if !ok { break; }
        if w.kind == q::START && q::same(w.ticket, expected) { found = true; break; }
    }
    assert(found);
}

fn drain_cancel(s: q::Scope&, expected: q::Token) {
    var found = false;
    for i in 64 {
        let w, ok = q::take_work(s);
        if !ok { break; }
        if w.kind == q::CANCEL && q::same(w.ticket, expected) { found = true; break; }
    }
    assert(found);
}

fn drain_cancel_set(s: q::Scope&, first: q::Token, second: q::Token) {
    var first_found = false;
    var second_found = false;
    for i in 64 {
        let w, ok = q::take_work(s);
        if !ok { break; }
        assert(w.kind == q::CANCEL);
        if q::same(w.ticket, first) { assert(!first_found); first_found = true; }
        else if q::same(w.ticket, second) { assert(!second_found); second_found = true; }
        else { assert(false); }
    }
    assert(first_found && second_found);
}

fn check_task_capacity() {
    var s = q::scope();
    var values = q::store(s, 0 as i64);
    var reg = owners::registry(s, 1);
    let row = owners::mount(reg, s, 500);
    var tasks: q::Task<i64>[32] = [q::Task<i64> {}; 32];
    for i in 32 {
        tasks[i] = owners::start(reg, s, values, row, q::request(1, "capacity", 500 + i));
        assert(tasks[i].admission.kind == 0);
    }
    assert(s.count == 32);
    let full_bytes = to_bytes([reg]);
    let rejected = owners::start(reg, s, values, row, q::request(1, "overflow", 999));
    assert(rejected.admission.kind == q::CAPACITY && s.count == 32 && to_bytes([reg]) == full_bytes);
    for task in tasks { assert(q::read(s, values, task).status == q::PENDING); }
    assert(owners::retire(reg, s, row));
    assert(owners::reclaim(reg, s) == 0);
    var canceled: i64 = 0;
    for i in 64 {
        let work, ok = q::take_work(s);
        if !ok { break; }
        assert(work.kind != q::START);
        if work.kind == q::CANCEL { canceled++; }
    }
    assert(canceled == 0 && s.count == 0);
    assert(owners::reclaim(reg, s) == 1);
    for task_node in s.nodes { assert(task_node.state == q::FREE); }
    let fresh = owners::mount(reg, s, 500);
    assert(fresh.slot == row.slot && fresh.generation > row.generation);
    assert(!q::resolve(s, values, tasks[0].ticket, 1));
    let fresh_task = owners::start(reg, s, values, fresh, q::request(1, "fresh", 500));
    assert(fresh_task.admission.kind == 0); take_start(s, fresh_task.ticket);
    assert(owners::retire(reg, s, fresh)); drain_cancel(s, fresh_task.ticket);
    assert(owners::reclaim(reg, s) == 1);
    q::dispose(s); let end, end_ok = q::take_work(s); assert(end_ok && end.kind == q::CANCEL_SCOPE);
}

export fn warm_run() -> i64 {
    var s = q::scope();
    var values = q::store(s, 0 as i64);
    var reg = owners::registry(s, 1);
    var completed: i64 = 0;
    for i in 8 {
        let row = owners::mount(reg, s, 700 + i);
        let task = owners::start(reg, s, values, row, q::request(1, "warm", 700 + i));
        assert(task.admission.kind == 0); take_start(s, task.ticket);
        assert(owners::retire(reg, s, row)); drain_cancel(s, task.ticket);
        assert(owners::reclaim(reg, s) > 0); completed++;
    }
    q::dispose(s);
    let final_work, final_ok = q::take_work(s);
    assert(final_ok && final_work.kind == q::CANCEL_SCOPE);
    return completed;
}

fn check_nested_children() {
    var s = q::scope();
    var values = q::store(s, 0 as i64);
    var reg = owners::registry(s, 6);
    let root = owners::root(reg);
    let parent = owners::mount(reg, s, 110, root);
    let child = owners::mount(reg, s, 111, parent);
    let grandchild = owners::mount(reg, s, 112, child);
    let sibling = owners::mount(reg, s, 210, root);
    assert(owners::accepts(reg, s, parent) && owners::accepts(reg, s, child));
    assert(owners::accepts(reg, s, grandchild) && owners::accepts(reg, s, sibling));
    assert(owners::find(reg, s, 112).slot == grandchild.slot);
    // These checks have free slots: rejection must be the authority/key guard.
    let before_rejection = to_bytes([reg]);
    assert(owners::mount(reg, s, 111, parent).slot < 0);
    assert(to_bytes([reg]) == before_rejection);
    let foreign = owners::registry(s, 1);
    assert(owners::mount(reg, s, 310, owners::root(foreign)).slot < 0);
    assert(to_bytes([reg]) == before_rejection);
    assert(owners::mount(reg, s, 310, scopes::Handle {}).slot < 0);
    assert(to_bytes([reg]) == before_rejection);
    let sibling_child = owners::mount(reg, s, 211, sibling);
    let sibling_grandchild = owners::mount(reg, s, 212, sibling_child);
    let full = to_bytes([reg]);
    assert(owners::mount(reg, s, 999, sibling_grandchild).slot < 0);
    assert(to_bytes([reg]) == full);
    let child_task = owners::start(reg, s, values, child, q::request(1, "nested-child", 111));
    let grand_task = owners::start(reg, s, values, grandchild, q::request(1, "nested-grand", 112));
    let sibling_task = owners::start(reg, s, values, sibling_child, q::request(1, "nested-sibling", 211));
    assert(child_task.admission.kind == 0 && grand_task.admission.kind == 0 && sibling_task.admission.kind == 0);
    take_start(s, child_task.ticket); take_start(s, grand_task.ticket); take_start(s, sibling_task.ticket);
    let subtree_join = q::all(s, grand_task, sibling_task);
    assert(owners::retire(reg, s, parent));
    assert(!owners::accepts(reg, s, parent) && !owners::accepts(reg, s, child) && !owners::accepts(reg, s, grandchild));
    assert(owners::accepts(reg, s, sibling) && owners::accepts(reg, s, sibling_child) && owners::accepts(reg, s, sibling_grandchild));
    assert(q::read(s, values, child_task).status == q::CANCELLED);
    assert(q::read(s, values, grand_task).status == q::CANCELLED);
    assert(q::read(s, values, sibling_task).status == q::PENDING);
    drain_cancel_set(s, child_task.ticket, grand_task.ticket);
    assert(owners::reclaim(reg, s) == 0);
    assert(q::resolve(s, values, sibling_task.ticket, 211));
    assert(q::read(s, values, sibling_task).value == 211);
    assert(q::release(s, subtree_join));
    assert(owners::reclaim(reg, s) == 3);
    assert(!q::resolve(s, values, child_task.ticket, 999));
    // Free slots again make stale-parent rejection independent of capacity.
    let after_reclaim = to_bytes([reg]);
    assert(owners::mount(reg, s, 113, parent).slot < 0);
    assert(to_bytes([reg]) == after_reclaim);
    let parent2 = owners::mount(reg, s, 110, root);
    let renewed_parent = to_bytes([reg]);
    assert(owners::mount(reg, s, 113, parent).slot < 0);
    assert(to_bytes([reg]) == renewed_parent);
    let child2 = owners::mount(reg, s, 111, parent2);
    let grand2 = owners::mount(reg, s, 112, child2);
    assert(parent2.slot == parent.slot && parent2.generation > parent.generation);
    assert(child2.slot == child.slot && child2.generation > child.generation);
    assert(grand2.slot == grandchild.slot && grand2.generation > grandchild.generation);
    assert(!owners::accepts(reg, s, parent) && !owners::accepts(reg, s, child));
    assert(!q::resolve(s, values, grand_task.ticket, 112));
    assert(owners::retire(reg, s, parent2));
    assert(owners::reclaim(reg, s) == 3);
    let other_stream_row = owners::mount(reg, s, 310, root);
    var stream_scope = stream::scope(); let stream_input = stream::source(stream_scope);
    let sibling_subscription = stream_owner::bind_stream(reg, s, sibling_child, stream_scope, stream_input);
    let other_subscription = stream_owner::bind_stream(reg, s, other_stream_row, stream_scope, stream_input);
    assert(sibling_subscription.owner != 0);
    assert(other_subscription.owner != 0);
    assert(stream::send(stream_scope, stream_input, 77));
    let stream_event, stream_ok = stream::take_subscription(stream_scope, sibling_subscription);
    assert(stream_ok && stream_event.value.items[0] == 77);
    let other_event, other_ok = stream::take_subscription(stream_scope, other_subscription);
    assert(other_ok && other_event.value.items[0] == 77);
    var wrong_stream_scope = stream::scope(); let registry_snapshot = to_bytes([reg]);
    assert(!stream_owner::retire_streams(reg, s, sibling, wrong_stream_scope));
    assert(to_bytes([reg]) == registry_snapshot); stream::dispose(wrong_stream_scope);
    assert(stream_owner::retire_streams(reg, s, sibling, stream_scope));
    let _, stale_stream = stream::take_subscription(stream_scope, sibling_subscription);
    assert(!stale_stream); stream::dispose(stream_scope);
    assert(!owners::accepts(reg, s, sibling_child) && !owners::accepts(reg, s, sibling_grandchild));
    assert(owners::reclaim(reg, s) == 3);
    assert(owners::accepts(reg, s, other_stream_row));
    q::dispose(s);
    let done, done_ok = q::take_work(s); assert(done_ok && done.kind == q::CANCEL_SCOPE);
    print("PASS nested parent retirement cancels descendants and preserves sibling");
}

fn check_nested_capacity() {
    var s = q::scope();
    var values = q::store(s, 0 as i64);
    var reg = owners::registry(s, 32);
    let root = owners::root(reg);
    var parent = root;
    var old: scopes::Handle[32] = [scopes::Handle {}; 32];
    for i in 32 {
        let next = owners::mount(reg, s, 3000 + i, parent);
        assert(next.slot == i + 1); old[i] = next; parent = next;
    }
    let full = to_bytes([reg]);
    assert(owners::mount(reg, s, 9999, parent).slot < 0);
    assert(to_bytes([reg]) == full);
    assert(owners::retire(reg, s, old[0]));
    for handle in old { assert(!owners::accepts(reg, s, handle)); }
    assert(owners::reclaim(reg, s) == 32);
    parent = root;
    var first = scopes::Handle {};
    for i in 32 {
        let next = owners::mount(reg, s, 4000 + i, parent);
        assert(next.slot == old[i].slot && next.generation > old[i].generation);
        if i == 0 { first = next; } parent = next;
    }
    let task = owners::start(reg, s, values, parent, q::request(1, "deep", 4031));
    let independent = q::start(s, values, q::request(1, "outside-registry", 7000));
    assert(task.admission.kind == 0 && independent.admission.kind == 0);
    take_start(s, task.ticket); take_start(s, independent.ticket);
    let join = q::all(s, task, independent);
    assert(owners::retire(reg, s, first));
    assert(owners::reclaim(reg, s) == 0);
    drain_cancel(s, task.ticket);
    assert(s.count == 0 && owners::reclaim(reg, s) == 0);
    assert(q::read(s, values, independent).status == q::PENDING);
    assert(q::resolve(s, values, independent.ticket, 7000));
    assert(q::release(s, join));
    assert(owners::reclaim(reg, s) == 32);
    assert(!q::resolve(s, values, task.ticket, 4031));
    assert(q::release(s, values, independent));
    q::dispose(s); let end, ok = q::take_work(s); assert(ok && end.kind == q::CANCEL_SCOPE);
}

export fn warm_nested_run() -> i64 {
    var s = q::scope();
    var values = q::store(s, 0 as i64);
    var reg = owners::registry(s, 3);
    let root = owners::root(reg);
    var completed: i64 = 0;
    var previous_parent = scopes::Handle {};
    var previous_child = scopes::Handle {};
    for i in 8 {
        let parent = owners::mount(reg, s, 800 + i, root);
        if i > 0 {
            let before_stale = to_bytes([reg]);
            assert(owners::mount(reg, s, 10000 + i, previous_parent).slot < 0);
            assert(to_bytes([reg]) == before_stale);
        }
        let child = owners::mount(reg, s, 900 + i, parent);
        assert(parent.slot > 0 && child.slot > 0);
        if i > 0 {
            assert(parent.generation > previous_parent.generation && child.generation > previous_child.generation);
            assert(!owners::accepts(reg, s, previous_parent) && !owners::accepts(reg, s, previous_child));
        }
        let task = owners::start(reg, s, values, child, q::request(1, "nested-warm", 900 + i));
        assert(task.admission.kind == 0); take_start(s, task.ticket);
        assert(owners::retire(reg, s, parent));
        let before_retiring = to_bytes([reg]);
        assert(owners::mount(reg, s, 20000 + i, parent).slot < 0);
        assert(to_bytes([reg]) == before_retiring);
        drain_cancel(s, task.ticket);
        assert(owners::reclaim(reg, s) == 2); completed++;
        previous_parent = parent; previous_child = child;
    }
    q::dispose(s);
    let end, end_ok = q::take_work(s); assert(end_ok && end.kind == q::CANCEL_SCOPE);
    return completed;
}

fn check_parent_scoped_keys() {
    var s = q::scope(); var reg = owners::registry(s, 4); let root = owners::root(reg);
    let parent_a = owners::mount(reg, s, 10, root); let parent_b = owners::mount(reg, s, 20, root);
    let child_a = owners::mount(reg, s, 77, parent_a); let child_b = owners::mount(reg, s, 77, parent_b);
    assert(child_a.slot > 0 && child_b.slot > 0 && child_a.slot != child_b.slot);
    assert(owners::find(reg, s, 77, parent_a) == child_a && owners::find(reg, s, 77, parent_b) == child_b);
    assert(owners::find(reg, s, 77).slot < 0);
    let snapshot = to_bytes([reg]); assert(owners::mount(reg, s, 77, parent_a).slot < 0 && to_bytes([reg]) == snapshot);
    assert(owners::retire(reg, s, parent_a));
    assert(!owners::accepts(reg, s, child_a) && owners::accepts(reg, s, child_b));
    assert(owners::find(reg, s, 77, parent_a).slot < 0 && owners::find(reg, s, 77, parent_b) == child_b);
    assert(owners::reclaim(reg, s) == 2);
    let parent_a2 = owners::mount(reg, s, 10, root); let child_a2 = owners::mount(reg, s, 77, parent_a2);
    assert(parent_a2.generation > parent_a.generation && child_a2.generation > child_a.generation);
    assert(!owners::accepts(reg, s, child_a) && owners::find(reg, s, 77, parent_a2) == child_a2);
    print("PASS parent-scoped keys isolate duplicates and stale generations");
}

fn main() {
    check_task_capacity();
    check_nested_children();
    check_nested_capacity();
    check_parent_scoped_keys();
    assert(warm_nested_run() == 8);
    var s = q::scope();
    var values = q::store(s, 0 as i64);
    var reg = owners::registry(s, 2);
    let root = owners::root(reg);
    assert(owners::accepts(reg, s, root));

    let loading = owners::mount(reg, s, 10);
    let independent = owners::mount(reg, s, 20);
    assert(owners::accepts(reg, s, loading) && owners::accepts(reg, s, independent));
    assert(owners::find(reg, s, 10).slot == loading.slot);
    assert(owners::find(reg, s, 999).slot < 0);
    assert(owners::mount(reg, s, 20).slot < 0);
    assert(owners::mount(reg, s, 30).slot < 0);

    let slow = owners::start(reg, s, values, loading, q::request(1, "loading", 10));
    let fast = owners::start(reg, s, values, independent, q::request(1, "independent", 20));
    assert(slow.admission.kind == 0 && fast.admission.kind == 0);
    take_start(s, slow.ticket); take_start(s, fast.ticket);
    assert(q::resolve(s, values, fast.ticket, 20));
    assert(q::read(s, values, fast).status == q::SUCCEEDED && q::read(s, values, fast).value == 20);
    assert(owners::retire(reg, s, loading));
    assert(q::read(s, values, slow).status == q::CANCELLED);
    assert(owners::mount(reg, s, 10).slot < 0);
    let root_task = owners::start(reg, s, values, root, q::request(1, "root", 0));
    assert(root_task.admission.kind != 0);
    assert(owners::reclaim(reg, s) == 0);
    drain_cancel(s, slow.ticket);
    assert(!q::resolve(s, values, slow.ticket, 999));
    assert(owners::reclaim(reg, s) > 0);
    assert(!owners::accepts(reg, s, loading) && owners::accepts(reg, s, independent));
    print("PASS remove loading child drains cancellation and preserves independent row");

    let reused = owners::mount(reg, s, 10);
    assert(owners::accepts(reg, s, reused) && reused.generation != loading.generation);
    let replacement = owners::start(reg, s, values, reused, q::request(1, "replacement", 10));
    assert(replacement.admission.kind == 0); take_start(s, replacement.ticket);
    assert(!q::resolve(s, values, slow.ticket, 10));
    assert(q::resolve(s, values, replacement.ticket, 10));
    assert(q::read(s, values, replacement).value == 10);
    print("PASS key reuse creates a fresh owner generation and rejects stale completion");

    let other = q::scope();
    var foreign = q::store(other, 0 as i64);
    let wrong = owners::start(reg, s, foreign, reused, q::request(1, "foreign", 10));
    assert(wrong.admission.kind != 0);
    var other_reg = owners::registry(other, 1);
    let other_root = owners::root(other_reg);
    let other_row = owners::mount(other_reg, other, 77);
    let foreign_task = owners::start(other_reg, other, foreign, other_row, q::request(1, "other", 77));
    assert(foreign_task.admission.kind == 0);
    assert(!owners::release(reg, s, values, other_row, foreign_task));
    assert(q::read(other, foreign, foreign_task).status == q::PENDING);
    q::dispose(other);
    var other_reg_same = owners::registry(s, 1);
    let other_same_root = owners::root(other_reg_same);
    let other_same_row = owners::mount(other_reg_same, s, 70);
    let other_same_task = owners::start(other_reg_same, s, values, other_same_row, q::request(1, "other-reg", 70));
    assert(other_same_task.admission.kind == 0);
    assert(!owners::release(reg, s, values, other_same_row, other_same_task));
    assert(q::read(s, values, other_same_task).status == q::PENDING);
    let other_same_work, other_same_ok = q::take_work(s); assert(other_same_ok && q::same(other_same_work.ticket, other_same_task.ticket));
    assert(q::resolve(s, values, other_same_task.ticket, 70));
    assert(!owners::release(reg, s, values, other_same_row, other_same_task));
    assert(q::read(s, values, other_same_task).status == q::SUCCEEDED && q::read(s, values, other_same_task).value == 70);
    assert(!owners::release(reg, s, values, reused, fast));
    assert(q::read(s, values, fast).status == q::SUCCEEDED && q::read(s, values, fast).value == 20);
    let timed = owners::start(reg, s, values, reused, q::request(1, "zero", 10), 0);
    assert(timed.admission.kind == 0 && q::read(s, values, timed).status == q::TIMED_OUT);
    assert(owners::release(reg, s, values, reused, timed));
    assert(!owners::release(reg, s, values, reused, timed));
    print("PASS foreign stores and zero-timeout admission fail safely");

    let same_a = owners::start(reg, s, values, reused, q::request(1, "same-a", 10));
    let same_b = owners::start(reg, s, values, reused, q::request(1, "same-b", 10));
    let sibling_task = owners::start(reg, s, values, independent, q::request(1, "sibling", 20));
    take_start(s, same_a.ticket); take_start(s, same_b.ticket); take_start(s, sibling_task.ticket);
    assert(owners::retire(reg, s, reused));
    assert(q::read(s, values, same_a).status == q::CANCELLED && q::read(s, values, same_b).status == q::CANCELLED);
    drain_cancel(s, same_a.ticket); drain_cancel(s, same_b.ticket);
    assert(!q::resolve(s, values, same_a.ticket, 10) && !q::resolve(s, values, same_b.ticket, 10));
    assert(owners::release(reg, s, values, reused, same_a));
    assert(!owners::release(reg, s, values, reused, same_a));
    assert(owners::reclaim(reg, s) == 1);
    assert(!owners::release(reg, s, values, reused, same_b));
    assert(q::resolve(s, values, sibling_task.ticket, 20));
    print("PASS retiring one child cancels multiple tasks without orphaning the sibling");

    var cap_reg = owners::registry(s, 32);
    let cap_root = owners::root(cap_reg);
    var cap_first = scopes::Handle {};
    for i in 32 {
        let row = owners::mount(cap_reg, s, 1000 + i);
        if i == 0 { cap_first = row; }
        assert(owners::accepts(cap_reg, s, row));
    }
    let cap_snapshot = to_bytes([cap_reg]);
    assert(owners::mount(cap_reg, s, 1000).slot < 0);
    assert(to_bytes([cap_reg]) == cap_snapshot);
    assert(owners::mount(cap_reg, s, 2000).slot < 0);
    assert(to_bytes([cap_reg]) == cap_snapshot);
    assert(owners::accepts(cap_reg, s, cap_root) && owners::accepts(cap_reg, s, cap_first) && owners::find(cap_reg, s, 1000).slot == cap_first.slot);
    print("PASS full 32-row reserved capacity admits every slot and rejects the next mount");

    let joined_a = owners::mount(reg, s, 30);
    assert(owners::accepts(reg, s, joined_a));
    let joined_task_a = owners::start(reg, s, values, joined_a, q::request(1, "joined-a", 30));
    let joined_task_b = q::start(s, values, q::request(1, "joined-b", 31));
    take_start(s, joined_task_a.ticket); take_start(s, joined_task_b.ticket);
    let joined = q::all(s, joined_task_a, joined_task_b);
    assert(owners::retire(reg, s, joined_a));
    drain_cancel(s, joined_task_a.ticket);
    assert(owners::reclaim(reg, s) == 0);
    assert(q::resolve(s, values, joined_task_b.ticket, 31));
    assert(q::read(s, values, values, joined).status != q::SUCCEEDED);
    assert(q::release(s, joined));
    assert(owners::reclaim(reg, s) > 0);
    print("PASS join pins retired task until cancellation drain and join release");

    let parent_row = owners::mount(reg, s, 40);
    let parent_task = owners::start(reg, s, values, parent_row, q::request(1, "parent", 40));
    let orphan = q::start(s, values, q::request(1, "orphan", 41));
    take_start(s, parent_task.ticket);
    take_start(s, orphan.ticket);
    assert(owners::retire(reg, s, root));
    assert(!owners::accepts(reg, s, parent_row));
    drain_cancel(s, parent_task.ticket);
    assert(!q::resolve(s, values, parent_task.ticket, 40));
    assert(q::resolve(s, values, orphan.ticket, 41) && q::read(s, values, orphan).value == 41);
    assert(owners::reclaim(reg, s) == 2);
    assert(!q::resolve(s, values, replacement.ticket, 77));
    print("PASS parent retirement rejects late work while independent task resolves");

    var cycle = owners::registry(s, 1);
    let cycle_root = owners::root(cycle);
    var previous = scopes::Handle {};
    var previous_task = q::Token {};
    for i in 8 {
        let row = owners::mount(cycle, s, 100);
        if i > 0 { assert(row.generation > previous.generation); assert(!owners::accepts(cycle, s, previous)); assert(!q::resolve(s, values, previous_task, 999)); }
        let task = owners::start(cycle, s, values, row, q::request(1, "cycle", 100 + i));
        take_start(s, task.ticket); assert(owners::retire(cycle, s, row)); drain_cancel(s, task.ticket);
        assert(owners::reclaim(cycle, s) > 0); assert(!owners::accepts(cycle, s, row)); previous = row; previous_task = task.ticket;
        assert(owners::accepts(cycle, s, cycle_root));
    }
    let disposed_row = owners::mount(cycle, s, 900);
    let disposed_task = owners::start(cycle, s, values, disposed_row, q::request(1, "disposed", 900));
    assert(disposed_task.admission.kind == 0); take_start(s, disposed_task.ticket);
    q::dispose(s);
    assert(!owners::accepts(cycle, s, cycle_root) && !owners::accepts(cycle, s, disposed_row));
    assert(owners::mount(cycle, s, 901).slot < 0);
    assert(!q::resolve(s, values, disposed_task.ticket, 900));
    let scope_end, scope_end_ok = q::take_work(s);
    assert(scope_end_ok && scope_end.kind == q::CANCEL_SCOPE);
    assert(warm_run() == 8);
    print("PASS repeated slot reuse and scope disposal reject stale ownership");
}
