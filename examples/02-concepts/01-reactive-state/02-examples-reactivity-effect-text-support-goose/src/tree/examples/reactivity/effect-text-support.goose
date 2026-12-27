namespace text_effect_support;
import std;
var active:      bool[16] = [false; 16];
var values:      u8[16][256];
var lengths:     i64[16] = [0; 16];
var next_handle: i64     = 1;
fn subscribeLabel(value: const u8[:]) -> i64 {
    if next_handle >= active.len { return 0; }
    let handle = next_handle; next_handle += 1;
    active[handle] = true; lengths[handle] = value.len;
    for c, i in value { values[handle][i] = c; }
    print("text subscribe handle=", handle, " value=", value);
    return handle;
}
fn unsubscribeLabel(handle: i64, expected: const u8[:]) {
    if handle > 0 && handle < active.len && active[handle] {
        active[handle] = false;
        print("text unsubscribe handle=", handle, " expected=", expected, " stored=", values[handle][..lengths[handle]]);
    }
}
