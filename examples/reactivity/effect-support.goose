namespace effect_support;
import std;

// Small real Goose-owned resource table used by the effect lifecycle proof.
// The handle is opaque to GSX and remains outside resumable component State.
var active:            bool[64] = [false; 64];
var values:            i64[64]  = [0; 64];
var next_handle:       i64      = 1;
var subscribe_count:   i64      = 0;
var unsubscribe_count: i64      = 0;

fn subscribe(value: i64) -> i64 {
    if next_handle >= active.len { return 0; }
    let handle = next_handle; next_handle += 1;
    active[handle] = true; values[handle] = value; subscribe_count += 1;
    print("effect subscribe handle=", handle, " value=", value);
    return handle;
}

fn unsubscribe(handle: i64) {
    if handle > 0 && handle < active.len && active[handle] {
        active[handle] = false; unsubscribe_count += 1; print("effect unsubscribe handle=", handle);
    }
}
