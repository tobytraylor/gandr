import std;
import resume_state;

extern fn host_copy_state(destination: resume_state::Snapshot&, size: i64) -> bool;
extern fn host_text(selector: const u8[:], text: const u8[:]);
extern fn host_append_item(id: u32, quantity: i64, label: const u8[:]);
extern fn host_state_bytes(bytes: const u8[:]);

// Final application storage: the host copies directly into this fixed object.
var state: resume_state::Snapshot[1] = [resume_state::Snapshot {}];
var resumed = false;

export fn snapshot_size() -> i64 { bytes_of(state).len }

export fn resume() -> bool {
    if resumed { return false; }
    if !host_copy_state(state[0], snapshot_size()) { return false; }
    if !resume_state::valid(state[0]) { return false; }
    resumed = true;
    // No state initializer, render function, DOM traversal, or DOM writes here.
    return true;
}

export fn increment() -> i64 {
    if !resumed { return 0; }
    if state[0].count == 9223372036854775807 { return state[0].count; }
    state[0].count++;
    var text: u8[>..] = [];
    format(text, state[0].count);
    host_text("#resume-count", text);
    return state[0].count;
}

export fn add_item() -> bool {
    if !resumed || state[0].item_count >= resume_state::MAX_ITEMS { return false; }
    let index = state[0].item_count;
    var label: u8[>..] = [];
    format(label, "Added item ", index + 1);
    // The first three fixed IDs are 101..103; additions retain that convention.
    resume_state::set_item(state[0].items[index], 101 + index, 1, label);
    state[0].item_count++;
    let item: const resume_state::Item& = state[0].items[index];
    host_append_item(item.id, item.quantity, item.label[..item.label_len]);
    return true;
}

export fn current_count() -> i64 { state[0].count }
export fn current_item_count() -> i64 { state[0].item_count as i64 }
export fn client_seed_calls() -> i32 { resume_state::seed_calls() }
export fn is_resumed() -> bool { resumed }
export fn item_id(index: i64) -> i64 {
    if !resumed || index < 0 || index >= state[0].item_count { return -1; }
    return state[0].items[index].id as i64;
}
export fn item_quantity(index: i64) -> i64 {
    if !resumed || index < 0 || index >= state[0].item_count { return -1; }
    return state[0].items[index].quantity;
}
export fn export_state() { if resumed { host_state_bytes(bytes_of(state)); } }

fn main() {}
