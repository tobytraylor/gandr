// Owned bounded payloads for generated async frames. Handles never escape a Program.
namespace async_values;
import std;
const TEXT_BYTES: i64 = 256; const OBJECTS: i64 = 64; const BYTES: i64 = 8192; const MEMBERS: i64 = 8;
import owned_text;
type Text = owned_text::Text;
fn utf8(bytes: const u8[:]) -> bool { owned_text::utf8(bytes) }
fn valid(t: const Text&) -> bool { owned_text::valid(t) }
fn text(bytes: const u8[:]) -> Text { owned_text::text(bytes) }
fn view(t: const Text&) -> const u8[:] { owned_text::view(t) }
fn display(out: u8[>..]&, t: const Text&) { owned_text::display(out, t); }
fn same(a: const Text&, b: const Text&) -> bool { owned_text::same(a, b) }
struct Object { typ: i32 = 0, count: i64 = 0, cells: i64[8] = [0; 8] }
struct Store { count: i64 = 0, used: i64 = 0, objects: Object[64] = [Object {}; 64], bytes: u8[8192] = [0; 8192] }
fn object(s: Store&, typ: i32, cells: const i64[:]) -> i64 {
    if s.count >= OBJECTS || cells.len > MEMBERS { return 0; }
    var obj = Object { typ: typ, count: cells.len }; for c, i in cells { obj.cells[i] = c; }
    s.objects[s.count] = obj; s.count++; return s.count;
}
fn put_text(s: Store&, bytes: const u8[:]) -> i64 {
    if bytes.len > TEXT_BYTES || !utf8(bytes) || s.used + bytes.len > BYTES || s.count >= OBJECTS { return 0; }
    let start = s.used; for c in bytes { s.bytes[s.used] = c; s.used++; }
    return object(s, 3, [start, bytes.len]);
}
fn has(s: const Store&, handle: i64, typ: i32, count: i64) -> bool {
    return handle > 0 && handle <= s.count && s.objects[handle - 1].typ == typ && s.objects[handle - 1].count == count;
}
fn valid_text_handle(s: const Store&, handle: i64) -> bool {
    if s.count < 0 || s.count > OBJECTS || s.used < 0 || s.used > BYTES || !has(s, handle, 3, 2) { return false; }
    let obj = s.objects[handle - 1]; let start = obj.cells[0]; let len = obj.cells[1];
    return start >= 0 && len >= 0 && len <= TEXT_BYTES && start <= s.used - len && utf8(s.bytes[start..start + len]);
}
fn valid_record_handle(s: const Store&, handle: i64, typ: i32, count: i64) -> bool { return s.count >= 0 && s.count <= OBJECTS && has(s, handle, typ, count); }
fn get_text(s: const Store&, handle: i64) -> Text {
    assert(has(s, handle, 3, 2)); let obj = s.objects[handle - 1]; let start = obj.cells[0]; let len = obj.cells[1];
    assert(start >= 0 && len >= 0 && len <= TEXT_BYTES && start <= s.used - len);
    return text(s.bytes[start..start + len]);
}
fn member(s: const Store&, handle: i64, typ: i32, index: i64) -> i64 {
    assert(handle > 0 && handle <= s.count); let obj = s.objects[handle - 1];
    assert(obj.typ == typ && index >= 0 && index < obj.count); return obj.cells[index];
}
// Copy-on-write field replacement. The old object is untouched if capacity or
// identity validation fails, so immutable snapshots and aliases remain valid.
fn replace_member(s: Store&, handle: i64, typ: i32, index: i64, value: i64) -> i64 {
    if s.count < 0 || s.count >= OBJECTS || handle <= 0 || handle > s.count || s.objects[handle - 1].typ != typ || index < 0 { return 0; }
    let old = s.objects[handle - 1]; if old.count > MEMBERS || index >= old.count { return 0; }
    var cells: i64[8] = [0; 8];
    for i in old.count { cells[i] = old.cells[i]; } cells[index] = value;
    return object(s, typ, cells[..old.count]);
}
// Versioned, schema-ordered result framing. No JSON parser or JavaScript codec.
struct Reader { at: i64 = 0, ok: bool = true }
fn line(r: Reader&, body: const u8[:]) -> const u8[:] {
    let start = r.at; while r.at < body.len && body[r.at] != '\n' { r.at++; }
    if r.at >= body.len { r.ok = false; return ""; }
    let end = r.at; r.at++; return body[start..end];
}
fn integer(r: Reader&, body: const u8[:]) -> i64 {
    let raw = line(r, body); let n, ok = parse_int(raw); var check: u8[>..] = []; if ok { format(check, n); }
    if !ok || raw != check { r.ok = false; } return n;
}
fn boolean(r: Reader&, body: const u8[:]) -> i64 {
    let raw = line(r, body); if raw != "true" && raw != "false" { r.ok = false; } return if raw == "true" { 1 } else { 0 };
}
fn string(r: Reader&, body: const u8[:]) -> Text {
    let start = r.at; while r.at < body.len && body[r.at] != ':' && r.at - start <= 3 { r.at++; }
    if r.at >= body.len || body[r.at] != ':' { r.ok = false; return Text {}; }
    let raw = body[start..r.at]; let len, ok = parse_int(raw); var check: u8[>..] = []; if ok { format(check, len); }
    r.at++;
    if !ok || raw != check || len < 0 || len > TEXT_BYTES || len >= body.len - r.at { r.ok = false; return Text {}; }
    let bytes = body[r.at..r.at + len]; r.at += len;
    if body[r.at] != '\n' || !utf8(bytes) { r.ok = false; return Text {}; } r.at++;
    return text(bytes);
}
fn write_string(out: u8[>..]&, t: const Text&) { let bytes = view(t); format(out, bytes.len, ":"); out.append(bytes); out.push('\n'); }
