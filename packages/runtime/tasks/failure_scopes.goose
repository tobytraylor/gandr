// B052 internal owned-failure state. Runtime-only: this is not an Errored GSX
// boundary, DOM/SSR error image, callback API, or second task scheduler.
namespace failure_scopes;
import std;
import async_tasks;
import async_values;
import component_scopes;

const PHASE_FREE:   i32 = 0; const PHASE_PENDING: i32 = 1; const PHASE_READY: i32 = 2;
const PHASE_FAILED: i32 = 3; const PHASE_CANCELLED: i32 = 4; const PHASE_CLOSED: i32 = 5;
const MAX_MESSAGE:  i64 = 256;

// FailureInfo is deliberately separate from q::Error. q::Error remains private
// task metadata; this value is the only representation eligible for UI/RPC use.
struct FailureInfo { category: i32 = 0, code: i32 = 0, message: async_values::Text = async_values::Text {} }
struct Reset { state_id: i64 = 0, attempt: i64 = 0, component: component_scopes::Handle = component_scopes::Handle {} }
struct State {
    state_id:  i64                      = 0,
    component: component_scopes::Handle = component_scopes::Handle {},
    attempt:   i64                      = 0, phase: i32 = PHASE_FREE, error: async_tasks::Error = async_tasks::Error {},
    public:    FailureInfo              = FailureInfo {}, has_public: bool = false,
}

