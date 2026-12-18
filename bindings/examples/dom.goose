// Runnable ordinary-Goose browser-binding conformance example.
// `scripts/check-browser-bindings.py` builds this beside generated browser.goose.
import std;
import browser;
import browser_runtime;
namespace br = browser_runtime;
var owner = br::Scope {};
var page = web::Document {};
var button = web::Element {};
var listener = web::EventListener {};
var borrowed_event = web::Event {};
var pending = web::Promise_USVString {};
var last_error = br::Error {};
var promise_text = br::Text {};
var clicks:  i32 = 0;
var checked: i32 = 0;
fn expect<T>(value: br::Outcome<T>, seed: T) -> T {
    if value.status == br::OK { return copy(value.value); }
    print(br::error_name(value.error), ": ", br::error_message(value.error)); assert(false); return seed;
}
fn ok(value: br::Outcome<br::Unit>) { expect(value, br::Unit {}); }
fn missing<T>(value: br::Outcome<T>) -> bool { if value.status == br::FAILED { last_error = value.error; return true; } return false; }

fn on_click(code: i32, event: web::Event) {
    assert(code == 77);
    let kind = expect(web::Event_get_type(event), br::Text {}); assert(kind.bytes == "click");
    assert(expect(web::Event_get_eventPhase(event), 0) == 2);
    ok(web::Event_call_preventDefault(event));
    borrowed_event = event; clicks++;
    ok(web::Node_set_textContent(web::Element_as_Node(button), br::some(br::text("clicked"))));
}
// Goose has static function values, so the application supplies this one export.
// The generated helper performs typed dispatch without storing an escaping closure.
export fn binding_callback(kind: i32, code: i32, scope: i64, argument: i64) {
    assert(kind == web::EventListener_KIND);
    web::dispatch_EventListener(scope, argument, code, on_click);
}
export fn click_count() -> i32 { clicks }
export fn initial_checks() -> i32 { checked }
export fn scope_id() -> i64 { owner.id }
export fn button_id() -> i64 { button.handle.id }
export fn stale_event() -> bool { missing(web::Event_get_type(borrowed_event)) }
export fn callback_release_blocked() -> bool { missing(br::release(listener.handle)) }
export fn register_null() { ok(web::EventTarget_call_addEventListener(web::Element_as_EventTarget(button), br::text("click"), br::Maybe<web::EventListener> { value: web::EventListener {} })); }
export fn unregister() {
    ok(web::EventTarget_call_removeEventListener(web::Element_as_EventTarget(button), br::text("click"), br::some(listener)));
    ok(br::release(listener.handle));
}
export fn register_again() {
    listener = expect(web::EventListener_callback(owner, 77), web::EventListener {});
    ok(web::EventTarget_call_addEventListener(web::Element_as_EventTarget(button), br::text("click"), br::some(listener)));
}
export fn start_promise() -> i32 {
    if pending.handle.id != 0 { ok(br::release(pending.handle)); pending = web::Promise_USVString {}; }
    let response = expect(web::new_Response(owner), web::Response {});
    let result = web::Response_call_text(response);
    ok(br::release(response.handle));
    if result.status == br::OK { pending = result.value; } else if result.status == br::FAILED { last_error = result.error; } return result.status;
}
export fn poll_promise() -> i32 {
    let result = web::Promise_USVString_poll(pending);
    if result.status == br::OK { promise_text = copy(result.value); } else if result.status == br::FAILED { last_error = result.error; } return result.status;
}
export fn promise_text_ok() -> bool { promise_text.bytes == "async 日本語 😄" }
export fn promise_length() -> i64 { promise_text.bytes.len }
export fn error_type_ok() -> bool { br::error_name(last_error) == "TypeError" }
export fn error_message_ok() -> bool { br::error_message(last_error) == "deliberate rejection" }
export fn boundary_checks() {
    assert(missing(web::Element_call_setAttribute(button, br::text("bad name"), br::text("x"))));
    assert(br::error_name(last_error) == "InvalidCharacterError"); checked++;
    assert(missing(web::Document_call_querySelector(page, br::text("["))));
    assert(br::error_name(last_error) == "SyntaxError"); checked++;
    assert(missing(web::Node_call_removeChild(web::Document_as_Node(page), web::Element_as_Node(button))));
    assert(br::error_name(last_error) == "NotFoundError"); checked++;
}
export fn stress() {
    for i in 1000 {
        let value = expect(web::Element_call_getAttribute(button, br::text("title")), br::Maybe<br::Text> { value: br::Text {} });
        assert(value.has && value.value.bytes == "<日本語 & café> 😄");
    }
}
export fn title_encoding_error() -> bool { return missing(web::Element_call_getAttribute(button, br::text("title"))) && br::error_name(last_error) == "BindingEncodingError"; }
export fn query_failure() -> bool { return missing(web::Document_call_querySelector(page, br::text("#binding-root"))); }
export fn limited_error() -> bool { return last_error.truncated && last_error.name_len + last_error.message_len <= 512; }
export fn release_button() { ok(br::release(button.handle)); assert(missing(web::Element_call_getAttribute(button, br::text("title")))); }
export fn dispose() { ok(br::dispose(owner)); }
export fn disposed_rejected() -> bool { missing(web::document(owner)) }
fn main() {
    owner = expect(br::scope(), br::Scope {});
    page = expect(web::document(owner), web::Document {});
    button = expect(web::Document_call_createElement(page, br::text("button")), web::Element {});
    ok(web::Element_call_setAttribute(button, br::text("id"), br::text("generated-button")));
    ok(web::Element_call_setAttribute(button, br::text("title"), br::text("<日本語 & café> 😄")));
    ok(web::Node_set_textContent(web::Element_as_Node(button), br::some(br::text("hello 日本語 😄"))));
    let got = expect(web::Node_get_textContent(web::Element_as_Node(button)), br::Maybe<br::Text> { value: br::Text {} });
    assert(got.has && got.value.bytes == "hello 日本語 😄"); checked++;
    let missing_node = expect(web::Document_call_querySelector(page, br::text("#missing")), br::Maybe<web::Element> { value: web::Element {} });
    assert(!missing_node.has); checked++;
    let missing_attr = expect(web::Element_call_getAttribute(button, br::text("missing")), br::Maybe<br::Text> { value: br::Text {} });
    assert(!missing_attr.has); checked++;
    let root = expect(web::Document_call_querySelector(page, br::text("#binding-root")), br::Maybe<web::Element> { value: web::Element {} }); assert(root.has);
    let added = expect(web::Node_call_appendChild(web::Element_as_Node(root.value), web::Element_as_Node(button)), web::Node {});
    ok(br::release(added.handle)); ok(br::release(root.value.handle));
    let text_node = expect(web::Document_call_createTextNode(page, br::text("tail")), web::Text {});
    let text_added = expect(web::Node_call_appendChild(web::Element_as_Node(button), web::Text_as_Node(text_node)), web::Node {});
    ok(br::release(text_added.handle)); ok(br::release(text_node.handle));
    assert(expect(web::Node_get_nodeType(web::Element_as_Node(button)), 0) == 1); checked++;
    assert(expect(web::Node_get_isConnected(web::Element_as_Node(button)), false)); checked++;
    let clone = expect(web::Node_call_cloneNode(web::Element_as_Node(button), true), web::Node {});
    let clone_text = expect(web::Node_get_textContent(clone), br::Maybe<br::Text> { value: br::Text {} }); assert(clone_text.has && clone_text.value.bytes == "hello 日本語 😄tail"); ok(br::release(clone.handle)); checked++;
    let headers = expect(web::new_Headers(owner), web::Headers {});
    ok(web::Headers_call_set(headers, br::text("X-Probe"), br::text("café")));
    let header = expect(web::Headers_call_get(headers, br::text("X-Probe")), br::Maybe<br::Text> { value: br::Text {} }); assert(header.has && header.value.bytes == "café");
    assert(missing(web::Headers_call_set(headers, br::text("X-Probe"), br::text("日本語")))); ok(br::release(headers.handle)); checked++;
    register_again(); boundary_checks(); assert(start_promise() == 0);
}
