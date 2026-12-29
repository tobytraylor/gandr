// Internal B007/B010 proof for parent-qualified keyed membership.
import std;
import regions from "../../packages/runtime/output";
import regions.keyed_membership;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.component_scopes;
namespace k = keyed_membership;
namespace q = async_tasks;
namespace cs = component_scopes;
var membership = k::empty(0);
var old_parent_a: cs::Handle  = cs::Handle {};
var old_parent_b: cs::Handle  = cs::Handle {};
var old_child_a:  k::Row<i64> = k::Row<i64> {};
var old_child_b:  k::Row<i64> = k::Row<i64> {};
fn initial() {
    assert(k::init(membership, 0, 8));
    var keys: i64[>..] = [1, 2, 7, 7]; var parents: i32[>..] = [-1, -1, 0, 1]; var requests: q::Request[>..] = [];
    for key in keys { requests.push(q::Request { operation: 21, key: key }); }
    assert(k::commit_nested(membership, membership.live.revision, keys, parents, requests));
    old_parent_a = k::row(membership, 1).child; old_parent_b = k::row(membership, 2).child;
    old_child_a = k::row(membership, 7, old_parent_a); old_child_b = k::row(membership, 7, old_parent_b);
    assert(old_child_a.child.slot > 0 && old_child_b.child.slot > 0 && old_child_a.child.slot != old_child_b.child.slot);
    assert(k::active(membership, 7, old_parent_a) && k::active(membership, 7, old_parent_b));
    assert(k::row(membership, 7).child.slot < 0);
    loop { let work, present = q::take_work(membership.live.scope); if !present { break; } }
}
fn topology() {
    var keys: i64[>..] = [2, 1, 7, 7]; var parents: i32[>..] = [-1, -1, 1, 0]; var requests: q::Request[>..] = [q::Request {}; 4];
    assert(k::commit_nested(membership, membership.live.revision, keys, parents, requests));
    assert(k::row(membership, 7, old_parent_a).child == old_child_a.child && k::row(membership, 7, old_parent_b).child == old_child_b.child);
    let snapshot = to_bytes([membership]); var bad_keys: i64[>..] = [2, 1, 7, 7]; var bad_parents: i32[>..] = [-1, -1, 1, 1];
    assert(!k::commit_nested(membership, membership.live.revision, bad_keys, bad_parents, requests) && to_bytes([membership]) == snapshot);
    bad_parents = [-1, 1, 0, 0];
    assert(!k::commit_nested(membership, membership.live.revision, bad_keys, bad_parents, requests) && to_bytes([membership]) == snapshot);
    // A real zero-valued parent key must not be confused with the root
    // sentinel during retention matching.
    var zero_keys: i64[>..] = [0, 2, 7, 7]; var zero_parents: i32[>..] = [-1, -1, 0, 1];
    assert(k::commit_nested(membership, membership.live.revision, zero_keys, zero_parents, requests));
    let zero_parent = k::row(membership, 0).child;
    assert(k::active(membership, 7, zero_parent) && !k::active(membership, 7, old_parent_a));
    let restored = to_bytes([membership]);
    var flat_keys: i64[>..] = [1, 2]; var flat_requests: q::Request[>..] = [q::Request {}; 2];
    assert(!k::commit(membership, membership.live.revision, flat_keys, flat_requests) && to_bytes([membership]) == restored);
}
fn retire_and_reap() {
    // Remove only parent A: the same child key under parent B remains live.
    var keys: i64[>..] = [2, 7]; var parents: i32[>..] = [-1, 0]; var requests: q::Request[>..] = [q::Request {}; 2];
    assert(k::commit_nested(membership, membership.live.revision, keys, parents, requests));
    assert(!k::active(membership, 7, old_parent_a) && k::active(membership, 7, old_parent_b));
    assert(!k::complete(membership, old_child_a, 22));
    var empty_keys: i64[>..] = []; var empty_parents: i32[>..] = []; var empty_requests: q::Request[>..] = [];
    assert(k::commit_nested(membership, membership.live.revision, empty_keys, empty_parents, empty_requests));
    loop { let work, present = q::take_work(membership.live.scope); if !present { break; } }
    assert(regions::claim_reader(membership.live.output, old_child_b.output));
    assert(k::reap(membership) == 0);
    assert(regions::release_reader(membership.live.output, old_child_b.output));
    let pending_reap = k::retired_count(membership); let reap_result = k::reap(membership);
    assert(reap_result == pending_reap && k::retired_count(membership) == 0);
}
fn fresh_generation() {
    var keys: i64[>..] = [1, 2, 7, 7]; var parents: i32[>..] = [-1, -1, 0, 1]; var requests: q::Request[>..] = [q::Request {}; 4];
    assert(k::commit_nested(membership, membership.live.revision, keys, parents, requests));
    let fresh_a_parent = k::row(membership, 1).child; let fresh_a = k::row(membership, 7, fresh_a_parent);
    assert(fresh_a.child.generation > old_child_a.child.generation && !k::complete(membership, old_child_a, 22));
    loop { let work, present = q::take_work(membership.live.scope); if !present { break; } if work.kind == q::START && work.request.key == 7 { break; } }
    assert(k::complete(membership, fresh_a, 22));
}
export fn run() -> i64 { initial(); topology(); retire_and_reap(); fresh_generation(); return 1; }
fn main() { run(); }
