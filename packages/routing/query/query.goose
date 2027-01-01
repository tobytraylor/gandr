// Typed query policy over the pinned community Goose URL codec.
// Browser URL/history integration is intentionally a later adapter.
namespace query;
import std;
import url from "./third_party/goose-url";
import text from "../../runtime/tasks/third_party/goose_text";
const MAX_VALUE_BYTES: i64 = 256;
enum ReadState { Missing, Valid, Invalid, Duplicate }
struct Params { valid: bool = true, pairs: url::QueryParam[>..] = [] }
struct I64Read { state: ReadState = ReadState.Missing, value: i64 = 0 }
struct BoolRead { state: ReadState = ReadState.Missing, value: bool = false }
struct TextRead { state: ReadState = ReadState.Missing, value: u8[>..] = [] }
fn digits(v: i64, out: u8[>..]&) { format_int(out, v); }
fn parse(input: const u8[:]) -> Params { var q = input; if q.len > 0 && q[0] == '?' { q = q[1..]; } let pairs, error = url::parse_query(q); if error.kind != url::ErrorKind.None { return Params { valid: false }; } return Params { pairs: copy(pairs) }; }
fn serialize(p: const Params&) -> u8[>..] { var out: u8[>..] = []; if !p.valid || !url::format_query(p.pairs, out) { out.clear(); } return out; }
fn occurrences(p: const Params&, key: const u8[:], first: u8[>..]&) -> i64 { first.clear(); if !p.valid { return -1; } var n: i64 = 0; for pair in p.pairs { if pair.key == key { if n == 0 { first.append(pair.value); } n++; } } return n; }
fn i64_value(p: const Params&, key: const u8[:]) -> I64Read { var raw: u8[>..] = []; let n = occurrences(p, key, raw); if n < 0 { return I64Read { state: ReadState.Invalid }; } if n == 0 { return I64Read {}; } var at: i64 = if raw.len > 0 && raw[0] == '-' { 1 } else { 0 }; if at == raw.len { return I64Read { state: if n > 1 { ReadState.Duplicate } else { ReadState.Invalid } }; } for i in at..raw.len { if raw[i] < '0' || raw[i] > '9' { return I64Read { state: if n > 1 { ReadState.Duplicate } else { ReadState.Invalid } }; } } let value, ok = parse_int(raw, 10); if !ok { return I64Read { state: if n > 1 { ReadState.Duplicate } else { ReadState.Invalid } }; } return I64Read { state: if n > 1 { ReadState.Duplicate } else { ReadState.Valid }, value: value }; }
fn bool_value(p: const Params&, key: const u8[:]) -> BoolRead { var raw: u8[>..] = []; let n = occurrences(p, key, raw); if n < 0 { return BoolRead { state: ReadState.Invalid }; } if n == 0 { return BoolRead {}; } if raw == "true" { return BoolRead { state: if n > 1 { ReadState.Duplicate } else { ReadState.Valid }, value: true }; } if raw == "false" { return BoolRead { state: if n > 1 { ReadState.Duplicate } else { ReadState.Valid } }; } return BoolRead { state: if n > 1 { ReadState.Duplicate } else { ReadState.Invalid } }; }
fn text_value(p: const Params&, key: const u8[:]) -> TextRead { var raw: u8[>..] = []; let n = occurrences(p, key, raw); if n < 0 { return TextRead { state: ReadState.Invalid }; } if n == 0 { return TextRead {}; } if raw.len > MAX_VALUE_BYTES || !text::valid_utf8(raw) { return TextRead { state: if n > 1 { ReadState.Duplicate } else { ReadState.Invalid } }; } return TextRead { state: if n > 1 { ReadState.Duplicate } else { ReadState.Valid }, value: raw }; }
fn set(p: Params&, key: const u8[:], value: const u8[:]) -> bool { if !p.valid || key.len == 0 || key.len > MAX_VALUE_BYTES || value.len > MAX_VALUE_BYTES || !text::valid_utf8(key) || !text::valid_utf8(value) { return false; } return url::query_set(p.pairs, key, value); }
fn set_i64(p: Params&, key: const u8[:], value: i64) -> bool { var s: u8[>..] = []; digits(value, s); let stable = copy(s); return set(p, key, stable); }
fn set_bool(p: Params&, key: const u8[:], value: bool) -> bool { return set(p, key, if value { "true" } else { "false" }); }
fn set_text(p: Params&, key: const u8[:], value: const u8[:]) -> bool { return set(p, key, value); }

struct RecordRead { state: ReadState = ReadState.Valid, field: const u8[:] = "" }

fn read_field(params: const Params&, key: const u8[:], value: i64&) -> ReadState {
    let parsed = i64_value(params, key);
    if parsed.state == ReadState.Valid { value = parsed.value; }
    return parsed.state;
}

fn read_field(params: const Params&, key: const u8[:], value: bool&) -> ReadState {
    let parsed = bool_value(params, key);
    if parsed.state == ReadState.Valid { value = parsed.value; }
    return parsed.state;
}

fn read_field(params: const Params&, key: const u8[:], value: u8[..MAX_VALUE_BYTES]&) -> ReadState {
    let parsed = text_value(params, key);
    if parsed.state == ReadState.Valid {
        value = copy(parsed.value);
    } else if parsed.state == ReadState.Missing && (value.len > MAX_VALUE_BYTES || !text::valid_utf8(value)) {
        return ReadState.Invalid;
    }
    return parsed.state;
}

// The field names are URL keys. Only a missing key may use its declared default.
fn read_record<T>(params: const Params&, result: T&) -> RecordRead {
    if !params.valid { return RecordRead { state: ReadState.Invalid }; }
    var candidate = default<T>();
    const for <Name, Field> in fields<T> {
        let state = read_field(params, Name, candidate.Field);
        const if has_default<Field> {
            if state != ReadState.Valid && state != ReadState.Missing { return RecordRead { state: state, field: Name }; }
        } else {
            if state != ReadState.Valid { return RecordRead { state: state, field: Name }; }
        }
    }
    result = copy(candidate);
    return RecordRead {};
}

fn write_field(params: Params&, key: const u8[:], value: const i64&) -> bool { return set_i64(params, key, value); }
fn write_field(params: Params&, key: const u8[:], value: const bool&) -> bool { return set_bool(params, key, value); }
fn write_field(params: Params&, key: const u8[:], value: const u8[..MAX_VALUE_BYTES]&) -> bool { return set_text(params, key, value); }

// Commit only if each field and the complete encoded query fit the codec.
fn write_record<T>(params: Params&, values: const T&) -> bool {
    if !params.valid { return false; }
    var candidate = copy(params);
    const for <Name, Field> in fields<T> {
        if !write_field(candidate, Name, values.Field) { return false; }
    }
    if url::query_size(candidate.pairs) < 0 { return false; }
    params = copy(candidate);
    return true;
}
