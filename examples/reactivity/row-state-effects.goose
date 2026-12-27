// Synchronous subscription lifetime trace; a platform adapter can own real handles.
import std;

var next_handle: i64 = 1;

fn subscribe(value: i64) -> i64 {
    assert(next_handle > 0);
    let handle = next_handle; next_handle += 1;
    print("ACQUIRE ", handle, " ", value);
    return handle;
}

fn unsubscribe(handle: i64, value: i64) {
    assert(handle > 0);
    print("RELEASE ", handle, " ", value);
}

fn setupSubscribe(value: i64) -> i64 {
    assert(next_handle > 0);
    let handle = next_handle; next_handle += 1;
    print("SETUP_ACQUIRE ", handle, " ", value);
    return handle;
}

fn setupUnsubscribe(handle: i64, value: i64) {
    assert(handle > 0);
    print("SETUP_RELEASE ", handle, " ", value);
}

fn tracePhase(value: i64) { print("PHASE ", value); }
