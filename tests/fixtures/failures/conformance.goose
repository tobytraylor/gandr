import std;
import async_tasks from "__TASK_ROOT__";
import async_tasks.failure_scopes;
import async_tasks.component_scopes;
import async_tasks.async_values;
namespace f = failure_scopes; namespace c = component_scopes; namespace q = async_tasks;

fn check(ok: bool, label: const u8[:]) { if !ok { print("FAIL ", label); } else { print("PASS ", label); } assert(ok); }
fn main() {
    var empty = f::empty(); check(empty.phase == f::PHASE_FREE, "empty state invariant");
    var tree = c::begin(); let root = c::add(tree, -1); let other = c::add(tree, -1); let child = c::add(tree, root);
    let h = c::handle(tree, root); let oh = c::handle(tree, other); let ch = c::handle(tree, child);
    // Invalid public values are tested while otherwise eligible to fail.
    let canonical, canonical_ok = f::safe(q::APPLICATION, 1, "safe"); check(canonical_ok, "canonical public constructor");
    var forged_code = canonical; forged_code.code = -1; var pc = f::begin(tree, h, 1); check(!f::fail(pc, tree, h, 1, q::Error { kind: q::APPLICATION }, forged_code) && f::pending(pc), "fresh pending rejects forged negative code");
    var forged_tail = canonical; forged_tail.message.bytes[4] = 1; var pt = f::begin(tree, h, 1); check(!f::fail(pt, tree, h, 1, q::Error { kind: q::APPLICATION }, forged_tail) && f::pending(pt), "fresh pending rejects forged nonzero tail");
    var forged_utf8 = canonical; forged_utf8.message.bytes[0] = 0xff; var pu = f::begin(tree, h, 1); check(!f::fail(pu, tree, h, 1, q::Error { kind: q::APPLICATION }, forged_utf8) && f::pending(pu), "fresh pending rejects forged UTF8");
    var forged_length = canonical; forged_length.message.len = 257; var pl = f::begin(tree, h, 1); check(!f::fail(pl, tree, h, 1, q::Error { kind: q::APPLICATION }, forged_length) && f::pending(pl), "fresh pending rejects forged oversized length");
    var forged_category = canonical; forged_category.category = q::DISPOSED; var pk = f::begin(tree, h, 1); check(!f::fail(pk, tree, h, 1, q::Error { kind: q::APPLICATION }, forged_category) && f::pending(pk), "fresh pending rejects forged lifecycle category");
    var pn = f::begin(tree, h, 1); check(!f::fail(pn, tree, h, 1, q::Error {}, canonical) && !f::fail(pn, tree, h, 1, q::Error { kind: q::CANCELLATION }, canonical), "fresh pending rejects no-error and cancellation");
    let projected, projected_ok = f::default_projection(q::Error { kind: q::APPLICATION, code: 8675309, origin: q::Token { owner: 123, slot: 5, generation: 987 } }); check(projected_ok && projected.code == 0 && async_values::view(projected.message) == "The operation failed.", "default application projection never copies private code");
    var a = f::begin(tree, h, 1); var b = f::begin(tree, h, 1); check(f::fail(a, tree, h, 1, q::Error { kind: q::APPLICATION }, canonical) && f::fail(b, tree, h, 1, q::Error { kind: q::APPLICATION }, canonical), "same-component independent failure states");
    let ac, ac_ok = f::reset_cap(a, tree); check(ac_ok && !f::reset_with(b, tree, ac), "same-component same-epoch reset cannot cross state identity");
    var foreign_tree = c::begin(); c::add(foreign_tree, -1); var forged_cap = ac; forged_cap.component.tree = foreign_tree.identity; check(!f::reset_with(a, tree, forged_cap), "reset rejects forged component tree identity");
    var exhausted_failed = f::begin(tree, h, q::MAX); check(f::fail(exhausted_failed, tree, h, q::MAX, q::Error { kind: q::APPLICATION }, canonical), "last legal epoch can record failure");
    let exhausted_cap, exhausted_ok = f::reset_cap(exhausted_failed, tree); check(!exhausted_ok && !f::restart(exhausted_failed, tree, h), "failed exhausted epoch issues no reset capability");
    var owned = canonical; var owned_state = f::begin(tree, h, 1); assert(f::fail(owned_state, tree, h, 1, q::Error { kind: q::APPLICATION }, owned)); owned.message.bytes[0] = 'X'; let copied, copied_ok = f::public(owned_state); check(copied_ok && async_values::view(copied.message) == "safe", "failure owns copied message storage");
    let owned_cap, owned_ok = f::reset_cap(owned_state, tree); assert(owned_ok && f::reset_with(owned_state, tree, owned_cap)); assert(f::complete(owned_state, tree, h, 2)); check(owned_state.public.category == 0 && owned_state.public.code == 0 && owned_state.public.message.len == 0 && async_values::valid(owned_state.public.message), "recovery clears all public failure bytes");
    var state = f::begin(tree, h, 1); check(f::pending(state), "begin pending");

    // Safe public projection rejects invalid UTF-8, oversized text and nonzero tail bytes.
    let info, good = f::safe(q::APPLICATION, 41, "database unavailable"); check(good && info.message.len == 20, "safe message");
    let bad, ok = f::safe(q::APPLICATION, 42, [0xc3, 0x28]); check(!ok, "invalid utf8 rejected");
    let badcat, catok = f::safe(q::CANCELLATION, 42, "not public"); check(!catok, "lifecycle category rejected");
    let badcode, codeok = f::safe(q::APPLICATION, -1, "negative"); check(!codeok, "negative code rejected");
    var long: u8[>..] = []; for i in 257 { long.push('x'); } let oversized, ok2 = f::safe(q::APPLICATION, 43, long); check(!ok2, "oversized message rejected");
    var tail = f::safe_empty(q::APPLICATION, 44); tail.message.bytes[tail.message.len] = 1; check(!async_values::valid(tail.message), "nonzero tail rejected");
    check(f::fail(state, tree, h, 1, q::Error { kind: q::TRANSPORT, code: 9 }, info), "first failure wins");
    let public, has = f::public(state); check(has && public.category == q::APPLICATION && async_values::view(public.message) == "database unavailable", "safe public projection");
    check(!f::fail(state, tree, h, 1, q::Error { kind: q::TRANSPORT }, info), "terminal refailure rejected");
    var forged = info; forged.message.bytes[forged.message.len] = 1; check(!f::fail(state, tree, h, 1, q::Error { kind: q::TRANSPORT }, forged), "forged tail rejected");
    check(!f::fail(state, tree, oh, 1, q::Error { kind: q::APPLICATION }, info), "foreign handle rejected");
    check(!f::fail(state, tree, h, 2, q::Error { kind: q::APPLICATION }, info), "stale attempt rejected");
    check(!f::fail(state, tree, h, 1, q::Error { kind: q::CANCELLATION }, info), "cancellation distinct from failure");
    let reset_cap, has_cap = f::reset_cap(state, tree); check(has_cap, "reset cap issued");
    var other_state = f::begin(tree, oh, 1); check(!f::reset_with(other_state, tree, reset_cap), "reset cap cannot cross state");
    check(f::reset_with(state, tree, reset_cap), "reset once"); check(f::pending(state) && state.attempt == 2, "reset pending");
    let retained, retained_ok = f::public(state); check(retained_ok && retained.code == 41, "old failure retained while reset pending");
    check(!f::reset_with(state, tree, reset_cap), "reset cap single use"); let pending_cap, pending_cap_ok = f::reset_cap(state, tree); check(!pending_cap_ok, "reset cap while pending rejected");
    check(f::complete(state, tree, h, 2), "retry success"); check(f::ready(state), "ready after retry");
    let no_public, none = f::public(state); check(!none, "success clears public failure");
    let ready_cap, ready_cap_ok = f::reset_cap(state, tree); check(!ready_cap_ok, "reset after recovery rejected");
    // A later attempt can fail with a new public projection and only its own generation.
    var second = f::begin(tree, oh, 1); let second_info, second_ok = f::safe(q::DECODE, 7, "bad response"); check(second_ok, "second safe");
    check(f::fail(second, tree, oh, 1, q::Error { kind: q::DECODE, origin: q::Token { owner: 99, slot: 7 } }, second_info), "second failure");
    let second_public, second_has = f::public(second); check(second_has && second_public.code == 7, "new attempt projection");
    check(f::restart(second, tree, oh), "ordinary refresh restart");
    let during_refresh, refresh_has = f::public(second); check(refresh_has && during_refresh.code == 7, "failure retained during refresh");
    check(f::fail(second, tree, oh, 2, q::Error { kind: q::APPLICATION }, info), "refailure updates attempt");
    let refreshed, refreshed_has = f::public(second); check(refreshed_has && refreshed.code == 41, "new failure replaces old projection");
    check(!f::cancel(second, tree, oh, 1), "failed state cannot cancel");
    var third = f::begin(tree, ch, 1); check(f::cancel(third, tree, ch, 1), "pending cancellation"); check(f::cancelled(third), "cancelled state");
    check(!f::fail(third, tree, ch, 1, q::Error { kind: q::APPLICATION }, info), "cancelled cannot fail");
    let fallback, default_ok = f::default_projection(q::Error { kind: q::TRANSPORT }); check(default_ok && fallback.message.len > 0, "default sanitized projection");
    let unknown, unknown_ok = f::default_projection(q::Error { kind: q::INVALID }); check(!unknown_ok, "unknown error fails closed");
    check(f::dispose(state, tree, h, 2), "dispose ready"); check(!f::current(state, tree, h, 2), "disposed rejects current");
    var remount = f::begin(tree, h, 3); check(f::complete(remount, tree, h, 3), "remount new state");
    check(!f::complete(remount, tree, ch, 3), "child handle cannot complete owner");
    c::retire(tree, h); check(!f::current(remount, tree, h, 3), "retired component rejects state");
    var exhausted = f::begin(tree, oh, q::MAX); check(!f::restart(exhausted, tree, oh), "attempt exhaustion fails closed");
    var invalid = f::begin(tree, c::Handle {}, 1); check(invalid.phase == f::PHASE_CLOSED, "invalid begin fails closed");
    print("SUMMARY B052 owned failure state");
}
