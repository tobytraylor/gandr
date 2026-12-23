namespace bool_false_adapter;
import std;
var closes: i64 = 0;
fn open() -> i64 { return 17; }
fn accept(handle: i64) -> bool { assert(handle == 17); return false; }
fn close(handle: i64) -> bool { assert(handle == 17); closes += 1; return true; }
