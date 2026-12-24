---
title: "Forms / Gandr reference"
description: "The bounded select, radio and submit contract."
eyebrow: "DOM REFERENCE"
---

# Forms

Use value and checked properties with typed change events; submit through a local signal-writing handler.

## Single select

Use `value={selection}` on `select`, direct `option` children with static string
values, and `onChange={(event) => selection = event.currentTarget.value}`.
Initial native HTML selects the matching option. Later commits update the DOM
value property. Multi-select, option groups and dynamic options are not supplied.

## Focus and blur

Static `input`, `textarea`, `select` and `button` elements may use
`onFocus={() => ...}` and `onBlur={() => ...}`. These handlers take no event
payload; their ordinary signal writes are staged and committed by the existing
event scheduler, including the bounded async-component profile. Typed focus
payloads, keyed rows and collections remain rejected. The source-backed preview is the catalog example
`examples/forms/Focus.gsx`:

<!-- gandr:example {"ref":"ExampleFocusEventsPlayer"} -->

**`examples/forms/Focus.gsx`**

```gsx
fn App() {
    signal focused = false;
    signal touched = false;
    return (
        <main>
            <label>Name</label>
            <input
                type="text"
                onFocus={() => focused = true}
                onBlur={() => { focused = false; touched = true; }}
            />
            <p>Focused: {focused}</p>
            <p>Touched: {touched}</p>
        </main>
    );
}
```
<!-- /gandr:example -->

## Radio groups

Use a static `type="radio"`, a shared `name`, an explicit string `value` and a
boolean `checked` expression. A named onChange event exposes currentTarget.value.
The host delivers only the checked option's value; Goose owns the staged write
and dependent checked-property updates. Native HTML includes checked only when
true. See the [complete example](../../examples/forms/Preferences.gsx).

## Submission

`form` accepts `onSubmit={() => ...}` with the existing synchronous signal-writing
handler syntax. The host prevents native navigation before dispatching that
handler. Native constraint validation runs first; invalid required fields do not
produce a submit event. A `type="submit"` button or Enter uses this path.
There is no submit-event object, FormData API or automatic server call in this
slice. Other in-form actions should use `type="button"`.

Boolean `required` follows presence/absence semantics, like disabled. Field values
use existing bounded256-byte UTF-8 owned storage and the existing typed text ABI.
Form pages have manifest17 / forms-v1 and a distinct schema marker; other profile
formats are unchanged. Existing text and checkbox authoring forms remain.

## Scope

Default static components only. Async/keyed/collection controls, dynamic options,
files, native reset synchronization, domain validation and server mutations are
outside this profile. No new bidirectional binding alias or reactive resource API.
The [Learn guide](../learn/building/forms.md) includes the runnable source-backed player.


## Textarea

Use `textarea value={text}` with `onInput={(event) => text = event.currentTarget.value}` in the default synchronous profile. The value is bounded owned UTF-8 text. Author its initial content through the value binding; do not also supply textarea children. See the [controlled multiline example](../../examples/reactivity/TextArea.gsx).


## Keyboard keys in text controls

Use `onKeyDown={(event) => lastKey = event.key}` on a supported text input or textarea. The key is bounded owned UTF-8 text, including named keys such as Enter and Escape. Reading a key does not prevent native typing or other browser defaults.

<!-- gandr:example {"ref":"ExampleKeyboardPlayer"} -->

**`examples/reactivity/Keyboard.gsx`**

```gsx
fn Keyboard() {
    signal lastKey = "";
    return (
        <main>
            <label>Last key
                <input onKeyDown={(event) => lastKey = event.key} />
            </label>
            <p>{lastKey}</p>
            <button onClick={() => lastKey = ""}>Reset</button>
        </main>
    );
}
fn App() { return (
        <Keyboard />
    );
}
```
<!-- /gandr:example -->

This slice exposes key text only. Modifier/code fields, preventDefault authoring and keyed/async/collection handlers are not supported here.

## Number inputs

Static default components and private static async-view components may use a
number input through the existing controlled text path:

```gsx
fn App() {
    signal amount = "";
    return <input type="number" value={amount}
        onInput={(event) => amount = event.currentTarget.value} />;
}
```

