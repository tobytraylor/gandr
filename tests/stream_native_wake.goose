import std;
import streams from "../packages/runtime/streams";
import stream_native_wake from "../packages/runtime/streams/native_wake";
extern fn gandr_stream_wake_attach_default() -> bool;
extern fn gandr_stream_wake_run_once();
extern fn gandr_stream_wake_close();
extern fn gandr_stream_wake_loop_close() -> bool;
extern fn gandr_stream_wake_debug_count() -> u32;
extern fn gandr_stream_wake_now() -> i64;

fn main() {
    assert(gandr_stream_wake_attach_default());
    var scope = streams::scope();
    let input = streams::source(scope);
    let delayed = streams::delay(scope, input, 5, 2);
    assert(streams::listen(scope, delayed));
    assert(streams::send(scope, input, 7));
    var wake = stream_native_wake::Wake {};
    assert(stream_native_wake::attach(wake, scope));
    var advanced = false;
    for spin in 20 {
        gandr_stream_wake_run_once();
        if stream_native_wake::pump(wake, scope) { advanced = true; break; }
    }
    print("debug advanced=", advanced, " deadline=", streams::deadline(scope), " owner=", wake.owner, " generation=", wake.generation, " origin=", wake.origin_ms, " now=", gandr_stream_wake_now(), " queued=", gandr_stream_wake_debug_count());
    let event, ok = streams::take(scope);
    assert(advanced && ok && event.value.items[0] == 7);
    let first_sink = streams::subscribe(scope, input); let sibling_sink = streams::subscribe(scope, input);
    assert(first_sink.owner != 0 && sibling_sink.owner != 0 && first_sink.slot != sibling_sink.slot);
    assert(streams::send(scope, input, 8));
    let first_event, first_ok = streams::take_subscription(scope, first_sink); let sibling_event, sibling_ok = streams::take_subscription(scope, sibling_sink);
    assert(first_ok && sibling_ok && first_event.value.items[0] == 8 && sibling_event.value.items[0] == 8);
    assert(streams::unsubscribe(scope, first_sink)); assert(streams::send(scope, input, 9));
    let _, stale_ok = streams::take_subscription(scope, first_sink); let sibling_event2, sibling_ok2 = streams::take_subscription(scope, sibling_sink);
    assert(!stale_ok && sibling_ok2 && sibling_event2.value.items[0] == 9);
    let overflow_sink = streams::subscribe(scope, input); let old_generation = overflow_sink.generation;
    for value in 10..19 { assert(streams::send(scope, input, value)); }
    assert(streams::subscription_error(scope, overflow_sink) == streams::OVERFLOW);
    let replacement_sink = streams::subscribe(scope, input);
    assert(replacement_sink.owner == scope.owner && replacement_sink.generation > old_generation);
    let _, stale_overflow = streams::take_subscription(scope, overflow_sink);
    assert(!stale_overflow);
    stream_native_wake::cancel(wake);
    streams::dispose(scope);
    assert(gandr_stream_wake_attach_default());
    var canceled_scope = streams::scope();
    let canceled_input = streams::source(canceled_scope);
    let canceled_delayed = streams::delay(canceled_scope, canceled_input, 1, 2);
    assert(streams::listen(canceled_scope, canceled_delayed));
    assert(streams::send(canceled_scope, canceled_input, 9));
    var canceled_wake = stream_native_wake::Wake {};
    assert(stream_native_wake::attach(canceled_wake, canceled_scope));
    assert(stream_native_wake::cancel(canceled_wake));
    gandr_stream_wake_run_once();
    assert(!stream_native_wake::pump(canceled_wake, canceled_scope));
    streams::dispose(canceled_scope); gandr_stream_wake_close();
    assert(gandr_stream_wake_loop_close());
    print("PASS native stream wake adapter");
}
