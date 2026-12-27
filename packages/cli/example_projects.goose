// Import a prepared Learn project without executing its build entry or copying
// caches. The existing workingFiles inventory is the source-copy authority.
namespace example_projects;
import std;
import os;
import json;
import common;
import common.sha256;
import .scaffolding;

extern fn gandr_is_symlink(path: const u8[:], length: i64) -> i32;
extern fn gandr_exec(command: const u8[:], length: i64) -> i32;
struct File { path: i64, path_bytes: i64, data: i64, data_bytes: i64 }
fn append_file(files: File[>..]&, paths: u8[>..]&, payload: u8[>..]&, path: const u8[:], data: const u8[:]) {
    let file = File { path: paths.len, path_bytes: path.len, data: payload.len, data_bytes: data.len };
    paths.append(path); payload.append(data); files.push(file);
}

fn fail(message: const u8[:]) { write_stderr("gandr new: "); write_stderr(message); write_stderr("\n"); exit(1); }
fn no_links(path: const u8[:]) {
    for c, i in path { if c == '/' && i > 0 && gandr_is_symlink(path[..i], i) != 0 { fail("example paths must not contain symlinks"); } }
    if gandr_is_symlink(path, path.len) != 0 { fail("example paths must not be symlinks"); }
}
fn safe_relative(path: const u8[:]) -> bool {
    if path.len == 0 || path.len > 2048 || path[0] == '/' || path[path.len - 1] == '/' { return false; }
    var start: i64 = 0;
    for c, i in path {
        if c < 32 || c == 127 || c == '\\' { return false; }
        if c == '/' {
            let part = path[start..i];
            if part.len == 0 || part == "." || part == ".." || part == ".git" || part == "build" || part == "node_modules" || part == ".gandr-sdk" { return false; }
            start = i + 1;
        }
    }
    let part = path[start..];
    return part != "." && part != ".." && part != ".git" && part != "build" && part != "node_modules" && part != ".gandr-sdk" && path != ".learn-project.json";
}
fn bounded_file(path: const u8[:], maximum: i64) -> u8[>..] {
    no_links(path);
    if !file_exists(path) { fail(str("example file is missing or not regular: ", path)); }
    var data: u8[>..] = [];
    if read_file(path, 0, maximum + 1, data) < 0 || data.len > maximum { fail(str("cannot read bounded example file: ", path)); }
    return data;
}
fn field(node: json::Node?, name: const u8[:]) -> const u8[:] {
    let value, ok = json::as_string(json::member(node, name));
    if !ok { fail(str("invalid example metadata field: ", name)); }
    return value;
}
fn quoted(out: u8[>..]&, value: const u8[:]) { out.push('\''); for c in value { if c == '\'' { out.append("'\\''"); } else { out.push(c); } } out.push('\''); }

