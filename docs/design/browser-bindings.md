# Generated browser bindings

December 9, 2026; B080's first runnable slice. **The generator is Goose and its bindings are ordinary Goose.** They compile with the pinned Goose-to-Wasm backend; a matching JavaScript capability library calls browser APIs. This supplies a lower layer for future Gandr integration, not new GSX syntax or automatic async lowering. Existing optimized collection/site bridges remain unchanged.

## Generate and run

```sh
scripts/gbind --idl bindings/idl/dom.idl --idl bindings/idl/fetch.idl \
  --select bindings/browser.json --out build/browser_bindings
python3 scripts/check-browser-bindings.py
```

The launcher builds [the native Goose generator](../../packages/compiler/bindings.goose) when its sources change. Generation does not require Rust, Emscripten, Node or a network connection. The test orchestrator is Python, and browser conformance uses Playwright/Node on configured test port **5589**, shared sequentially with site tests. It does not run performance benchmarks.

Inputs are unmodified Webref DOM and Fetch WebIDL extracts, pinned at `1fba1bebc523233fce8c7228a6c6f7c03e42ebef`; [upstream.json](../../bindings/idl/upstream.json) records exact URLs, SHA-256 values and verified Git blob IDs. [LICENSE.webref](../../bindings/idl/LICENSE.webref) accompanies them. [browser.json](../../bindings/browser.json) selects **23 operations** and one EventListener callback signature from those definitions. It selects API use, roots, arities, aliases and lifecycle policy; it does not replace the standard signatures.

Outputs:

| File | Purpose |
| --- | --- |
| `browser.goose` | Typed handles, functions, upcasts, nullable values, callback dispatch helpers and text-Promise polling |
| `browser_runtime.goose` | Goose outcomes, owned text, scopes, diagnostics and packet encoding |
| `bindings.js` | Generated signatures/operation metadata and the factory |
| `browser-host.js` | Generic host conversions, checked calls, handles, callbacks and Promise delivery |
| `manifest.json` | Input hashes, selected operations, callback signatures and ABI schema |

The schema incorporates emitted Goose, metadata and both runtimes. The Wasm module exports a schema value that the host checks before opening its first scope. This prevents a stale JavaScript definition from silently executing different operation IDs. Validation completes before publishing outputs; invalid selections preserve previous outputs. File writes are individually atomic, not a transactional directory swap.

## Ordinary Goose use

```goose
import std;
import browser;
import browser_runtime;
namespace br = browser_runtime;

fn main() {
    let scope = br::scope();
    if scope.status != br::OK { return; }

    let document = web::document(scope.value);
    if document.status != br::OK { return; }

    let button = web::Document_call_createElement(
        document.value, br::text("button")
    );
    if button.status != br::OK {
        print(br::error_message(button.error));
    }

    br::dispose(scope.value);
}
```

[The executable DOM example](../../bindings/examples/dom.goose) also appends nodes, sets/readbacks Unicode text, registers a typed event listener, checks real DOM exceptions and polls a Response text Promise. The conformance harness provides its `#binding-root` element and loads the generated host with the generic Goose Wasm imports. This is a raw bindings example, not the final application authoring API.

The first profile lowers `undefined`/`void`, Boolean, signed/unsigned 16/32-bit integers, double/unrestricted double, DOMString/USVString/ByteString, interface handles, nullable text/handles and `Promise` of non-null text. A separate synthetic interface verifies numeric arguments/results independently of the DOM catalog. Other unions, dictionaries, sequences, enums, typedef aliases, static methods and overloads remain unsupported when selected. Unselected definitions are retained as opaque declarations/member ranges. This is a subset frontend, not a complete WebIDL parser or a generated equivalent of all `web-sys`.

Interface inheritance, partial interfaces and `includes` mixins supply members. Optional trailing arguments can be omitted by selecting an arity; the browser applies their defaults. For example, the current `setAttribute` declaration uses `(TrustedType or DOMString)`. The policy explicitly narrows argument 1 to its directly declared `DOMString` arm; a nonexistent narrowing is rejected. The original IDL remains unchanged. There is no unrestricted signature override. Unsupported/ambiguous selected declarations, invalid arities, readonly setters, helper-name collisions and unknown policy fields produce diagnostics.

## Outcomes and exceptions

`Outcome<T>` carries `status`, `error` and owned `value`. Statuses are **OK (0)**, **FAILED (1)** and **PENDING (2)**. Callers must check status before using value. A missing nullable DOM result is **OK** with `Maybe<T>.has == false`, distinct from a thrown exception. `br::some(value)` constructs a present nullable argument.