`event.currentTarget.value` remains a bounded UTF-8 string. Empty, signed and
decimal values are not coerced to `i64` or floating point, and Gandr does not
expose `valueAsNumber` or add a numeric binding. Number `min`, `max` and `step`
must be static string literals; `required` keeps its existing boolean
attribute contract. Validation remains browser-owned rather than domain/server
validation. Browsers may sanitize invalid numeric DOM assignments according to
HTML rules. `onKeyDown` continues to expose only the existing `event.key`
string payload; it does not read the numeric control value or add a keyboard
ABI. Keyed, collection and dynamic controls remain unsupported here;
focused number-input native/Wasm and Chromium/Firefox proofs pass.

## Async component focus

Focus and blur use the same owner event dispatch and component-generation checks
as clicks. A synchronous source write outside the compiler-known transitive async
dependency set retains pending requests, their deadlines and ready-state flags.
Reverting a local write to its published value also keeps the request. Dependent
input changes retain normal cancellation and stale-result rejection.

The [async focus example](../learn/building/forms.md#focus-while-async-data-loads)
shows this with a retained settings read. This does not add typed focus event
objects, keyed focus support or general async form submission.

## Keyboard input with async data

A static async component can use a typed key handler. The key is ordinary
bounded UTF-8 text; it can drive an async function just like another string
source. Typing remains a native browser action. The component's key/result text
publishes together when the corresponding async result becomes ready.

<!-- gandr:example {"ref":"ExampleAsyncKeyboardPlayer"} -->

**`examples/async_keyboard/Component.gsx`**

```gsx
fn App() {
    signal lastKey = "";
    signal response = keyLength(lastKey);

    return
    <section>
        <input onKeyDown={(event) => lastKey = event.key} />
        <p>Key: {lastKey}</p>
        <p>Response: {response}</p>
    </section>
    ;
}
```

**`examples/async_keyboard/Functions.gsx`**

```gsx
extern async fn fetchNumber(id: i64) -> i64;

async fn keyLength(key: string) -> i64 {
    return fetchNumber(key.len);
}
```

**`examples/async_constants/capabilities.goose`**

```goose
namespace constant_model_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = []; format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
```

<!-- /gandr:example -->

Focus the preview's input, type a letter, then press Enter. The letter remains
in the control; Enter appears as the key's name. The teaching backend returns
the key's UTF-8 byte length. The preview resumes a completed native snapshot
built ahead of time, then makes real requests when the key changes. This is not
per-request async server rendering.

Only `event.key` is exposed here. The existing 256-byte text bound and typed
payload checks apply. This does not add event modifiers, prevent-default,
keyed/collection controls or an IME authoring API. Input and key handlers can
share one text control and retain unrelated pending work.

## Submit an async form

Keep the edited value separate from the submitted value when typing should not
start a request. A no-argument `onSubmit` handler copies the committed query into
the submitted source. Its async dependent then starts through the ordinary task
runtime. Gandr prevents the form's default navigation after a valid submission.

<!-- gandr:example {"ref":"ExampleAsyncSubmitPlayer"} -->

**`examples/async_submit/Component.gsx`**

```gsx
fn App() {
    signal query = "";
    signal submitted = "";
    signal response = submittedLength(submitted);

    return
    <section>
        <form onSubmit={() => submitted = query}>
            <input
                value={query}
                onInput={(event) => query = event.currentTarget.value}
                required
            />
            <button type="submit">Search</button>
        </form>
        <p>Submitted: {submitted}</p>
        <p>Response: {response}</p>
    </section>
    ;
}
```

**`examples/async_submit/Functions.gsx`**

```gsx
extern async fn fetchNumber(id: i64) -> i64;

async fn submittedLength(query: string) -> i64 {
    return fetchNumber(query.len);
}
```

**`examples/async_constants/capabilities.goose`**

```goose
namespace constant_model_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = []; format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
```

<!-- /gandr:example -->

Try Search with an empty input: native `required` validation blocks submission.
Typing updates the local query without refetching. Search or Enter submits the
query, and its matching response publishes coherently. Changing the query alone
does not change the already submitted value. In this teaching example, the
backend returns the submitted text's UTF-8 byte length.

These are native browser validity checks, not domain or server validation.
The no-argument handler has the same staged-write/committed-read behavior as
other events. This does not add form serialization, files, native reset
synchronization, domain validation or a server mutation API. Keyed/collection
form ownership remains outside this slice. The preview starts from a build-time
completed native snapshot, then performs real client-triggered requests; it is
not per-request async server rendering.
