namespace http;
import std;
var reads: i32 = 0; var closes: i32 = 0; var close_result: bool = true;
fn response_body() -> i64 { return 91; }
fn read(body: i64) -> i64 { assert(body == 91); reads++; return 42; }
fn close(body: i64) -> bool { assert(body == 91); closes++; return close_result; }
