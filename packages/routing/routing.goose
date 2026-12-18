// Request-target normalization only. It never maps a URL to a filesystem path.
namespace routing;
import std;
fn hex(c: u8) -> i64 {
    if c >= '0' && c <= '9' { return c - '0'; }
    if c >= 'a' && c <= 'f' { return c - 'a' + 10; }
    if c >= 'A' && c <= 'F' { return c - 'A' + 10; }
    return -1;
}
fn segment_char(c: u8) -> bool {
    (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.'
}
fn path(out: u8[>..]&, target: const u8[:]) -> bool {
    out.clear();
    if target.len == 0 || target[0] != '/' { return false; }
    var i: i64 = 0;
    while i < target.len && target[i] != '?' {
        var c = target[i]; i++;
        if c == '%' {
            if i + 1 >= target.len { return false; }
            let a = hex(target[i]); let b = hex(target[i + 1]);
            if a < 0 || b < 0 { return false; }
            c = (a * 16 + b) as u8; i += 2;
            if !segment_char(c) { return false; }
        }
        if c != '/' && !segment_char(c) { return false; }
        if c == '/' && out.len > 0 && out[out.len - 1] == '/' { return false; }
        out.push(c);
        if out.len > 2048 { return false; }
    }
    if out.len > 1 && out[out.len - 1] == '/' { out.resize(out.len - 1); }
    if out.len == 1 { return true; }
    var start: i64 = 1;
    for j in out.len {
        if j > 0 && out[j] == '/' {
            let part = out[start..j];
            if part.len == 0 || part == "." || part == ".." { return false; }
            start = j + 1;
        }
    }
    let part = out[start..]; return part.len > 0 && part != "." && part != "..";
}
