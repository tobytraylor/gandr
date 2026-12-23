namespace shared;
import std;
var closes: i64 = 0;
fn first() -> i64 { return 101; }
fn second() -> i64 { return 202; }
fn lifecycle() -> i64 { return 303; }
fn lifecycle(handle: i64) -> i64 {
    if handle == 303 { return 33; }
    assert(false); return 0;
}
fn cross() -> i64 { return 101; }
fn cross(handle: i64) -> i64 {
    if handle == 101 { return 44; }
    assert(false); return 0;
}
fn read(handle: i64) -> i64 {
    if handle == 101 { return 11; }
    if handle == 202 { return 22; }
    assert(false); return 0;
}
fn close(handle: i64) -> bool {
    assert(handle == 101 || handle == 202); closes++; return true;
}
