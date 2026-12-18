// Ordinary Goose runtime conformance; shared by native sanitizers and Wasm.
import std;
import collections_runtime;
namespace q = gx_collection;
var checks: i64 = 0;
fn checked(name: const u8[:]) { checks++; print("PASS ", name); }
fn main() {
    var plan = q::Plan {};
    var keys: i64[>..] = [];
    assert(q::valid_keys(plan, keys));
    keys.append([0, -4, 99]); assert(q::valid_keys(plan, keys));
    q::reconcile(plan, keys);
    for key in keys { let slot = q::find_slot(plan, key); assert(slot >= 0 && plan.slots[slot].key == key); }
    checked("empty, zero and negative keys remain valid");

    // Force a validation probe chain across the end of a 128-bucket window.
    keys.clear(); var candidate: i64 = 0;
    while keys.len < 64 { if (hash(candidate) & 127) == 127 { keys.push(candidate); } candidate++; }
    assert(q::valid_keys(plan, keys)); q::reconcile(plan, keys);
    var slots: i64[>..] = [];
    for key in keys { slots.push(q::find_slot(plan, key)); }
    checked("colliding validation keys wrap without losing identities");

    var bad: i64[>..] = []; bad.append(keys); bad[63] = bad[0];
    assert(!q::valid_keys(plan, bad));
    for key, i in keys { assert(q::find_slot(plan, key) == slots[i]); }
    assert(q::valid_keys(plan, keys));
    checked("duplicate rejection leaves the committed index intact");

    let generation = plan.generation;
    for i in 64 { swap(keys[i], keys[(i * 17 + 5) % 64]); }
    q::reconcile(plan, keys); assert(plan.generation == generation);
    for slot in slots { assert(q::find_slot(plan, plan.slots[slot].key) == slot); }
    assert(q::same_keys(plan, keys));
    checked("pure reorder reuses the index and retains slot generations");

    var expanded: i64[>..] = [];
    for i in q::CAPACITY { expanded.push(i + 100000); }
    assert(q::valid_keys(plan, expanded));
    expanded.push(-123); assert(!q::valid_keys(plan, expanded)); expanded.resize(q::CAPACITY);
    expanded[q::CAPACITY - 1] = expanded[0]; assert(!q::valid_keys(plan, expanded));
    expanded[q::CAPACITY - 1] = q::CAPACITY - 1 + 100000;
    assert(q::valid_keys(plan, expanded));
    checked("maximum capacity and late duplicates respect the validation bound");

    for i in 100 {
        assert(q::valid_keys(plan, keys));
        let short = [0, -4]; assert(q::valid_keys(plan, short));
        assert(q::valid_keys(plan, expanded));
        assert(!q::valid_keys(plan, [7, 7]));
        for slot in slots { assert(q::find_slot(plan, plan.slots[slot].key) == slot); }
    }
    checked("validation windows expand and shrink without stale indices");

    let removed = keys[63]; let old_generation = plan.generation;
    keys.resize(32); q::reconcile(plan, keys); assert(q::find_slot(plan, removed) < 0);
    for i in 32 { keys.push(200000 + i); }
    q::reconcile(plan, keys);
    for i in 32 { let slot = q::find_slot(plan, 200000 + i); assert(slot >= 0 && plan.slots[slot].generation > old_generation); }
    for key in keys { let slot = q::find_slot(plan, key); assert(slot >= 0 && plan.slots[slot].active && plan.slots[slot].key == key); }
    checked("removal and reused slots rebuild current identities");

    keys.clear(); q::reconcile(plan, keys); assert(plan.order.len == 0 && q::find_slot(plan, 200000) < 0);
    keys.append([0, -4, 99]); q::reconcile(plan, keys);
    assert(plan.generation > old_generation);
    checked("clear and repopulation preserve monotonic generations");
    var text_a = q::text("日本語"); var text_b = text_a;
    text_b.bytes[255] = 255; assert(q::same_text(text_a, text_b));
    text_b.len--; assert(!q::same_text(text_a, text_b));
    let bytes: u8[256] = ['x'; 256]; text_a = q::text(bytes); text_b = text_a;
    assert(q::same_text(text_a, text_b)); text_b.bytes[255] = 'y'; assert(!q::same_text(text_a, text_b));
    let empty = q::text(""); assert(q::same_text(empty, empty));
    checked("semantic UTF-8 equality ignores slack and detects a changed last byte");
    print(checks);
}
