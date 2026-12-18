import std;
import compiled_async;
import async_tasks from "../../packages/runtime/tasks";
namespace q = async_tasks; namespace model = compiled_async;
fn gather<P>(m: P&, out: q::Work[>..]&) {
    out.clear(); loop { let work, ok = q::take_work(m.scope); if !ok { break; } if work.kind == q::START { out.push(work); } }
}
import async_tasks.async_frames;
fn main() {
    var m = model::begin(17); var requests: q::Work[>..] = []; gather(m, requests);
    assert(requests.len == 3 && m.outcome.status == q::PENDING);
    var keys: i64 = 0; for w in requests { keys += w.request.key; } assert(keys == 54);
    print("PASS nested async calls fan out three operations without handwritten frames");
    for i in 3 {
        let w = requests[2 - i]; var body: u8[>..] = []; format(body, w.request.key);
        assert(model::complete(m, w.ticket, 200, body));
        if i < 2 { assert(m.outcome.status == q::PENDING); }
    }
    assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 89 && !m.scope.active);
    print("PASS out-of-order completions feed synchronous helpers and owned function results");
    assert(!model::complete(m, requests[0].ticket, 200, "999"));
    var replacement = model::begin(40); assert(!model::complete(replacement, requests[0].ticket, 200, "999"));
    print("PASS finished and superseded owner tokens cannot publish into another invocation");
    var work: q::Work[>..] = []; gather(replacement, work); model::dispose(replacement);
    assert(replacement.outcome.status == q::CANCELLED && !model::complete(replacement, work[0].ticket, 200, "1"));
    let cancel, ok = q::take_work(replacement.scope); assert(ok && cancel.kind == q::CANCEL_SCOPE);
    print("PASS disposal cancels owned work and rejects late completion");
    var failed = model::begin(1); gather(failed, work); assert(model::complete(failed, work[0].ticket, 503, ""));
    assert(failed.outcome.status == q::FAILED && failed.outcome.error.kind == q::TRANSPORT && !failed.scope.active);
    print("PASS transport failure stops the owned invocation before dependent return");
    var malformed = model::begin(1); gather(malformed, work); assert(model::complete(malformed, work[0].ticket, 200, "bad"));
    assert(malformed.outcome.status == q::FAILED && malformed.outcome.error.kind == q::DECODE);
    print("PASS malformed successful payloads become structured decode failures");
    var timeout = model::begin(1, 100, 10); gather(timeout, work); assert(!model::advance(timeout, 99));
    assert(model::advance(timeout, 110) && timeout.outcome.status == q::TIMED_OUT && !timeout.scope.active);
    print("PASS root deadlines cancel children and reject backward clock movement");
    var immediate = model::begin(1, 0, 0); gather(immediate, work); assert(work.len == 0 && immediate.outcome.status == q::TIMED_OUT);
    print("PASS an expired entry does not dispatch new child operations");
    var clock = model::begin(1, -1); gather(clock, work); assert(work.len == 0 && clock.outcome.status == q::FAILED && clock.outcome.error.kind == q::INVALID);
    var invalid = model::begin(1, 0, -2); gather(invalid, work); assert(work.len == 0 && invalid.outcome.status == q::FAILED && invalid.outcome.error.kind == q::INVALID);
    print("PASS invalid initial clocks and deadline arguments fail without dispatch");
}
