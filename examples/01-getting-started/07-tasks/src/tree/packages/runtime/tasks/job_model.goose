// Shared native/Wasm example consumer of the general task API.
namespace job_model;
import std;
import async_tasks;
namespace q = async_tasks;
struct Record { number: i64 = 0, marker: u8[8] = [0; 8] }
fn empty_store<T>(seed: T) -> q::Store<T> {
    q::Store<T> { owner: 0, id: 0, seed: seed, cells: [q::Cell<T> { value: seed }; 32] }
}
struct Model {
    scope: q::Scope, records: q::Store<Record>, numbers: q::Store<i64>,
    first: q::Task<Record>, second: q::Task<i64>, group: q::All<Record, i64>,
}
fn empty() -> Model {
    let scope = q::Scope {}; let records = empty_store(Record {}); let numbers = empty_store(0 as i64);
    let first = q::Task<Record> {}; let second = q::Task<i64> {};
    return Model { scope: scope, records: records, numbers: numbers, first: first, second: second,
        group: q::All<Record, i64> { ticket: q::Token {}, first: first, second: second } };
}
fn begin(mode: i32, now: i64 = 0) -> Model {
    var owner = q::scope(); q::advance(owner, now);
    var records = q::store(owner, Record {}); var numbers = q::store(owner, 0 as i64);
    let first = q::start(owner, records, q::request(1, "/source/a"));
    let path = if mode == 1 || mode == 3 { "/source/fail" } else if mode == 2 { "/source/hang" }
        else if mode == 4 { "/customer-api/orders/4" } else { "/source/b" };
    let second = q::start(owner, numbers, q::request(1, path));
    let group = q::all(owner, first, second, q::Options {
        mode:             if mode == 3 { q::ALL_SETTLED } else { q::FAIL_FAST },
        cancel_remaining: mode != 3, timeout_ms: if mode == 2 { 200 } else { 1000 },
    });
    return Model { scope: owner, records: records, numbers: numbers, first: first, second: second, group: group };
}
fn decode_record(bytes: const u8[:]) -> Record, bool {
    let n, ok = parse_int(bytes); return Record { number: n, marker: ['o', 'w', 'n', 'e', 'd', 0, 0, 0] }, ok;
}
fn decode_number(bytes: const u8[:]) -> i64, bool { let n, ok = parse_int(bytes); return n, ok; }
fn receive(m: Model&, t: q::Token, status: i32, bytes: const u8[:]) -> bool {
    if !q::accepts(m.scope, t) { return false; }
    if status != 200 { return q::reject(m.scope, t, q::Error { kind: q::TRANSPORT, code: status }); }
    if bytes.len > 16384 { return q::reject(m.scope, t, q::Error { kind: q::DECODE, code: 413 }); }
    if q::owns(m.scope, m.records, t) { return q::decode(m.scope, m.records, t, bytes, decode_record); }
    if q::owns(m.scope, m.numbers, t) { return q::decode(m.scope, m.numbers, t, bytes, decode_number); }
    return false;
}
fn result(m: const Model&) -> q::Joined<Record, i64> { q::read(m.scope, m.records, m.numbers, m.group) }
fn render(out: u8[>..]&, m: const Model&) {
    let r = result(m);
    let total = if r.status == q::SUCCEEDED && r.first.status == q::SUCCEEDED && r.second.status == q::SUCCEEDED { r.first.value.number + r.second.value } else { 0 };
    format(out, "{\"status\":", r.status, ",\"error\":", r.error.kind, ",\"code\":", r.error.code,
        ",\"first\":", r.first.status, ",\"second\":", r.second.status, ",\"total\":", total, "}");
}
