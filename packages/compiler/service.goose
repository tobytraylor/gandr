// Linux resident compiler: a pristine service owns one parsed-prefix snapshot.
// Every lowering/emission request runs in a private copy-on-write child.
namespace compiler_service;
import std;
import os;
import json;
import common;
import sha256;

extern fn gandr_service_init(fd: i64) -> i64;
extern fn gandr_service_read(channel: i64, out: u8[:]) -> i64;
extern fn gandr_service_write(channel: i64, bytes: const u8[:]) -> i64;
extern fn gandr_snapshot_fork() -> i64;
extern fn gandr_snapshot_stop();
extern fn gandr_compile_fork() -> i64;
extern fn gandr_compile_wait(child: i64) -> i64;

fn is_array(node: json::Node?) -> bool { guard node else { return false; } match node.val { Arr => { return true; }, _ => { return false; }, } }

fn send(channel: i64, bytes: const u8[:]) { if gandr_service_write(channel, bytes) != 1 { exit(125); } }

// JSON buffers and borrowed argument slices live through compile() in the same
// process. No JSON reference or slice escapes a request or crosses an arena.
fn execute(raw: const u8[:]) {
    gs::filename.clear();
    var nodes: json::Node[>..] = []; var text: u8[>..] = [];
    let doc, error = json::parse(raw, nodes, text);
    if error.len > 0 || !doc || !is_array(doc) { write_stderr("gsxc: invalid service argument array\n"); exit(2); }
    var argv: const u8[:][>..] = []; var item = doc.first;
    while item {
        let value, ok = json::as_string(item);
        if !ok || argv.len >= 256 || find(value, "\x00") >= 0 { write_stderr("gsxc: invalid service argument\n"); exit(2); }
        argv.push(value); item .= item.next;
    }
    compile(argv);
}

// Prefix reuse is deliberately restricted to the ordinary filesystem-page
// profile. Other profiles still use a fresh child of the pristine service.
fn prefix(raw: const u8[:]) -> u8[>..] {
    var out: u8[>..] = []; var nodes: json::Node[>..] = []; var text: u8[>..] = [];
    let doc, error = json::parse(raw, nodes, text); if error.len > 0 || !doc || !is_array(doc) { return out; }
    var item = doc.first; var count: i64 = 0;
    while item {
        let value, ok = json::as_string(item); if !ok || count >= 256 { out.clear(); return out; }
        if count > 1 && starts_with(value, "--") {
            if value != "--include" && value != "--root" && value != "--namespace" && value != "--out" && value != "--layout" && value != "--content-routes" && value != "--source-input" && value != "--diagnostics" { out.clear(); return out; }
            item .= item.next; let argument, good = json::as_string(item); if !good { out.clear(); return out; }
            if value == "--include" && out.len == 0 { out.append(argument); }
            // Prefix errors must obey the caller's diagnostics mode too.
            if value == "--diagnostics" && argument != "text" { out.clear(); return out; }
        }
        count++; if item { item .= item.next; }
    }
    return out;
}

fn dependencies() -> u8[>..] {
    var out: u8[>..] = []; out.append("[");
    for path, i in gs::module_loaded {
        if i > 0 { out.push(','); }
        out.append("{\"path\":"); json::format_string(out, gs::view(path));
        out.append(",\"sha256\":"); json::format_string(out, gs::view(gs::module_hashes[i])); out.push('}');
    }
    out.push(']'); return out;
}
fn fresh(raw: const u8[:]) -> bool {
    var nodes: json::Node[>..] = []; var text: u8[>..] = [];
    let doc, error = json::parse(raw, nodes, text); if error.len > 0 || !doc || !is_array(doc) { return false; }
    var item = doc.first;
    while item {
        let path, ok = json::as_string(json::member(item, "path")); let hash, good = json::as_string(json::member(item, "sha256"));
        var bytes: u8[>..] = []; if !ok || !good || !read_file(path, bytes) || sha256::hex(bytes) != hash { return false; }
        item .= item.next;
    }
    return true;
}
fn snapshot(path: const u8[:]) {
    if path.len > 0 { gs::module_load(gs::store(path)); }
    // Ordinary Goose imports can depend on summary/package environment beyond
    // the GSX closure. Compile correctly, but do not retain that snapshot yet.
    var cacheable = path.len > 0;
    for edge in gs::module_imports { if edge.ordinary { cacheable = false; } }
    let deps = dependencies(); send(1, str(if cacheable { "1" } else { "0" }, deps));
    var buffer: u8[1048576] = [0; 1048576];
    loop {
        let size = gandr_service_read(1, buffer); if size < 0 { exit(0); }
        let child = gandr_compile_fork();
        if child == 0 { execute(buffer[..size]); exit(0); }
        send(1, str(gandr_compile_wait(child)));
    }
}
fn run(fd: i64) {
    if gandr_service_init(fd) != 1 { write_stderr("gsxc: resident compilation requires a single-threaded Linux process and a private stream socket\n"); exit(2); }
    var executable: u8[>..] = []; if !read_file("/proc/self/exe", executable) { exit(125); }
    let identity = sha256::hex(executable); executable.clear();
    var retained: u8[>..]     = []; var deps: u8[>..] = []; var requests: i64 = 0; var parses: i64 = 0;
    var buffer:   u8[1048576] = [0; 1048576]; var response: u8[1048576] = [0; 1048576];
    loop {
        let size = gandr_service_read(0, buffer); if size < 0 { break; }
        let raw = buffer[..size]; let selected = prefix(raw);
        let reused = selected.len > 0 && retained == selected && fresh(deps);
        if !reused {
            gandr_snapshot_stop(); retained.clear(); deps.clear();
            let child = gandr_snapshot_fork();
            if child == 0 { snapshot(selected); exit(0); }
            let ready = if child > 0 { gandr_service_read(1, response) } else { -1 };
            if ready < 2 { gandr_snapshot_stop(); send(0, str("{\"status\":1,\"prefixReused\":false,\"compilerSha256\":\"", identity, "\"}")); continue; }
            if response[0] == '1' { retained.append(selected); }
            deps.append(response[1..ready]); if selected.len > 0 { parses++; }
        }
        send(1, raw); let size_out = gandr_service_read(1, response);
        var status: i64 = 125;
        if size_out > 0 { let code, ok = parse_int(response[..size_out]); if ok { status = code; } }
        if !fresh(deps) { status = 1; retained.clear(); }
        requests++;
        send(0, str("{\"status\":", status, ",\"prefixReused\":", reused, ",\"requests\":", requests, ",\"prefixParses\":", parses, ",\"compilerSha256\":\"", identity, "\"}"));
        if retained.len == 0 || size_out < 0 { gandr_snapshot_stop(); }
    }
    gandr_snapshot_stop();
}
