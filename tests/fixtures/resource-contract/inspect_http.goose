namespace inspect_http;
import std;
var inspected: i32 = 0; var reads: i32 = 0; var closes: i32 = 0; var trace: i32 = 0; var close_result: bool = true;
fn response_body() -> i64 { return 91; }
fn response_a() -> i64 { return 91; }
fn response_b() -> i64 { return 92; }
fn length(body: i64) -> i64 { assert(body == 91 || body == 92); inspected++; trace = trace * 10 + 1; return 7; }
fn valid(body: i64) -> bool { assert(body == 91); inspected++; trace = trace * 10 + 1; return true; }
fn valid_false(body: i64) -> bool { assert(body == 91); inspected++; trace = trace * 10 + 1; return false; }
fn read(body: i64) -> i64 { assert(body == 91); reads++; trace = trace * 10 + 2; return 42; }
fn read_a(body: i64) -> i64 { assert(body == 91); reads++; trace = trace * 10 + 2; return 42; }
fn read_b(body: i64) -> i64 { assert(body == 92); reads++; trace = trace * 10 + 2; return 43; }
fn close(body: i64) -> bool { assert(body == 91); closes++; trace = trace * 10 + 3; return close_result; }
fn close_a(body: i64) -> bool { assert(body == 91); closes++; trace = trace * 10 + 3; return close_result; }
fn close_b(body: i64) -> bool { assert(body == 92); closes++; trace = trace * 10 + 3; return close_result; }
