// Canonical pointer-free owned UTF-8 value, shared by async and generated scalar models.
namespace owned_text;
import std;
import .third_party.goose_text.text;
namespace gandr_utf8 = text;
const TEXT_BYTES: i64 = 256;
struct Text { len: i64 = 0, bytes: u8[256] = [0; 256] }
fn utf8(bytes: const u8[:]) -> bool { return gandr_utf8::valid_utf8(bytes); }
fn valid(t: const Text&) -> bool {
    if t.len < 0 || t.len > TEXT_BYTES || !utf8(t.bytes[..t.len]) { return false; }
    for i in TEXT_BYTES - t.len { if t.bytes[t.len + i] != 0 { return false; } }
    return true;
}
fn text(bytes: const u8[:]) -> Text {
    assert(bytes.len <= TEXT_BYTES && utf8(bytes)); var t = Text {}; t.len = bytes.len;
    for c, i in bytes { t.bytes[i] = c; } return t;
}
fn view(t: const Text&) -> const u8[:] { assert(valid(t)); return t.bytes[..t.len]; }
fn same(a: const Text&, b: const Text&) -> bool {
    if !valid(a) || !valid(b) || a.len != b.len { return false; }
    return view(a) == view(b);
}
// HTML cannot represent U+0000. Use the same display substitution as its parser.
fn display(out: u8[>..]&, t: const Text&) {
    for c in view(t) { if c == 0 { out.append("�"); } else { out.push(c); } }
}
