namespace string_proposal_model_support;
import std;
import async_tasks;

struct Saved { label: u8[256] = [0; 256], used: i64 = 0, count: i64 = 0, result: i64 = 0 }
var saved: Saved;

fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    assert(name == "beforePersist");
    var path: u8[>..] = [];
    format(path, "/action-text-prefix/input/", argument);
    return async_tasks::request(1, path, argument);
}

fn copy_label(value: const u8[:]) -> bool {
    if value.len == 0 || value.len > 256 { return false; }
    var i: i64 = 0;
    while i < value.len { saved.label[i] = value[i]; i++; }
    saved.used = value.len;
    return true;
}

fn persistProposal(label: const u8[:], accepted: i64) -> i64 {
    if !copy_label(label) { return -1; }
    saved.count = accepted;
    saved.result = accepted * 10;
    return saved.result;
}