fn create(source: const u8[:], destination: const u8[:]) {
    if source.len == 0 || destination.len == 0 || source[0] != '/' || destination[0] != '/' { fail("the launcher must supply absolute example and destination paths"); }
    no_links(source); no_links(destination);
    if !is_dir(source) { fail("--from requires a prepared Learn example directory"); }
    if !scaffolding::empty_destination(destination) { fail("destination must be absent or empty; existing work is retained"); }
    let metadata = bounded_file(str(source, "/.learn-project.json"), 1048576);
    var nodes: json::Node[>..] = []; var scratch: u8[>..] = [];
    let document, error = json::parse(metadata, nodes, scratch);
    if error.len > 0 { fail("invalid .learn-project.json"); }
    let format_value, format_ok = json::as_i64(json::member(document, "format"));
    if !format_ok || format_value != 2 { fail("--from requires Learn project metadata format 2"); }
    let kind = field(document, "executionClass");
    if kind != "gandr-project" && kind != "native-goose" && kind != "source-only" { fail("unknown example execution class"); }
    let sdk_version = field(document, "sdkVersion");
    if sdk_version.len == 0 || sdk_version.len > 96 || sdk_version[0] < '0' || sdk_version[0] > '9' || find(sdk_version, "..") >= 0 { fail("invalid example SDK version"); }
    for c in sdk_version { if !((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '.' || c == '-') { fail("invalid example SDK version"); } }
    let inventory = json::member(document, "workingFiles");
    guard inventory else { fail("example has no workingFiles inventory"); return; }
    match inventory.val { Arr => {}, _ => { fail("example workingFiles must be an array"); } }
    var files: File[>..] = []; var paths: u8[>..] = []; var payload: u8[>..] = []; var total: i64 = 0; var have_pin = false; var have_readme = false; var have_build = false; var have_run = false;
    var entry = inventory.first;
    while entry {
        if files.len >= 512 { fail("example exceeds 512 files"); }
        let relative = field(entry, "path"); let expected_hash = field(entry, "sha256");
        let expected_bytes, bytes_ok = json::as_i64(json::member(entry, "bytes"));
        if !safe_relative(relative) { fail("unsafe path in example workingFiles"); }
        if !bytes_ok || expected_bytes < 0 || expected_bytes > 8388608 || expected_hash.len != 64 { fail("invalid example file size or hash"); }
        for previous in files {
            let previous_path = paths[previous.path..previous.path + previous.path_bytes];
            if previous_path == relative || starts_with(relative, str(previous_path, "/")) || starts_with(previous_path, str(relative, "/")) { fail("duplicate or overlapping example paths"); }
        }
        let data = bounded_file(str(source, "/", relative), expected_bytes);
        if data.len != expected_bytes || sha256::hex(data) != expected_hash { fail(str("example file differs from its prepared inventory: ", relative)); }
        total += data.len; if total > 16777216 { fail("example exceeds 16 MiB"); }
        if relative == ".gandr-version" { if data != str(sdk_version, "\n") { fail("example SDK pin differs from its metadata"); } have_pin = true; }
        if relative == "README.md" { have_readme = true; }
        if relative == "build.goose" { have_build = true; }
        if relative == "run.sh" { have_run = true; }
        append_file(files, paths, payload, relative, data);
        entry .= entry.next;
    }
    if !have_pin || !have_readme || (kind == "gandr-project" && !have_build) || (kind == "native-goose" && !have_run) { fail("example is missing its SDK pin, instructions or execution entry"); }
    // Downloaded packages add these notices outside workingFiles. Preserve
    // them when present; local prepared workcopies need not contain them.
    for name in ["LICENSE", "NOTICE"] {
        var listed = false; for file in files { if paths[file.path..file.path + file.path_bytes] == name { listed = true; } }
        let path = str(source, "/", name);
        if !listed && file_exists(path) { let data = bounded_file(path, 1048576); append_file(files, paths, payload, name, data); }
    }
    // All metadata, paths and bytes are validated before the first write.
    if !scaffolding::empty_destination(destination) { fail("destination changed while validating the example"); }
    for file in files {
        let relative = paths[file.path..file.path + file.path_bytes];
        var slash: i64 = 0; for c, i in relative { if c == '/' { slash = i; } }
        let parent = if slash > 0 { str(destination, "/", relative[..slash]) } else { str(destination) };
        no_links(parent); if !scaffolding::mkdirs(parent) { fail("cannot create example directory"); }
        let target = str(destination, "/", relative); no_links(target);
        if !write_file_atomic(target, payload[file.data..file.data + file.data_bytes]) { fail("cannot write example file"); }
    }
    if !write_file_atomic(str(destination, "/.learn-project.json"), metadata) { fail("cannot copy example provenance"); }
    if have_run {
        var command: u8[>..] = []; command.append("chmod +x -- "); quoted(command, str(destination, "/run.sh"));
        if gandr_exec(command, command.len) != 0 { fail("cannot make the native example runner executable"); }
    }
    print("Copied ", kind, " example to ", destination, " (SDK ", sdk_version, ")");
    if kind == "gandr-project" { print("Next: enter the project directory and run gandr check, gandr build or gandr dev --watch."); }
    else if kind == "native-goose" { print("Next: enter the project directory and run ./run.sh."); }
    else { print("This is a source bundle; read README.md for the required compiler profile and host."); }
}
