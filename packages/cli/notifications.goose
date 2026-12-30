// Build scheduling stays in Gandr; OS notifications come from pinned goose-watch.
namespace notifications;
import std;
import watch from "./third_party/goose_watch";
extern fn gandr_clock_us() -> i64;
extern fn gandr_process_sleep(milliseconds: i64);

var owner = watch::WatchSet { .. };
var selected:  u8[>..] = [];
var installed: u8[>..] = [];
var collecting = false;
var active = false;
var invalid = true;
var dirty = false;
var last_event:          i64 = 0;
var transient_selected:  i64 = -1;
var transient_installed: i64 = -1;

fn begin() { selected.clear(); collecting = true; transient_selected = -1; }
fn directory(path: const u8[:]) {
    if !collecting || path.len == 0 { return; }
    let entry = str(path, "\n");
    // Authored paths cannot contain newlines in the existing build discovery.
    if find(path, "\n") >= 0 { invalid = true; return; }
    var at: i64 = 0;
    while at < selected.len {
        let start = at; while at < selected.len && selected[at] != '\n' { at++; }
        if selected[start..at] == path { return; } at++;
    }
    selected.append(entry);
}
// Wake on private build requests without treating them as authored edits.
// Loss/overflow/self-removal still takes the conservative invalidation path.
fn transient_directory(path: const u8[:]) {
    if !collecting { return; } directory(path);
    var at: i64 = 0; var index: i64 = 0;
    while at < selected.len {
        let start = at; while at < selected.len && selected[at] != '\n' { at++; }
        if selected[start..at] == path { transient_selected = index; return; } at++; index++;
    }
}
fn parent(path: const u8[:]) {
    var end = path.len; while end > 0 && path[end - 1] != '/' { end--; }
    if end > 1 { directory(path[..end - 1]); }
}
fn finish() -> bool {
    collecting = false; transient_installed = transient_selected;
    if selected == installed && !invalid { return false; }
    if active { watch::close(owner); active = false; }
    installed.clear(); installed.append(selected); invalid = false;
    var mode:  u8[>..]            = []; let polling = env("GANDR_WATCH_BACKEND", mode) && mode == "poll";
    var paths: (const u8[:])[>..] = []; var at: i64 = 0;
    while at < selected.len {
        let start = at; while at < selected.len && selected[at] != '\n' { at++; }
        paths.push(selected[start..at]); at++;
    }
    if !polling && paths.len > 0 && paths.len <= watch::MAX_DIRECTORIES {
        let opened = watch::open_set(owner, paths);
        active = opened.status.error == watch::Error.None;
    }
    print("Gandr watch: detection=", if active { "notifications" } else { "polling" }, " quiet=25ms");
    // Recheck after arming: a file may have changed during directory discovery.
    dirty = true; last_event = gandr_clock_us();
    return true;
}
fn wait(milliseconds: i64) {
    if !active { gandr_process_sleep(milliseconds); return; }
    var event = watch::SetEvent { .. }; var timeout = milliseconds;
    loop {
        let status = watch::next(owner, timeout, event);
        if status.error == watch::Error.Interrupted { return; }
        if status.error != watch::Error.None || (status.ready && watch::has(event.event, watch::OVERFLOW | watch::IGNORED | watch::UNMOUNT | watch::DELETE_SELF | watch::MOVE_SELF)) {
            watch::close(owner); active = false; invalid = true;
            dirty = true; last_event = gandr_clock_us(); return;
        }
        if !status.ready { return; }
        if event.directory != transient_installed { dirty = true; last_event = gandr_clock_us(); } timeout = 0;
    }
}
fn enabled() -> bool { return active; }
fn pending() -> bool { return dirty; }
fn remaining() -> i64 {
    if !dirty { return 250; }
    let elapsed = (gandr_clock_us() - last_event) / 1000;
    return if elapsed >= 25 { 0 } else { 25 - elapsed };
}
fn checked() { dirty = false; }

// Contributor source generators can reuse this native capability over stdout.
// The compiler coordinator uses the functions above directly, without a helper.
fn serve(path: const u8[:]) {
    var data: u8[>..] = [];
    if !read_file(path, data) { write_stderr("gandr: cannot read notification directory list\n"); exit(2); }
    begin(); var at: i64 = 0;
    while at < data.len {
        let start = at; while at < data.len && data[at] != '\n' { at++; }
        let name = data[start..at]; at++;
        if name.len == 0 || name[0] != '/' { write_stderr("gandr: notification directories must be absolute\n"); exit(2); }
        directory(name);
    }
    finish(); checked();
    print(if enabled() { "ready" } else { "poll" });
    loop {
        wait(250);
        if pending() { checked(); print("changed"); }
        if !enabled() { print("rescan"); }
    }
}
