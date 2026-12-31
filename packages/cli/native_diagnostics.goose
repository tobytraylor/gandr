// Narrow provenance bridge for native Goose checks.  Only a project-owned
// .goose file named by the compiler is eligible; generated wrappers and SDK
// failures continue through the existing unlocated CLI diagnostic.
import std;
import json;
import common from "../compiler";
namespace native_diagnostics;

fn trusted_path(root: const u8[:], path: const u8[:]) -> bool {
    if path.len == 0 || !starts_with(path, str(root, "/")) || !ends_with(path, ".goose") { return false; }
    let relative = path[root.len + 1..];
    return relative.len > 0 && !starts_with(relative, "build/") && find(relative, "/../") < 0 && !starts_with(relative, "../") && relative != "..";
}

fn line_position(source: const u8[:], line: i64) -> i64 {
    if line < 1 { return -1; }
    var current: i64 = 1; var position: i64 = 0;
    while position < source.len && current < line { if source[position] == '\n' { current++; } position++; }
    return if current == line { position } else { -1 };
}

fn parse_text(bytes: const u8[:], root: const u8[:], prefix: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    if bytes.len == 0 { return out; }
    let first_end = find(bytes, "\n"); if first_end <= 0 { return out; }
    let header = bytes[..first_end];
    var start: i64 = 0;
    let envelope = "filesystem-site command failed (status ";
    if starts_with(header, envelope) {
        let close = find(header, "): "); if close < 0 { return out; }
        let status_text = header[envelope.len..close]; let status, status_valid = parse_int(status_text);
        if !status_valid || status < 0 { return out; }
        start = close + 3;
    }
    if start >= header.len || header[start] != '/' { return out; }
    let first_colon = find(header[start..], ":"); if first_colon <= 0 { return out; }
    let path = header[start..start + first_colon]; if !trusted_path(root, path) { return out; }
    let line_start = start + first_colon + 1; let line_end = find(header[line_start..], ":"); if line_end <= 0 { return out; }
    let line_text = header[line_start..line_start + line_end]; let line, valid = parse_int(line_text); if !valid || line < 1 { return out; }
    let error_text = header[line_start + line_end + 1..]; if !starts_with(error_text, " error: ") { return out; }
    var source: u8[>..] = []; if !read_file(path, source) { return out; }
    let position = line_position(source, line); if position < 0 { return out; }
    let message = error_text[8..];
    var full_message: u8[>..] = []; full_message.append(prefix); full_message.append(message);
    out = gs::diagnostic_json_record(full_message, "", path, source, position, "native Goose output identifies the source line but does not provide a token column");
    out.push('\n'); return out;
}

// Convert an existing unlocated format-1 record only when its message contains
// the same trusted native source envelope. Already-located records are left to
// the caller unchanged.
fn from_text(bytes: const u8[:], root: const u8[:], prefix: const u8[:]) -> u8[>..] {
    if bytes.len > 0 && bytes[0] == '{' {
        var nodes: json::Node[>..] = []; var scratch: u8[>..] = [];
        let doc, error = json::parse(bytes, nodes, scratch); if error.len > 0 { return []; }
        let version, version_ok = json::as_i64(json::member(doc, "format"));
        let severity, severity_ok = json::as_string(json::member(doc, "severity"));
        if !version_ok || version != 1 || !severity_ok || severity != "error" { return []; }
        let location = json::member(doc, "location");
        if location { match location.val { Null => {}, _ => { return []; } } }
        let message, valid = json::as_string(json::member(doc, "message"));
        if !valid { return []; }
        return parse_text(message, root, prefix);
    }
    return parse_text(bytes, root, prefix);
}

fn record(log: const u8[:], root: const u8[:], prefix: const u8[:]) -> u8[>..] {
    var out:   u8[>..] = [];
    var bytes: u8[>..] = []; if read_file(log, 0, 16385, bytes) < 0 || bytes.len == 0 { return out; }
    return from_text(bytes, root, prefix);
}
