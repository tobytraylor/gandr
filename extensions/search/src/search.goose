// Goose-owned SEARCH1 reader/query. The index is borrowed bytes supplied by
// the caller; this library never reads files or starts a network request.
namespace search;
import std;

fn lower(c: u8) -> u8 { if c >= 'A' && c <= 'Z' { return c + 32; } return c; }
fn word(c: u8) -> bool { return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c >= 128; }
fn starts_fold(text: const u8[:], needle: const u8[:]) -> bool {
    if needle.len == 0 || text.len < needle.len { return false; }
    for i in needle.len { if lower(text[i]) != lower(needle[i]) { return false; } }
    return true;
}
fn field_score(field: const u8[:], needle: const u8[:], weight: i64) -> i64 {
    var best: i64 = 0; var start: i64 = 0; var at: i64 = 0;
    while at <= field.len {
        if at == field.len || !word(field[at]) {
            if at > start && starts_fold(field[start..at], needle) && weight > best { best = weight; }
            start = at + 1;
        }
        at++;
    }
    return best;
}
fn slice_field(line: const u8[:], wanted: i64, out: u8[>..]&) -> bool {
    var field: i64 = 0; var start: i64 = 0;
    for c, i in line { if c == '\t' { if field == wanted { out.append(line[start..i]); return true; } field++; start = i + 1; } }
    if field == wanted { out.append(line[start..]); return true; }
    return false;
}
fn number(value: const u8[:]) -> i64 { var result: i64 = 0; for c in value { if c < '0' || c > '9' { return -1; } result = result * 10 + (c - '0'); } return result; }
fn score_line(line: const u8[:], needle: const u8[:]) -> i64 {
    var field: u8[>..] = []; if !slice_field(line, 2, field) { return 0; } let title = field_score(field, needle, 100);
    field.clear(); if !slice_field(line, 3, field) { return title; } let heading = field_score(field, needle, 50);
    field.clear(); if !slice_field(line, 4, field) { return if title > heading { title } else { heading }; } let body = field_score(field, needle, 10);
    return if title > heading { if title > body { title } else { body } } else { if heading > body { heading } else { body } };
}
fn append_snippet(out: u8[>..]&, value: const u8[:]) {
    if value.len <= 160 { out.append(value); return; }
    var cut: i64 = 160;
    while cut > 0 && (value[cut] & 0xc0) == 0x80 { cut--; }
    out.append(value[..cut]);
}
// Appends tab-separated `url, title, score, headings, snippet` rows. Scores are
// rescanned in descending order, preserving manifest order for equal scores.
fn query(index: const u8[:], needle: const u8[:], limit: i64, out: u8[>..]&) -> i64 {
    if index.len < 8 || index[..7] != "SEARCH2" || needle.len == 0 || limit <= 0 { return 0; }
    var scores: i64[256] = [0; 256]; var start: i64 = 0; var at: i64 = 0; var max_id: i64 = -1;
    while at <= index.len { if at == index.len || index[at] == '\n' { let line = index[start..at]; if line.len > 5 && line[..5] == "TERM\t" { var term: u8[>..] = []; slice_field(line, 1, term); if starts_fold(term, needle) { var idf: u8[>..] = []; slice_field(line, 2, idf); let id = number(idf); var wf: u8[>..] = []; slice_field(line, 3, wf); let weight = number(wf); if id >= 0 && id < 256 && weight > scores[id] { scores[id] = weight; if id > max_id { max_id = id; } } } } start = at + 1; } at++; }
    var found: i64 = 0; var wanted: i64 = 100;
    while wanted >= 10 && found < limit { start = 0; at = 0; while at <= index.len && found < limit { if at == index.len || index[at] == '\n' { let line = index[start..at]; if line.len > 4 && line[..4] == "DOC\t" { var idf: u8[>..] = []; slice_field(line, 1, idf); let id = number(idf); if id >= 0 && id < 256 && scores[id] == wanted { var value: u8[>..] = []; slice_field(line, 2, value); out.append(value); out.push('\t'); value.clear(); slice_field(line, 3, value); out.append(value); out.push('\t'); format(out, wanted); out.push('\t'); value.clear(); slice_field(line, 4, value); out.append(value); out.push('\t'); value.clear(); slice_field(line, 5, value); append_snippet(out, value); out.push('\n'); found++; } } start = at + 1; } at++; } wanted -= 10; }
    return found;
}