Every generated browser operation executes inside JavaScript `try/catch`; synchronous throws become FAILED outcomes before returning through Wasm. Promise rejection is recorded separately and observed through its typed poll wrapper. Errors snapshot name/message as UTF-8; they do not preserve arbitrary thrown-value identity, stack objects or all DOMException properties.

The pinned native C and direct Wasm backends cannot bind resizable enum payloads, so outcomes use structs with their only growable value field last. Diagnostics use a fixed **512-byte combined buffer**, with up to 128 bytes for the name and the remainder for the message. UTF-8 clipping respects character boundaries; `error.truncated` indicates limited/normalized diagnostics. `error_name` and `error_message` expose slices. This representation keeps successful owned text usable without root owners or a new memory model; its fixed error prefix is a cost to profile before integrating it into hot rendering paths.

Text uses owned UTF-8 byte builders, bounded to **1 MiB per transfer**. ByteString's byte-valued code-unit constraint is checked. JavaScript DOMStrings containing lone UTF-16 surrogates cannot be represented losslessly here and return BindingEncodingError, instead of silently changing their contents. Diagnostic strings can be normalized, with the truncation flag set. This does not adopt the deferred UTF-16-primary-string idea, B037.

## Browser objects, callbacks and scopes

Browser objects stay in JavaScript. Goose carries typed `Handle { scope, id }` values. The host checks receiver classes, nullability, argument types, integer ranges and scope membership. IDs are monotonic and not reused within a scope; host IDs are coordinated within the JavaScript realm. Handle tokens are capabilities for this host instance, not portable serialized state or security credentials against code running in the same realm.

Returned object handles are scope-owned. Release them explicitly when finished, or dispose the scope. Handle equality is token equality, not a guarantee of JavaScript object identity; two reads can produce separately owned handles for the same object. Cross-scope arguments are rejected in this slice. Default bounds are 32 scopes, 1,024 handles per scope, 256 listener registrations per scope and 64 synchronous result tickets. Generated wrappers release their result tickets automatically. Invalid ABI/ticket use is a programming error, not a recoverable browser exception.

Goose v1 function values are static and cannot escape. Consequently the example supplies a single exported `binding_callback(kind, code, scope, argument)` dispatcher and calls the generated `dispatch_EventListener` helper with its ordinary Goose handler. Callback creation supplies a runtime registration code for selecting application state. The generated event argument is borrowed for that synchronous call and invalidated afterward. Closure capture and automatic dispatcher generation are future compiler work.

The selection's `cleanup: "removeEventListener"` explicitly pairs registration with removal. The generator checks that the cleanup method exists and has compatible selected parameters; it does not guess resource ownership from API names. Registration retains the callback until removal/disposal; attempting to release a registered callback fails. Scope disposal invalidates handles and removes all tracked listeners. It does **not** remove created DOM nodes or roll back earlier browser side effects. Cleanup errors are reported after attempting all removals and invalidating the scope.

Nested callbacks and synchronous callback reentry from a host call are rejected/reported before entering Wasm. The first supported callback slice is one non-null interface argument and void return, suitable for the demonstrated EventListener. A throw/trap after entering a Wasm callback may bypass Goose cleanup: the host is poisoned, its scopes are disposed, and further use is rejected. There is no claim of native exception unwinding, recoverable Wasm traps or general callback reentrancy.

## Promise boundary

Generated `Promise_USVString` handles and `_poll` return typed OK/FAILED/PENDING outcomes. Rejection handlers are attached immediately. Released/disposed promises ignore late completions. Disposal cancels delivery, **not the external operation itself**; browser work needs its own cancellation API.

This is raw browser interop. It does not integrate Promise completion with the [B003 typed task API](task-api.md), automatically suspend Goose functions, wire reactive signals or implement GSX async lowering. Reuse those task/ownership foundations when adding that adapter, rather than treating polling as the final Gandr authoring model.

## Evidence and remaining work

[Conformance results](../../results/browser-bindings-checks.json) record **24 browser checks and 16 generator CLI checks**. They cover the generated Wasm in Chromium and Firefox: real DOM calls/errors, Unicode/nullability, scalar conversions, callback dispatch/cleanup/borrow expiry/reentry, callback-trap poisoning, text-Promise pending/success/rejection/synchronous throw/late disposal, malformed ABI packets, stale handles, capacity/schema guards and stable host counts across 1,000 text reads. CLI checks cover deterministic generation and rejected selections preserving outputs. Native Goose builds the generator; this report is not native browser-runtime execution, sanitizer coverage or a performance comparison.

Follow-ups: broader WebIDL grammar/types and overload resolution, typedef resolution, richer callback shapes and automatic dispatch/closure lowering, a B003 Promise adapter, browser compatibility metadata, exact thrown-value handling and measured error-layout/host overhead. The generator currently emits only selected operations and required handle/base types; it does not ship the entire browser catalog into an application.
