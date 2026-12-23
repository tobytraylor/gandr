# DOM and forms: first checkbox slice (B012)

Implemented bounded slice, December 11, 2026. This document records the
current contract; text and general forms remain pending.

## Scope

The first form control should be a native checkbox in the default synchronous
GSX profile:

```gsx
fn App() {
    signal agreed = false;
    return (
        <label>
            <input type="checkbox" checked={agreed}
                onChange={(event) => agreed = event.currentTarget.checked} />
            Accept terms
        </label>
    );
}
```

This is intentionally the smallest useful DOM/form step. The preceding
paragraphs are the historical December 11 checkbox-only slice; they do not
describe the later B151–B153 controls documented below. At that checkpoint,
general text input, selects, radios, textarea, submit/default prevention,
validation, files and form serialization remained outside the slice.

## Authoring and browser semantics

Use the existing `onClick` arrow-handler convention for the new `onChange`
event. The handler receives one typed event value; there is no new two-way
`bind:` alias. Solid's current guidance uses `event.currentTarget.checked` for
checkboxes and distinguishes `onInput` from `onChange`; its current state
management guidance also treats URL/server state separately from local form
state. [Solid events and inputs](https://docs.solidjs.com/tutorial/events/),
[Solid `on*`](https://docs.solidjs.com/reference/jsx-attributes/on_), and
[Solid state management](https://docs.solidjs.com/guides/state-management/)
are the references.

`checked={signal}` is a stateful DOM property, not an HTML string attribute.
The native SSR output should include the boolean `checked` attribute only when
the initial value is true. Client updates should assign the element's
`checked` property and must not emit `checked="false"`. This preserves browser
form semantics and avoids the controlled-input overwrite problem described by
Solid's `UNCOMMITTED_INPUT_OVERWRITTEN` diagnostic.

The corresponding Leptos pattern is `prop:checked=signal` plus
`on:change:target=...checked()`: properties control the current DOM value while
the event reads the correctly typed target. Leptos also warns that event
handlers run after the view is mounted and that ownership determines listener
cleanup. [Leptos forms](https://book.leptos.dev/view/05_forms.html),
[Leptos effects/events](https://book.leptos.dev/reactivity/14_create_effect.html).

## Compiler and ABI proposal

1. Parser accepts `onChange={event => ...}` only on an `input` whose static
   `type="checkbox"` is present. Missing `type`, dynamic type, another element,
   `onInput`, unsupported event names and async/collection-profile use fail with
   source-located diagnostics. A checkbox handler must consume the checked
   payload; an event with no payload is rejected rather than silently treating
   missing data as false.
2. Lowering adds a payload-bearing event instruction while reusing the existing
   event stream and owner metadata. The generated exports remain explicit:
   `event(id)` for existing no-payload clicks, `event_scoped(id,generation)` for
   existing owned clicks, plus `event_checked(id, checked:i32)` and
   `event_checked_scoped(id, generation, checked:i32)` for this slice. A future
   general event ABI can replace these names only with a schema/version bump.
3. The host bridge reads `event.currentTarget.checked` from the delegated
   checkbox listener, converts it strictly to integer `0` or `1`, and calls the
   matching generated export. It must not read an arbitrary bubbling target.
   Missing/invalid target or non-checkbox payload is a host error, not false.
4. Lowered event actions place the bool payload in the existing event binding
   environment. Assignment uses the current staged-write rules: the handler can
   stage `agreed = event.currentTarget.checked`; committed reads remain
   committed until the normal event flush, and `flush()` keeps its existing
   explicit publication behavior. A checked event cannot write another type.
5. Scoped events retain the generated owner and generation guard. Disposal,
   stale keyed generations and an inactive owner reject the event before it can
   stage a write. This historical checkbox ABI section did not claim keyed-row
   support merely because the generic event path existed. The later bounded
   default-profile keyed-checkbox slice is documented and tested separately;
   async/keyed combinations and collection checkbox use remain outside that
   slice; the separate static async-checkbox profile has its own qualification.

## Property binding and activation

The generated initial HTML is complete and contains the true `checked` presence
when appropriate. Resumption copies the validated state image and must produce
zero initial property writes, as with existing text bindings. The first signal
publication may update `element.checked` if its value differs; DOM writes occur
before effects. Activation and unrelated source updates preserve existing DOM
edits without adopting them as signal state. A subsequent explicit source write
is authoritative; replay/adoption of events before activation remains B021.

The DOM bridge exposes a mechanical `host_property(id,"checked",bool)`
operation, distinct from attribute writes. Reusing `setAttribute("checked", "false")` is incorrect. The generated
binding metadata must identify the node/property and owner; equal values should
not create a browser write.

## Verification and remaining limits

`tests/checkbox_events.py` checks unsupported element/event/type/profile cases,
including a valid collection fixture. Its historical rejection cases do not
override the later bounded default-profile keyed-checkbox example.
`tests/checkbox_events.mjs` compiles the real canonical example, executes native
and Wasm state parity, true/false SSR, staged checked payloads, invalid/missing/
wrong-kind payload rejection, retained pending writes and disposal. Chromium and
Firefox verify initial zero property writes, keyboard changes, controlled button
updates and a user edit before activation surviving an unrelated source update.
A subsequent explicit source write is authoritative: the host must apply it,
not compare against the old SSR attribute and suppress it. Evidence is retained
in `build/checkbox-events/evidence.json`.

Gandr does not currently replay or adopt preactivation events into state (B021).
The existing DOM edit is retained until an actual change or source publication
updates that binding. Keyed checkbox handlers, independent dynamic owners,
async/collection event lowering, string inputs and general forms remain pending.
The browser bridge supplies checked property writes and typed event delivery;
Goose owns reactive values, binding dependencies and publication order.

## B151–B153 forms extension

The earlier restrictions are historical. The current default profile also has
bounded owned text/search inputs and textarea (B137/B138), single select with
static direct option children, string-valued named radio groups and local form
submission. Select value uses the existing text-property ABI; option selection
is generated for native HTML. Radios use checked properties and typed text change
payloads only when checked. onSubmit takes the existing no-argument signal-writing
handler and automatically prevents browser navigation; native required validation
runs before submit. There is no implicit server request/mutation or FormData API.

Form pages use manifest17/forms-v1 and a distinct schema marker. Default text and
checkbox profiles keep their formats. New form controls reject async/keyed/
collection use. Native reset synchronization, dynamic/multiple options, files,
general validation, persistence and server mutations remain open. Normal-path
verification is tests/forms.py, forms.mjs and forms_browser.mjs; further hardening
is B150. Actual source: examples/forms/Preferences.gsx; live /forms and
/examples/forms; Learn /docs/building/forms; Reference /docs/reference/forms.

Functional completion evidence: seven native/executed-Wasm checks and eight
Chromium/Firefox observations cover initial SSR values, edits, controlled source
updates, submit buttons/Enter, required validation and exact source/live previews.
No full suite, new sanitizer campaign or timing run was performed. Existing
publication checks were reused; additional forms hardening is B150.

## Static async form submission — December18

The current async-view profile accepts component forms with ordinary no-argument
onSubmit handlers and supported controls' native required attribute. Keep the
async owner/serialization profile rather than enabling the synchronous forms
profile. The browser submit adapter reuses the existing checked component-event
dispatch; browser validity prevents invalid native submit and the valid handler
prevents navigation. Author separate edited/submitted sources when only submit
should start the read. Ordinary committed reads/staged writes still apply.

examples/async_submit has native/Wasm conformance and Chromium/Firefox proof for
empty required input, editing without requests, valid button/Enter submission,
matching result publication and no navigation. Required is browser validation,
not server/domain validation. Files, form serialization, domain policies, reset
synchronization, mutations and keyed/collection ownership remain outside this
increment. The teaching preview uses a build-time native completed snapshot,
not per-request async SSR. Reuse existing bridges after the directory review;
no second JavaScript form state model or dependency is added.
