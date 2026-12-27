namespace auth_reads_support;
import std;
import async_tasks;
import auth_http from "../../extensions/auth/http";
fn context_user_id(id: i64) -> i64 { return auth_http::user_id(id); }
fn context_authenticated(id: i64) -> bool { return context_user_id(id) > 0; }
fn context_valid(id: i64, port: i32) -> bool { return auth_http::context_valid(id, port); }
fn request(name: const u8[:], value: i64) -> async_tasks::Request {
    assert(name == "pause");
    var path: u8[>..] = []; format(path, "/compiled-async/input/", value);
    return async_tasks::request(1, path, value);
}
