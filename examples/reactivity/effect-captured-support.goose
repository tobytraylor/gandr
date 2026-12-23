namespace captured_effect_support;
import std;

var active:      bool[64] = [false; 64];
var values:      i64[64]  = [0; 64];
var next_handle: i64      = 1;
var flag_active: bool[64] = [false; 64];
var flag_values: bool[64] = [false; 64];
var next_flag:   i64      = 1;

fn subscribe(value: i64) -> i64 {
    if next_handle >= active.len { return 0; }
    let handle = next_handle; next_handle += 1;
    active[handle] = true; values[handle] = value;
    print("captured subscribe handle=", handle, " value=", value);
    return handle;
}

fn unsubscribe(handle: i64, expected: i64) {
    if handle > 0 && handle < active.len && active[handle] {
        active[handle] = false;
        print("captured unsubscribe handle=", handle, " expected=", expected, " stored=", values[handle]);
    }
}

fn subscribeFlag(value: bool) -> i64 {
    if next_flag >= flag_active.len { return 0; }
    let handle = next_flag; next_flag += 1;
    flag_active[handle] = true; flag_values[handle] = value;
    print("captured subscribeFlag handle=", handle, " value=", value);
    return handle;
}

fn unsubscribeFlag(handle: i64, expected: bool) {
    if handle > 0 && handle < flag_active.len && flag_active[handle] {
        flag_active[handle] = false;
        print("captured unsubscribeFlag expected=", expected, " stored=", flag_values[handle]);
    }
}
