// Runtime-sized keyed client collections. No application/table knowledge lives here.
namespace gx_collection;
import std;

const CAPACITY:      i64 = 20000;
const TEXT_CAPACITY: i64 = 256;
// Bound each DOM insertion fragment independently of the collection's size.
const INSERT_BATCH_SIZE: i64 = 128;
struct String { len: i64 = 0, bytes: u8[256] = [0; 256] }
// Compare logical UTF-8 contents, never fixed-capacity slack/padding.
fn same_text(a: const String&, b: const String&) -> bool {
    return a.len == b.len && a.bytes[..a.len] == b.bytes[..b.len];
}
fn text(value: const u8[:]) -> String {
    assert(value.len <= TEXT_CAPACITY);
    var result = String {}; result.len = value.len;
    for c, i in value { result.bytes[i] = c; }
    return result;
}
fn concat(value: const String&, suffix: const u8[:]) -> String {
    assert(value.len + suffix.len <= TEXT_CAPACITY);
    var result = value;
    for c, i in suffix { result.bytes[value.len + i] = c; }
    result.len += suffix.len; return result;
}
fn escaped(out: u8[>..]&, value: const u8[:]) {
    for c in value {
        if c == '&' { out.append("&amp;"); }
        else if c == '<' { out.append("&lt;"); }
        else if c == '>' { out.append("&gt;"); }
        else if c == '"' { out.append("&quot;"); }
        else if c == 39 { out.append("&#39;"); }
        else { out.push(c); }
    }
}
fn append_value(out: u8[>..]&, value: const String&) { escaped(out, value.bytes[..value.len]); }
fn append_value(out: u8[>..]&, value: const u8[:]) { escaped(out, value); }
fn append_value(out: u8[>..]&, value: i64) { format(out, value); }
fn append_value(out: u8[>..]&, value: bool) { format(out, value); }
fn raw_value(out: u8[>..]&, value: const String&) { out.append(value.bytes[..value.len]); }
fn raw_value(out: u8[>..]&, value: const u8[:]) { out.append(value); }
fn raw_value(out: u8[>..]&, value: i64) { format(out, value); }
fn raw_value(out: u8[>..]&, value: bool) { format(out, value); }

extern fn host_collection_remove(slot: i32, generation: i64);
extern fn host_collection_remove_many(packet: const u8[:]);
extern fn host_collection_clear(generation: i64, count: i32);
// Version 2 insertion packet: u32 count, then u32 slot + i64 generation and
// one u32 byte length + raw UTF-8 value per compiled binding. Little endian.
fn packet_number(out: u8[>..]&, value: i64, width: i64) {
    assert(value >= 0);
    for i in width { out.push(((value >> (i * 8)) & 255) as u8); }
}
fn packet_value(out: u8[>..]&, value: const u8[:]) { packet_number(out, value.len, 4); out.append(value); }
fn packet_value(out: u8[>..]&, value: const String&) { packet_value(out, value.bytes[..value.len]); }
fn packet_value(out: u8[>..]&, value: bool) { packet_value(out, if value { "true" } else { "false" }); }
fn packet_value(out: u8[>..]&, value: i64) { var text: u8[>..] = []; format(text, value); packet_value(out, text); }
extern fn host_collection_template(html: const u8[:], bindings: const u8[:]);
extern fn host_collection_clone(before: i32, packet: const u8[:]);
extern fn host_collection_place(slot: i32, generation: i64, before: i32);
// Static target/type/attribute metadata is registered once with the template.
extern fn host_collection_binding(slot: i32, binding: i32, value: const u8[:]);
extern fn host_collection_mount(html: const u8[:]);
extern fn host_schedule_flush();

