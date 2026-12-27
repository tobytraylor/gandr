// Internal B002 runtime trace, not a new GSX authoring API.
import std;
import regions from "../../packages/runtime/output";
import regions.keyed_membership;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.component_owners;
import async_tasks.component_scopes;
namespace k = keyed_membership;
namespace q = async_tasks;
var checks: i64 = 0;
var m = k::empty(0);
fn checked(name: const u8[:]) { checks++; print("PASS ", name); }
export fn run() -> i64 {
    assert(k::init(m, 0, 3)); var first: i64[>..] = [10, 20, 30];
    var requests: q::Request[>..] = [];
    for key in first { requests.push(q::Request { operation: 7, key: key + 100 }); }
    let rev = m.live.revision; assert(k::commit(m, rev, first, requests));
    let ten = k::row(m, 10); let twenty = k::row(m, 20); assert(k::active(m, 10) && k::active(m, 20));
    assert(regions::emit(m.live.output, m.live.root, regions::child(twenty.output)) == regions::OK);
    assert(regions::claim_reader(m.live.output, twenty.output));
    var dispatched = false;
    loop { let work, present = q::take_work(m.live.scope); if !present { break; } if work.kind == q::START && work.request.key == 120 { dispatched = true; break; } }
    assert(dispatched);
    var reordered: i64[>..] = [30, 10]; var reordered_requests: q::Request[>..] = [q::Request { operation: 8, key: 130 }, q::Request { operation: 8, key: 110 }];
    assert(k::commit(m, m.live.revision, reordered, reordered_requests));
    assert(q::same(k::row(m, 10).task.ticket, ten.task.ticket));
    assert(k::row(m, 10).child.generation == ten.child.generation && k::row(m, 10).output.generation == ten.output.generation);
    assert(!component_owners::accepts(m.live.registry, m.live.scope, twenty.child) &&
        regions::status(m.live.output, twenty.output) == regions::CANCELLED);
    checked("reorder preserves retained component and output generations while removing authority");
    var cancellations = 0;
    loop { let work, present = async_tasks::take_work(m.live.scope); if !present { break; } if work.kind == q::CANCEL && q::same(work.ticket, twenty.task.ticket) { cancellations += 1; } }
    assert(cancellations == 1);
    assert(k::reap(m) == 0);
    let held, held_ok = regions::take(m.live.output, m.live.root); assert(held_ok && held.kind == regions::CHILD);
    assert(regions::detach(m.live.output, m.live.root, twenty.output) && regions::release_reader(m.live.output, twenty.output));
    assert(k::reap(m) == 1);
    // There is only one free slot. The candidate starts key 40 before key 50
    // fails admission; none of its task/output/store mutations may escape.
    var over: i64[>..] = [30, 40, 50]; var over_requests: q::Request[>..] = [q::Request { operation: 11 }; 3];
    let capacity_snapshot = to_bytes([m.live]);
    assert(!k::commit(m, m.live.revision, over, over_requests) && to_bytes([m.live]) == capacity_snapshot);
    assert(to_bytes([m.scratch]) == capacity_snapshot);
    assert(regions::finish(m.live.output, m.live.root));
    var reinstate: i64[>..] = [30, 10, 20]; var reinstate_requests: q::Request[>..] = [q::Request { operation: 9, key: 130 }, q::Request { operation: 9, key: 110 }, q::Request { operation: 9, key: 120 }];
    assert(k::commit(m, m.live.revision, reinstate, reinstate_requests));
    let renewed = k::row(m, 20); assert(renewed.child.generation > twenty.child.generation && renewed.output.generation > twenty.output.generation && !q::same(renewed.task.ticket, twenty.task.ticket));
    assert(!q::resolve(m.live.scope, m.live.pool, twenty.task.ticket, 99));
    var duplicate: i64[>..] = [30, 30]; var duplicate_requests: q::Request[>..] = [q::Request {}, q::Request {}];
    let duplicate_snapshot = to_bytes([m.live]); assert(!k::commit(m, m.live.revision, duplicate, duplicate_requests) && to_bytes([m.live]) == duplicate_snapshot && k::active(m, 10));
    checked("duplicate and capacity drafts reject without mutating the published membership");
    assert(!k::commit(m, m.live.revision - 1, reordered, reordered_requests));
    checked("stale membership revisions reject before staging");
    let late = k::row(m, 10).task.ticket; k::dispose(m);
    assert(!m.live.scope.active && !m.live.output.active && !q::resolve(m.live.scope, m.live.pool, late, 99));
    let stop, stopped = q::take_work(m.live.scope); assert(stopped && stop.kind == q::CANCEL_SCOPE);
    assert(!k::active(m, 10));
    return checks;
}
fn main() { run(); }
