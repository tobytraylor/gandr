namespace row_async_support;
import std;
import async_tasks;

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

fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = [];
    format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
