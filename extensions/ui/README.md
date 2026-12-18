# Gandr UI

Separate first-party UI subproject. The first bounded implementation supplies
`Button`, `IconButton`, native disclosure `Accordion`, controlled `TextField`, and experimental
caller-owned `ToggleButton`/`Switch` controls, and determinate `Progress` in
`src/`, with
ordinary CSS in `styles/ui.css`.

Build the actual [component example](examples/Buttons.gsx), whose owner defines
the typed callbacks, through the package build:

```sh
python3 extensions/ui/build.py
```

The current builder supplies package components using the public compiler's
explicit `--include` inputs. It does not provide an `@gandr/ui` import resolver.
The [source components](src/) and their ordinary CSS remain reusable inputs.


`Button` uses a native `<button>`, accepts typed `children`, a `disabled` flag,
and a typed `onActivate: fn(i64)` owner callback. An enabled activation sends
`1`; keyboard Enter/Space therefore use the browser's normal button behavior,
while disabled buttons do not dispatch. `IconButton` has the same callback
contract and requires an accessible `label` plus caller-supplied children.
`Accordion(title, children)` uses native `<details>/<summary>` disclosure and
does not introduce a second callback runtime. `ToggleButton` uses
`aria-pressed`; `Switch` uses a canonical `checked: bool` prop with
`role="switch"`, `aria-checked`, and a required
accessible label. Both use typed `fn(bool)` callbacks, native Enter/Space
activation, and native disabled suppression. These controls are intentionally
bounded: state remains owned by the caller, with no general attribute
forwarding or import resolver yet, and this is not a complete headless suite.
`Progress(value, max, label)` is the single determinate progress primitive;
it emits native `<progress>` with integer value/max semantics and a required
accessible label. Indeterminate progress and alternate meter APIs are not part
of this slice.
`Checkbox(checked, label, disabled, onChange)` is a caller-owned native checkbox.
It uses the existing checkbox `onChange` ABI and sends a typed `bool` to the
owner, preserving native keyboard behavior and disabled suppression without a
second event protocol.
`TextField(value, label, disabled, onEdit)` is a controlled native text input.
The caller owns the current string and receives bounded UTF-8 updates through
`onEdit: fn(string)`. It preserves native input and disabled behavior and does
not add arbitrary attribute forwarding or a second event ABI.

Styles are static package-owned CSS with semantic classes and custom-property
fallbacks. No React, Tailwind, Sass/Less, shadcn compatibility layer or
JavaScript UI runtime is required. Conditional object-form `class` is supplied by the core GSX compiler; these
primitives use static classes and package CSS. The source-backed example also
shows enabled and disabled Checkbox instances and the owner's `accepted` value.

The package's source-backed example is `examples/Buttons.gsx`. Generated
outputs belong under `build/packages/ui/`. `build.py` also emits
`ui_example_page.goose`, a native server module with `/ui-primitives`,
`/ui-primitives.wasm`, `/ui-primitives.css`, and `/solid-bridge.js` routes.
After the parent reactor mounts that module, run
`node extensions/ui/tests/browser.mjs` (or set `GANDR_UI_URL`) for the focused
Chromium keyboard/callback/disclosure check. The native build check and Wasm
header check are available immediately with `python3 extensions/ui/tests/check.py`.
