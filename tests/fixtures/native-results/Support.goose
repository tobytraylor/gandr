namespace native_result_support;
import async_tasks;
fn request(name: const u8[:], id: i64) -> async_tasks::Request { return async_tasks::request(16, "", id); }
fn start(id: i64, tag: i32, port: i32, request: async_tasks::Request) -> bool { return request.operation == 16; }
fn cancel(id: i64, tag: i32) -> bool { return true; }
