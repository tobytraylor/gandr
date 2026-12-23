// Internal native timer bridge for stream scopes.
namespace stream_native_wake;
import streams from "..";
extern fn gandr_stream_wake_now() -> i64;
extern fn gandr_stream_wake_arm(owner: i64, generation: i64, deadline_ms: i64) -> bool;
extern fn gandr_stream_wake_cancel(owner: i64, generation: i64) -> bool;
extern fn gandr_stream_wake_take_for(owner: i64, generation: i64, now_ms: i64&) -> bool;
extern fn gandr_stream_wake_overflow() -> u32;
struct Wake { owner: i64 = 0, generation: i64 = 0, origin_ms: i64 = 0, armed: bool = false, origin_set: bool = false, exhausted: bool = false }
fn attach(wake: Wake&, scope: const streams::Scope&) -> bool {
    if wake.exhausted { return false; }
    if wake.owner != scope.owner {
        if wake.owner != 0 { gandr_stream_wake_cancel(wake.owner, wake.generation); }
        if wake.generation == 9223372036854775807 { wake.exhausted = true; wake.armed = false; return false; }
        wake.owner = scope.owner; wake.generation++; wake.origin_ms = 0; wake.origin_set = false; wake.armed = false;
    }
    if !wake.origin_set {
        let host_now = gandr_stream_wake_now();
        if host_now < 0 { return false; }
        if scope.now > 0 && host_now < -9223372036854775807 - 1 + scope.now { return false; }
        wake.origin_ms = host_now - scope.now; wake.origin_set = true;
    }
    let due = streams::deadline(scope);
    if due < 0 { wake.armed = false; return gandr_stream_wake_cancel(wake.owner, wake.generation); }
    if wake.origin_ms > 0 && due > 9223372036854775807 - wake.origin_ms { return false; }
    let absolute = wake.origin_ms + due;
    wake.armed = gandr_stream_wake_arm(wake.owner, wake.generation, absolute); return wake.armed;
}
fn cancel(wake: Wake&) -> bool {
    let old_generation = wake.generation; wake.armed = false;
    if wake.owner != 0 { gandr_stream_wake_cancel(wake.owner, old_generation); }
    if old_generation == 9223372036854775807 { wake.exhausted = true; return true; }
    wake.generation++; return true;
}
fn overflowed() -> bool { return gandr_stream_wake_overflow() > 0; }
fn pump(wake: Wake&, scope: streams::Scope&) -> bool {
    if wake.exhausted || wake.owner != scope.owner || !scope.active { return false; }
    var now: i64 = 0;
    if !gandr_stream_wake_take_for(scope.owner, wake.generation, now) { return false; }
    if !wake.origin_set { streams::stop(scope, streams::TIME); return false; }
    if (wake.origin_ms < 0 && now > 9223372036854775807 + wake.origin_ms) || (wake.origin_ms >= 0 && now < -9223372036854775807 - 1 + wake.origin_ms) {
        cancel(wake); streams::stop(scope, streams::TIME); return false;
    }
    let virtual_now = now - wake.origin_ms;
    if virtual_now < scope.now { return false; }
    let advanced = streams::advance(scope, virtual_now);
    if !attach(wake, scope) { cancel(wake); streams::stop(scope, streams::OVERFLOW); return false; }
    return advanced;
}
