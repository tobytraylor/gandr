// Application policy and versioned browser persistence stay in ordinary Goose.
import std;
import os;
import collections_runtime;

extern fn host_storage_load(key: const u8[:], out: u8[:]) -> i64;
extern fn host_storage_save(key: const u8[:], value: const u8[:]) -> i64;
extern fn host_input_set_id(id: const u8[:], value: const u8[:]) -> i64;

const STORAGE_KEY: const u8[:] = "gandr.todo.v1";
const MAX_BYTES:   i64         = 8192;
const MAX_TITLE:   i64         = 256;
const MAX_TASKS:   i64         = 200;
const MAX_ID:      i64         = 1000000000;
var next_id: i64 = 1;

fn valid_title(title: const gx_collection::String&) -> bool {
    if title.len == 0 || title.len > MAX_TITLE { return false; }
    var content = false;
    for c in title.bytes[..title.len] {
        if c == '\n' || c == '\r' { return false; }
        if c > 32 { content = true; }
    }
    return content;
}

fn loadTasks() -> Todo[>..] {
    var result: Todo[>..] = [];
    var bytes:  u8[8192]  = [0; 8192];
    let length = host_storage_load(STORAGE_KEY, bytes);
    if length <= 0 || length > MAX_BYTES { return result; }
    var start: i64 = 0; var maximum: i64 = 0;
    while start < length {
        var end = start; while end < length && bytes[end] != '\n' { end++; }
        let line = bytes[start..end]; var first: i64 = -1; var second: i64 = -1;
        for c, i in line { if c == '|' && first < 0 { first = i; } else if c == '|' && second < 0 { second = i; } }
        if first <= 0 || second <= first { return []; }
        let id, id_ok = parse_int(line[..first]); let done, done_ok = parse_int(line[first + 1..second]);
        let raw_title = line[second + 1..];
        if raw_title.len > MAX_TITLE || !id_ok || !done_ok || id <= 0 || id > MAX_ID || (done != 0 && done != 1) { return []; }
        let title = gx_collection::text(raw_title);
        if !valid_title(title) { return []; }
        for prior in result { if prior.id == id { return []; } }
        result.push(Todo { id: id, title: title, done: done == 1 });
        if result.len > MAX_TASKS { return []; }
        if id > maximum { maximum = id; }
        start = if end < length { end + 1 } else { length };
    }
    next_id = maximum + 1;
    return result;
}

fn serialize(tasks: const Todo[:], output: u8[>..]&) -> bool {
    if tasks.len > MAX_TASKS { return false; }
    for task in tasks {
        if !valid_title(task.title) { return false; }
        format(output, task.id, "|", if task.done { 1 } else { 0 }, "|", task.title.bytes[..task.title.len], "\n");
        if output.len > MAX_BYTES { return false; }
    }
    return true;
}
fn saveTasks(tasks: const Todo[:]) {
    var output: u8[>..] = [];
    if !serialize(tasks, output) { print("Todo data exceeds its persistence limit"); return; }
    if host_storage_save(STORAGE_KEY, output) <= 0 { print("Browser storage is unavailable; tasks remain in this tab"); }
}

fn appendTask(draft: Todo[>..]&, title: gx_collection::String) {
    if !valid_title(title) || draft.len >= MAX_TASKS || next_id > MAX_ID { return; }
    var output:   u8[>..] = []; if !serialize(draft, output) { return; }
    var addition: u8[>..] = []; format(addition, next_id, "|0|", title.bytes[..title.len], "\n");
    if output.len + addition.len > MAX_BYTES { return; }
    draft.push(Todo { id: next_id, title: title, done: false }); next_id++;
    host_input_set_id("new-title", "");
}
fn setTaskTitle(draft: Todo[>..]&, id: i64, title: gx_collection::String) {
    if !valid_title(title) { return; }
    var output: u8[>..] = []; if !serialize(draft, output) { return; }
    for &task in draft {
        if task.id == id {
            if output.len - task.title.len + title.len > MAX_BYTES { return; }
            task.title = title; return;
        }
    }
}
fn toggleTask(draft: Todo[>..]&, id: i64) { for &task in draft { if task.id == id { task.done = !task.done; return; } } }
fn removeTask(draft: Todo[>..]&, id: i64) {
    var found: i64 = -1; for task, i in draft { if task.id == id { found = i; break; } }
    if found < 0 { return; }
    for i in draft.len - found - 1 { draft[found + i] = draft[found + i + 1]; }
    draft.resize(draft.len - 1);
}
fn clearCompleted(draft: Todo[>..]&) {
    var i: i64 = draft.len - 1;
    while i >= 0 { if draft[i].done { removeTask(draft, draft[i].id); } i--; }
}
