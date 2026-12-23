namespace http;
import helper from "./helper";
fn open() -> i64 { return 1; }
fn read(value: i64) -> i64 { return helper::value(); }
fn close(value: i64) -> bool { return true; }
