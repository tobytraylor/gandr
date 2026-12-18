// This transfer schema deliberately contains only fixed-width integers and
// fixed arrays. No native pointers, slices, growable-owner controls, or bools.
// The same declaration is compiled independently by the native and Wasm tools.
namespace resume_state;
import std;

const MAGIC:   u32 = 0x47525331;
const VERSION: u32 = 1;
const MAX_ITEMS = 16;
const LABEL_BYTES = 64;

struct Item {
    id:        u32    = 0,
    quantity:  i64    = 0,
    label_len: u32    = 0,
    label:     u8[64] = [0; 64],
}

struct Snapshot {
    magic:             u32      = MAGIC,
    version:           u32      = VERSION,
    count:             i64      = 0,
    item_count:        u32      = 0,
    server_seed_calls: u32      = 0,
    items:             Item[16] = [Item {}; 16],
}

var seed_count: i32 = 0;
fn seed_calls() -> i32 { seed_count }

fn set_item(item: Item&, id: u32, quantity: i64, label: const u8[:]) {
    assert(label.len <= LABEL_BYTES);
    item.id = id;
    item.quantity = quantity;
    item.label_len = label.len as u32;
    copy_from(item.label[..label.len], label);
}

fn initial() -> Snapshot {
    seed_count++;
    var s = Snapshot {};
    s.count = 41;
    s.item_count = 3;
    s.server_seed_calls = seed_count as u32;
    set_item(s.items[0], 101, 2, "Coffee & tea");
    set_item(s.items[1], 102, 5, "Café <special>");
    set_item(s.items[2], 103, 1, "Goose 🪿");
    return s;
}

fn valid(s: const Snapshot&) -> bool {
    if s.magic != MAGIC || s.version != VERSION || s.item_count > MAX_ITEMS { return false; }
    if s.server_seed_calls == 0 { return false; }
    for i in s.item_count {
        let item: const Item& = s.items[i];
        if item.id == 0 || item.label_len > LABEL_BYTES { return false; }
        for j in i { if s.items[j].id == item.id { return false; } }
    }
    return true;
}
