# Number inputs

Status: qualified in focused native/Wasm and Chromium/Firefox proofs.

The bounded number-input extension reuses the existing controlled text-input
path. A static default component or private static async-view component may use
`<input type="number">` with `value`, `onInput`, and `onKeyDown`. `onInput`
reads `event.currentTarget.value`; `onKeyDown` retains the existing
`event.key`-only string payload. The value is an owned UTF-8 string: empty values, signs, decimal points and the browser's
lexical representation are preserved as strings. No `valueAsNumber`, floating
point conversion, numeric coercion or new `bind:` syntax is introduced.

```gsx
fn App() {
    signal amount = "";
    return <input type="number" value={amount}
        min="0" max="100" step="0.5"
        onInput={(event) => amount = event.currentTarget.value} />;
}
```

The existing 256-byte UTF-8 payload and publication rules remain in force.
`min`, `max` and `step` must be static string literals; `required` retains its
existing boolean-attribute contract. These attributes retain native HTML
constraint-validation semantics; they are not domain or server validation and
do not change the stored string. Browsers may sanitize invalid programmatic number assignments
according to the platform; Gandr does not add a second sanitizer or numeric
validator. See the [MDN number input reference](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/input/number)
and the [HTML number-state specification](https://html.spec.whatwg.org/multipage/input.html#number-state).

Dynamic, keyed and collection controls remain outside this increment. The source-backed default and private async-view examples are
`examples/forms/NumberInput.gsx`, `NumberInputAsync.gsx` and
`number_input_functions.gsx`, with the canonical async capability module.
`tests/number_input.py` builds actual native SSR images and both Wasm clients.
`tests/number_input_browser.mjs` and `number_input_async_browser.mjs` pass in
Chromium and Firefox. They observe Goose-rendered values after empty, signed
and decimal edits; native required/range/step submission blocking; a focused
controlled property update; key-only keyboard input; browser sanitization;
async no-refetch resumption, captured string submission and disposal with late
completion suppression. Exact JSON rejection locations and complete prior
output preservation are checked separately. Files, valueAsNumber and dynamic
number constraints remain rejected. Evidence is under
`build/dec23-release/B012/`; no full-suite or installed SDK claim applies. The planned source group is
`examples/forms/NumberInput.gsx`, `examples/forms/NumberInputAsync.gsx`,
`examples/forms/number_input_functions.goose` and
`examples/async/capabilities.goose`.

## Reuse assessment

December23 review checked Awesome Goose and Goose Index. No listed library
supplies this compiler-owned controlled-input/string-frame boundary. Reuse
Gandr's existing UTF-8 event packet, SSR value binding and generic DOM property
bridge; the browser supplies number sanitization and constraint validation.
No package, numeric codec or JavaScript application model was added.

## Final registered evidence — December 24

The registered `--number-input-only` run rechecked the private async-view
keyboard and native constraint behavior in Chromium and Firefox. It covers
`event.key`, empty/signed/decimal string edits, required/range/step validity,
captured string submission, coherent async completion and disposal. Evidence:
`build/dec24-three-hour/B012-final-registered.log` and the retained browser
receipts under `build/b012-number-input/`. This confirms the bounded number
contract only; it does not add numeric coercion, domain validation or broader
form ownership.
