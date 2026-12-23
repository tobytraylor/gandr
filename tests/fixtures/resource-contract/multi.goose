namespace multi;
import std;
var order: u8[>..] = []; var closes: i64 = 0;
fn first() -> i64 { return 1; }
fn second() -> i64 { return 2; }
fn read_first(body: i64) -> i64 { assert(body == 1); return 11; }
fn read_second(body: i64) -> i64 { assert(body == 2); return 22; }
fn close_first(body: i64) -> bool { assert(body == 1); assert(closes == 1); closes++; order.append("1"); return false; }
fn close_second(body: i64) -> bool { assert(body == 2); closes++; order.append("2"); return true; }
