// ABI 1. Ordinary Goose; no JavaScript objects/pointers enter linear memory.
namespace browser_runtime;
import std;
const OK: i32 = 0; const FAILED: i32 = 1; const PENDING: i32 = 2;
struct Unit {}
struct Text { bytes: u8[>..] = [] }
struct Scope { id: i64 = 0 }
struct Handle { scope: i64 = 0, id: i64 = 0 }
struct Maybe<T> { has: bool = false, value: T }
// Fixed diagnostics keep Outcome's only growable field (value) last. These
// pinned backends cannot bind resizable enum payloads. Truncation is explicit.
struct Error { truncated: bool = false, name_len: i64 = 0, message_len: i64 = 0, bytes: u8[512] = [0; 512] }
struct Outcome<T> { status: i32 = FAILED, error: Error = Error {}, value: T }
fn error_name(value: const Error&) -> const u8[:] { value.bytes[..value.name_len] }
fn error_message(value: const Error&) -> const u8[:] { value.bytes[value.name_len..value.name_len + value.message_len] }

fn text(bytes: const u8[:]) -> Text { var value = Text {}; value.bytes.append(bytes); return value; }
fn some<T>(value: T) -> Maybe<T> { Maybe<T> { has: true, value: value } }
extern fn host_bind_open() -> i64;
extern fn host_bind_dispose(scope: i64) -> i64;
extern fn host_bind_release(scope: i64, id: i64) -> i64;
extern fn host_bind_call(operation: i32, scope: i64, receiver: i64, packet: const u8[:]) -> i64;
extern fn host_bind_callback(scope: i64, kind: i32, code: i32) -> i64;
extern fn host_bind_poll(scope: i64, id: i64) -> i64;
extern fn host_bind_status(ticket: i64) -> i32;
extern fn host_bind_truncated(ticket: i64) -> bool;
extern fn host_bind_null(ticket: i64) -> bool;
extern fn host_bind_integer(ticket: i64) -> i64;
extern fn host_bind_number(ticket: i64) -> f64;
extern fn host_bind_owner(ticket: i64) -> i64;
extern fn host_bind_length(ticket: i64, field: i32) -> i64;
extern fn host_bind_copy(ticket: i64, field: i32, bytes: u8[:]);
extern fn host_bind_drop(ticket: i64);
fn read_text(ticket: i64, field: i32) -> Text {
    var value = Text {}; let count = host_bind_length(ticket, field);
    assert(count >= 0 && count <= 1048576); value.bytes.resize(count, 0);
    host_bind_copy(ticket, field, value.bytes[..]); return value;
}
fn read_error(ticket: i64) -> Error {
    let name = host_bind_length(ticket, 1); let message = host_bind_length(ticket, 2); assert(name >= 0 && name <= 128 && message >= 0 && name + message <= 512);
    var result = Error { truncated: host_bind_truncated(ticket), name_len: name, message_len: message };
    host_bind_copy(ticket, 1, result.bytes[..name]); host_bind_copy(ticket, 2, result.bytes[name..name + message]); return result;
}
fn unit_result(ticket: i64) -> Outcome<Unit> {
    var result = Outcome<Unit> { value: Unit {} }; result.status = host_bind_status(ticket);
    if result.status == FAILED { result.error = read_error(ticket); } host_bind_drop(ticket); return result;
}
fn scope() -> Outcome<Scope> {
    let ticket = host_bind_open(); var result = Outcome<Scope> { value: Scope {} }; result.status = host_bind_status(ticket);
    if result.status == OK { result.value.id = host_bind_integer(ticket); } else { result.error = read_error(ticket); }
    host_bind_drop(ticket); return result;
}
fn dispose(value: Scope) -> Outcome<Unit> { unit_result(host_bind_dispose(value.id)) }
fn release(value: Handle) -> Outcome<Unit> { unit_result(host_bind_release(value.scope, value.id)) }

fn put_byte(out: u8[>..]&, value: i32) { out.push(value as u8); }
fn put_integer(out: u8[>..]&, value: i64) { let bits = value as! u64; for i in 8 { out.push(((bits >> (i * 8)) & 255) as u8); } }
fn put_number(out: u8[>..]&, value: f64) { let bits = float_text::bits_of(value); for i in 8 { out.push(((bits >> (i * 8)) & 255) as u8); } }
fn put_text(out: u8[>..]&, value: const Text&) { assert(value.bytes.len <= 1048576); put_integer(out, value.bytes.len); out.append(value.bytes); }
fn put_handle(out: u8[>..]&, value: Handle) { put_integer(out, value.scope); put_integer(out, value.id); }