fn empty() -> State { State {} }
fn begin(tree: const component_scopes::Tree&, handle: component_scopes::Handle, attempt: i64) -> State {
    if !component_scopes::accepts(tree, handle) || attempt <= 0 { return State { phase: PHASE_CLOSED }; }
    let id = async_tasks::identity(); if id == 0 { return State { phase: PHASE_CLOSED }; }
    return State { state_id: id, component: handle, attempt: attempt, phase: PHASE_PENDING };
}
fn current(s: const State&, tree: const component_scopes::Tree&, handle: component_scopes::Handle, attempt: i64) -> bool {
    s.state_id > 0 && attempt > 0 && s.phase >= PHASE_PENDING && s.phase <= PHASE_CANCELLED &&
        component_scopes::accepts(tree, s.component) && component_scopes::accepts(tree, handle) &&
        s.component.tree == handle.tree && s.component.slot == handle.slot &&
        s.component.generation == handle.generation && s.attempt == attempt && s.phase != PHASE_CLOSED
}
fn safe(category: i32, code: i32, message: const u8[:]) -> FailureInfo, bool {
    if category != async_tasks::APPLICATION && category != async_tasks::TRANSPORT && category != async_tasks::DECODE && category != async_tasks::DEADLINE && category != async_tasks::CAPACITY { return FailureInfo {}, false; }
    if code < 0 || message.len > MAX_MESSAGE || !async_values::utf8(message) { return FailureInfo {}, false; }
    let value = async_values::text(message); if !async_values::valid(value) { return FailureInfo {}, false; }
    return FailureInfo { category: category, code: code, message: value }, true;
}
fn safe_empty(category: i32, code: i32) -> FailureInfo { let value, ok = safe(category, code, ""); assert(ok); return value; }
fn valid_info(info: const FailureInfo&) -> bool {
    let category = info.category;
    return (category == async_tasks::APPLICATION || category == async_tasks::TRANSPORT || category == async_tasks::DECODE || category == async_tasks::DEADLINE || category == async_tasks::CAPACITY) && info.code >= 0 && async_values::valid(info.message);
}
fn default_projection(error: async_tasks::Error) -> FailureInfo, bool {
    if error.kind == async_tasks::APPLICATION { return safe(error.kind, 0, "The operation failed."); }
    if error.kind == async_tasks::TRANSPORT { return safe(error.kind, 0, "The network request failed."); }
    if error.kind == async_tasks::DECODE { return safe(error.kind, 0, "The response could not be read."); }
    if error.kind == async_tasks::DEADLINE { return safe(error.kind, 0, "The operation timed out."); }
    if error.kind == async_tasks::CAPACITY { return safe(error.kind, 0, "The operation could not be started."); }
    return FailureInfo {}, false;
}
fn pending(s: const State&) -> bool { s.phase == PHASE_PENDING }
fn ready(s: const State&) -> bool { s.phase == PHASE_READY }
fn failed(s: const State&) -> bool { s.phase == PHASE_FAILED }
fn cancelled(s: const State&) -> bool { s.phase == PHASE_CANCELLED }
fn complete(s: State&, tree: const component_scopes::Tree&, handle: component_scopes::Handle, attempt: i64) -> bool {
    if !current(s, tree, handle, attempt) || s.phase != PHASE_PENDING { return false; }
    s.phase = PHASE_READY; s.error = async_tasks::Error {}; s.public = FailureInfo {}; s.has_public = false; return true;
}
fn fail(s: State&, tree: const component_scopes::Tree&, handle: component_scopes::Handle, attempt: i64, error: async_tasks::Error, info: FailureInfo) -> bool {
    if !current(s, tree, handle, attempt) || s.phase != PHASE_PENDING || error.kind == 0 || error.kind == async_tasks::CANCELLATION || error.kind == async_tasks::DISPOSED || !valid_info(info) { return false; }
    s.phase = PHASE_FAILED; s.error = error; s.public = info; s.has_public = true; return true;
}
fn cancel(s: State&, tree: const component_scopes::Tree&, handle: component_scopes::Handle, attempt: i64, error: async_tasks::Error = async_tasks::Error {}) -> bool {
    if !current(s, tree, handle, attempt) || s.phase != PHASE_PENDING { return false; }
    s.phase = PHASE_CANCELLED; s.error = async_tasks::Error { kind: async_tasks::CANCELLATION, origin: error.origin }; return true;
}
fn reset_cap(s: const State&, tree: const component_scopes::Tree&) -> Reset, bool { if s.state_id <= 0 || s.attempt >= async_tasks::MAX || s.phase != PHASE_FAILED || !component_scopes::accepts(tree, s.component) { return Reset {}, false; } return Reset { state_id: s.state_id, attempt: s.attempt, component: s.component }, true; }
fn accepts_reset(s: const State&, tree: const component_scopes::Tree&, cap: Reset) -> bool {
    return current(s, tree, cap.component, cap.attempt) && cap.state_id == s.state_id && s.phase == PHASE_FAILED && cap.attempt < async_tasks::MAX;
}
fn reset_with(s: State&, tree: const component_scopes::Tree&, cap: Reset) -> bool { if !accepts_reset(s, tree, cap) || cap.attempt >= async_tasks::MAX { return false; } s.attempt++; s.phase = PHASE_PENDING; s.error = async_tasks::Error {}; return true; }
fn restart(s: State&, tree: const component_scopes::Tree&, handle: component_scopes::Handle) -> bool { if !current(s, tree, handle, s.attempt) || s.phase == PHASE_PENDING || s.phase == PHASE_CLOSED || s.attempt >= async_tasks::MAX { return false; } s.attempt++; s.phase = PHASE_PENDING; s.error = async_tasks::Error {}; return true; }
fn dispose(s: State&, tree: const component_scopes::Tree&, handle: component_scopes::Handle, attempt: i64) -> bool {
    if !current(s, tree, handle, attempt) { return false; }
    s.phase = PHASE_CLOSED; s.error = async_tasks::Error { kind: async_tasks::DISPOSED }; s.public = FailureInfo {}; s.has_public = false; return true;
}
fn public(s: const State&) -> FailureInfo, bool { if (s.phase != PHASE_FAILED && s.phase != PHASE_PENDING) || !s.has_public || !valid_info(s.public) { return FailureInfo {}, false; } return s.public, true; }
