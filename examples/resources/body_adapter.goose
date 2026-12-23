// In-memory adapter used to demonstrate a consuming operation.
namespace body_adapter;
import std;
var opened: bool = false;
fn open() -> i64 { assert(!opened); opened = true; return 1; }
fn is_open(handle: i64) -> bool { assert(handle == 1); return opened; }
fn read(handle: i64) -> i64 {
    assert(opened && handle == 1);
    opened = false;
    return 42;
}
fn close(handle: i64) -> bool {
    assert(opened && handle == 1);
    opened = false;
    return true;
}
