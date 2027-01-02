---
title: "Forms / Gandr"
description: "Text fields, textareas, selects, radio groups and form submission."
eyebrow: "BUILDING APPS"
---

# Forms and submission

Keep field values in signals and handle submission through the ordinary staged event model.

## A working preferences form

The [live example](../../../examples/forms/Preferences.gsx) combines a text field, single select and
radio group. The current values and the submitted values are separate signals.
This is the actual compiled source:

<!-- gandr:example {"ref":"ExampleFormsPlayer"} -->

**`examples/forms/Preferences.gsx`**

```gsx
fn FormsDemo() {
    signal name = "Toby";
    signal plan = "pro";
    signal contact = "email";
    signal savedName = "";
    signal savedPlan = "";
    signal savedContact = "";
    signal submissions = 0;
    return (
        <main>
            <h1>Preferences</h1>
            <form
                onSubmit={
                    () => {
                        savedName = name;
                        savedPlan = plan;
                        savedContact = contact;
                        submissions++;
                    }
                }
            >
                <label>Name<input
                        type="text"
                        name="name"
                        required={true}
                        value={name}
                        onInput={(event) => name = event.currentTarget.value}
                    />
                </label>
                <label>Plan<select
                        name="plan"
                        value={plan}
                        onChange={(event) => plan = event.currentTarget.value}
                    >
                        <option value="basic">Basic</option>
                        <option value="pro">Pro</option>
                    </select>
                </label>
                <fieldset>
                    <legend>Contact</legend>
                    <label><input
                            type="radio"
                            name="contact"
                            value="email"
                            checked={contact == "email"}
                            onChange={
                                (event) => contact = event.currentTarget.value
                            }
                        />Email</label>
                    <label><input
                            type="radio"
                            name="contact"
                            value="sms"
                            checked={contact == "sms"}
                            onChange={
                                (event) => contact = event.currentTarget.value
                            }
                        />SMS</label>
                </fieldset>
                <button type="submit">Save preferences</button>
                <button
                    type="button"
                    onClick={
                        () => {
                            name = "Goose";
                            plan = "basic";
                            contact = "sms";
                        }
                    }
                >Use defaults</button>
            </form>
            <p>Submissions: {submissions}</p>
            <p>Saved name: {savedName}</p>
            <p>Saved plan: {savedPlan}</p>
            <p>Saved contact: {savedContact}</p>
        </main>
    );
}
```
<!-- /gandr:example -->

## Text fields and textareas

Bind `value` to a signal and write the next value from
`event.currentTarget.value` in `onInput`. In this example, both controls
share a signal, so editing either updates the other and the message.

<!-- gandr:example {"ref":"ExampleTextInputsPlayer"} -->

**`examples/text/TextInputs.gsx`**

```gsx
fn TextInputsDemo() {
    signal text = "Gandr";
    signal message = text == "" ? "Enter some text": text;
    return (
        <main>
            <label>Text
                <input
                    type="text"
                    value={text}
                    onInput={(event) => text = event.currentTarget.value}
                />
            </label>
            <label>Notes
                <textarea
                    value={text}
                    onInput={(event) => text = event.currentTarget.value}
                />
            </label>
            <p>{message}</p>
            <button onClick={() => text = ""}>Clear</button>
        </main>
    );
}
```
<!-- /gandr:example -->

The same binding works with text and search inputs. The bridge waits for IME
composition to finish, preserves selection on a controlled write, and skips
equal writes. Text over 256 UTF-8 bytes is rejected without publishing a
partial value. A rejected edit can stay visible in the edited field until
the next accepted or controlled write. See the [form reference](../../reference/forms.md)
and the [multiline example](/learn/examples/text-inputs#textarea).

## Focus and touched state

The bounded synchronous DOM-events increment adds no-argument `onFocus` and
`onBlur` handlers for static focusable controls. Writes are staged through the
same microtask commit used by other events, so the focused and touched signals
update without replacing the input node. The live preview and displayed source
come from the catalog entry for the actual `examples/forms/Focus.gsx` file:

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

## Edit and save

Select Preview, change the name, choose a plan and select a contact method.
**Save preferences** snapshots the current committed values into local signals.
The page stays open. Pressing Enter in the name field follows the same native
form submission path. Clearing the required name prevents submission through
browser constraint validation.

An authored `onSubmit={() => ...}` owns client-side submission, so Gandr prevents
the form's native navigation automatically. It does not send an HTTP request.
Forms without a handler retain native browser behavior. Explicit [server actions](server-actions.md) use a separate profile
for backend writes; they are not rerunnable async signal reads.

## Read values from the typed target

Text inputs use `onInput`; selects and radios use `onChange`. Both receive
`event.currentTarget.value` as bounded owned text. Radio changes are delivered
for the newly checked option. Radio `name` defines the native group, `value`
identifies its option, and `checked={...}` reflects signal state.

A select owns one string `value` and direct static `option` children with explicit
string values. Native rendering marks the matching option selected, even when
it is not first. Browser updates write the select's value property.

## Write signals to update controls

Choose **Use defaults**. The handler assigns ordinary source signals; the
compiler updates the text value, selected option and radio properties. This
button has `type="button"`, so it does not submit the form. Writes still commit
at the normal microtask boundary; event reads use committed values.

The example's saved values are local and disappear on reload. It demonstrates
form behavior, not persistence or a backend mutation.

## Focus while async data loads

No-argument focus and blur handlers also work in async components. A focus
write outside the async read's dependencies keeps that request running. While
its refresh is pending, the component retains the prior coherent view; queued local
writes publish with the completed result. A new dependent input still cancels
superseded work and rejects its late response.

This example reuses the settings function and capability adapter from the
[fixed-input async example](../concepts/async.md#fixed-arguments).

<!-- gandr:example {"ref":"ExampleAsyncFocusPlayer"} -->

**`async_focus/Component.gsx`**

```gsx
fn App() {
    signal focused = false;
    signal settings = loadSettings(7, true);
    return (
        <section>
            <label>
                Notes
                <input
                    onFocus={() => focused = true}
                    onBlur={() => focused = false}
                />
            </label>
            <p>{focused ? "Editing": "Idle"}</p>
            <p>Settings: {settings}</p>
            <button onClick={() => refresh(settings)}>Reload settings</button>
        </section>
    );
}
```

**`async_constants/Functions.gsx`**

```gsx
extern async fn fetchNumber(id: i64) -> i64;

async fn loadSettings(id: i64, enabled: bool) -> i64 {
    let value = fetchNumber(id);
    return enabled ? value: 0;
}
```

**`async_constants/capabilities.goose`**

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

The preview starts from native output generated at build time. Clicking
**Reload settings** makes the controlled backend request; moving focus does not
start another request. Keyed-row focus handlers and general focus event payloads
remain outside this slice.

## Current scope

This slice supports the default static profile, single selects with direct
static options, string radio values, submit buttons/Enter and boolean `required`.
Multi-select, dynamic options, keyed controls, async form submission, files,
native reset/state adoption and general FormData are outside the form-submission profile. Explicit server writes are
covered separately by the action profile. Broader
validation policies and hardening are deferred while the functional path grows.

See [the form reference](../../reference/forms.md) and [checkboxes](checkboxes.md).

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