struct Slot { key: i64 = 0, generation: i64 = 0, active: bool = false, fresh: bool = false, keep: bool = false, position: i64 = -1 }
root struct Plan {
    slots: Slot[>..] = [], order: i64[>..] = [],
    // Both tables store slot/input indices + 1; CAPACITY fits in i32.
    hash_keys:  i32[65536] = [0; 65536], hash_values: i32[65536] = [0; 65536],
    generation: i64        = 0,
}
fn bucket(plan: const Plan&, key: i64) -> i64 {
    var at = (hash(key) & 65535) as i64;
    while plan.hash_values[at] != 0 && plan.slots[plan.hash_values[at] - 1].key != key { at = (at + 1) & 65535; }
    return at;
}
fn valid_keys(plan: Plan&, keys: const i64[:]) -> bool {
    if keys.len > CAPACITY { return false; }
    // Validation has separate scratch storage: rejected/pending drafts must not
    // corrupt the committed key index used by scalar-only binding updates.
    // Use at most 50% occupancy and clear only this validation's working set.
    // A later expansion clears its whole prefix too, including old buckets.
    var mask: i64 = 15;
    while mask + 1 < keys.len * 2 { mask = mask * 2 + 1; }
    for &value in plan.hash_keys[..mask + 1] { value = 0; }
    for key, i in keys {
        var at = (hash(key) & (mask as u64)) as i64;
        while plan.hash_keys[at] != 0 {
            if keys[plan.hash_keys[at] - 1] == key { return false; }
            at = (at + 1) & mask;
        }
        plan.hash_keys[at] = (i + 1) as i32;
    }
    return true;
}
fn find_slot(plan: const Plan&, key: i64) -> i64 { plan.hash_values[bucket(plan, key)] - 1 }
fn same_keys(plan: const Plan&, keys: const i64[:]) -> bool {
    if keys.len != plan.order.len { return false; }
    for key, i in keys { if plan.slots[plan.order[i]].key != key { return false; } }
    return true;
}
// Calculate identity and a longest increasing subsequence before touching the DOM.
// Keeping the LIS avoids moving unaffected rows during swaps/reorders.
fn reconcile(plan: Plan&, keys: const i64[:]) {
    assert(valid_keys(plan, keys));
    // The committed index survives draft validation and is already current.
    // Resolve all keys before any slots are removed/reused below.
    for slot, i in plan.order {
        plan.slots[slot].position = i; plan.slots[slot].fresh = false; plan.slots[slot].keep = false;
    }
    var next:           i64[>..] = []; var retained: bool[>..] = []; retained.resize(plan.slots.len, false);
    var retained_count: i64      = 0;
    for key in keys {
        let at = bucket(plan, key); let slot = plan.hash_values[at] - 1;
        next.push(slot); if slot >= 0 { retained[slot] = true; retained_count++; }
    }
    let removed_count = plan.order.len - retained_count;
    if removed_count > 1 {
        if removed_count == plan.order.len { host_collection_clear(plan.generation, removed_count as i32); }
        else {
            var packet: u8[>..] = []; packet_number(packet, removed_count, 4);
            // DOM order permits contiguous removals without crossing retained
            // items. The packet is bounded by CAPACITY * 12 + 4 bytes.
            for slot in plan.order {
                if !retained[slot] { packet_number(packet, slot, 4); packet_number(packet, plan.slots[slot].generation, 8); }
            }
            host_collection_remove_many(packet);
        }
    }
    var free: i64[>..] = [];
    for &slot, i in plan.slots {
        if !retained[i] {
            if slot.active && removed_count == 1 { host_collection_remove(i as i32, slot.generation); }
            slot.active = false; free.push(i);
        }
    }
    for &slot, i in next {
        if slot >= 0 { continue; }
        if free.len > 0 { slot = free[free.len - 1]; free.resize(free.len - 1); }
        else { slot = plan.slots.len; assert(slot < CAPACITY); plan.slots.push(Slot {}); }
        assert(plan.generation < 9223372036854775806); plan.generation++;
        plan.slots[slot] = Slot { key: keys[i], generation: plan.generation, active: true, fresh: true };
    }
    var tails: i64[>..] = []; var previous: i64[>..] = []; previous.resize(next.len, -1);
    for slot, i in next {
        previous[i] = -1;
        if plan.slots[slot].fresh { continue; }
        let position = plan.slots[slot].position;
        var low: i64 = 0; var high = tails.len;
        while low < high {
            let mid = (low + high) / 2;
            if plan.slots[next[tails[mid]]].position < position { low = mid + 1; } else { high = mid; }
        }
        if low > 0 { previous[i] = tails[low - 1]; }
        if low == tails.len { tails.push(i); } else { tails[low] = i; }
    }
    if tails.len > 0 {
        var index = tails[tails.len - 1];
        while index >= 0 { plan.slots[next[index]].keep = true; index = previous[index]; }
    }
    plan.order.clear(); plan.order.append(next);
    // Reordering retains exactly the committed key->slot mapping. Only
    // membership changes need to replace it; avoid another hash pass for swaps.
    if removed_count != 0 || retained_count != keys.len {
        plan.hash_values = [0; 65536];
        for slot in plan.order { plan.hash_values[bucket(plan, plan.slots[slot].key)] = (slot + 1) as i32; }
    }
}
