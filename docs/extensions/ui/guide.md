---
title: "UI primitives / Gandr"
description: "Use optional native buttons and disclosure components with typed callbacks and ordinary CSS."
eyebrow: "EXTENSION GUIDE"
---

# UI primitives

An optional first-party package with native browser behavior and Goose-owned application state.

## Compose the primitives

Button wraps supplied Children in a native button. IconButton additionally
requires a text label for its accessible name. Both accept a required disabled
boolean and a typed activation callback. In this bounded callback model an
activation passes integer `1` to the owning handler.

<!-- gandr:example {"ref":"ExampleUiPrimitivesPlayer"} -->

**`examples/Buttons.gsx`**

```gsx
fn App() {
    signal activations = 0;
    signal toggled = false;
    signal progress = 0;
    signal draft = "Ada";
    signal accepted = false;
    fn activated(value: i64) { activations += value; progress += value * 10; }
    fn toggle(value: bool) { toggled = value; }
    fn edited(value: string) { draft = value; }
    fn changed(value: bool) { accepted = value; }
    return (
        <main>
            <Button disabled={false} onActivate={activated}>Save</Button>
            <Button disabled={true} onActivate={activated}>Disabled</Button>
            <IconButton label="Remove" disabled={false} onActivate={activated}>
                <span aria-hidden="true">×</span>
            </IconButton>
            <ToggleButton
                pressed={toggled}
                disabled={false}
                onToggle={toggle}
            >Pin</ToggleButton>
            <ToggleButton
                pressed={toggled}
                disabled={true}
                onToggle={toggle}
            >Disabled pin</ToggleButton>
            <Switch
                label="Notifications"
                checked={toggled}
                disabled={false}
                onToggle={toggle}
            >
                Notifications
            </Switch>
            <Checkbox
                checked={accepted}
                label="Accept terms"
                disabled={false}
                onChange={changed}
            />
            <Checkbox
                checked={accepted}
                label="Disabled terms"
                disabled={true}
                onChange={changed}
            />
            <Switch
                label="Disabled notifications"
                checked={toggled}
                disabled={true}
                onToggle={toggle}
            >
                Disabled notifications
            </Switch>
            <p>Activations: {activations}</p>
            <Progress value={progress} max={100} label="Activation progress" />
            <TextField
                value={draft}
                label="Name"
                disabled={false}
                onEdit={edited}
            />
            <TextField
                value={draft}
                label="Disabled name"
                disabled={true}
                onEdit={edited}
            />
            <p>Draft: {draft}</p>
            <p>Accepted: {accepted}</p>
            <Accordion title="Details">
                <p>Native disclosure content.</p>
            </Accordion>
        </main>
    );
}
```


**`src/Button.gsx`**

```gsx
// Small native button primitive. The callback receives 1 for an activation.
// Styling is package-owned CSS and keyboard semantics stay native.
fn Button<onActivate: fn(i64)>(children: Children, disabled: bool) {
    return (
        <button
            class="gandr-button"
            type="button"
            disabled={disabled}
            onClick={() => onActivate(1)}
        >
        {children}
        </button>
    );
}
```


**`src/IconButton.gsx`**

```gsx
// An icon-only button requires an accessible label. The caller supplies the
// icon/content as Children so the primitive does not depend on an icon set.
fn IconButton<onActivate: fn(i64)>(
    children: Children,
    label: string,
    disabled: bool
) {
    return (
        <button
            class="gandr-icon-button"
            type="button"
            aria-label={label}
            disabled={disabled}
            onClick={() => onActivate(1)}
        >
        {children}
        </button>
    );
}
```


**`src/Accordion.gsx`**

```gsx
// Native disclosure primitive. details/summary provide keyboard support,
// focus behavior and state restoration without a client callback runtime.
fn Accordion(title: string, children: Children) {
    return (
        <details class="gandr-accordion">
            <summary>{title}</summary>
            <div class="gandr-accordion-content">{children}</div>
        </details>
    );
}
```


**`styles/ui.css`**

```css
/* Gandr UI primitives use ordinary CSS and semantic class names. */
.gandr-button,
.gandr-icon-button {
    border: 1px solid var(--gandr-control-border, #c8ccd2);
    border-radius: .45rem;
    background: var(--gandr-control-background, #fff);
    color: var(--gandr-control-foreground, #1d232b);
    cursor: pointer;
    font: inherit;
}

.gandr-button { padding: .55rem .9rem; }
.gandr-icon-button { display: inline-grid; padding: .55rem; place-items: center; }
.gandr-button:hover:not(:disabled),
.gandr-icon-button:hover:not(:disabled) { background: var(--gandr-control-hover, #eef1f4); }
.gandr-button:focus-visible,
.gandr-icon-button:focus-visible { outline: 2px solid var(--gandr-focus, #6b5cff); outline-offset: 2px; }
.gandr-button:disabled,
.gandr-icon-button:disabled { cursor: not-allowed; opacity: .55; }

.gandr-accordion {
    border: 1px solid var(--gandr-control-border, #c8ccd2);
    border-radius: .45rem;
    margin-block: .75rem;
    max-width: 32rem;
}
.gandr-accordion summary { cursor: pointer; font-weight: 600; padding: .65rem .8rem; }
.gandr-accordion-content { padding: 0 .8rem .8rem; }

.gandr-toggle-button,
.gandr-switch {
    border: 1px solid var(--gandr-control-border, #c8ccd2);
    border-radius: .45rem;
    background: var(--gandr-control-background, #fff);
    color: var(--gandr-control-foreground, #1d232b);
    cursor: pointer;
    font: inherit;
}
.gandr-toggle-button { padding: .55rem .9rem; }
.gandr-toggle-button[aria-pressed="true"] { background: var(--gandr-control-hover, #eef1f4); }
.gandr-switch { display: inline-flex; align-items: center; gap: .55rem; padding: .45rem .65rem; }
.gandr-switch-track { width: 2.2rem; height: 1.2rem; border-radius: 1rem; background: #aeb5bb; padding: .15rem; }
.gandr-switch-thumb { display: block; width: .9rem; height: .9rem; border-radius: 50%; background: #fff; transition: transform .15s ease; }
.gandr-switch[aria-checked="true"] .gandr-switch-track { background: var(--gandr-focus, #6b5cff); }
.gandr-switch[aria-checked="true"] .gandr-switch-thumb { transform: translateX(1rem); }
.gandr-toggle-button:focus-visible,
.gandr-switch:focus-visible { outline: 2px solid var(--gandr-focus, #6b5cff); outline-offset: 2px; }
.gandr-toggle-button:disabled,
.gandr-switch:disabled { cursor: not-allowed; opacity: .55; }

.gandr-checkbox { display: inline-flex; align-items: center; gap: .5rem; color: var(--gandr-control-foreground, #1d232b); cursor: pointer; }
.gandr-checkbox input { accent-color: var(--gandr-focus, #6b5cff); }
.gandr-checkbox:has(input:disabled) { cursor: not-allowed; opacity: .55; }

.gandr-progress {
    display: block;
    width: min(100%, 20rem);
    height: .6rem;
    margin-block: .75rem;
    accent-color: var(--gandr-focus, #6b5cff);
}
```


**`src/ToggleButton.gsx`**

```gsx
// Experimental caller-owned toggle. Native button keyboard behavior is kept;
// the callback receives the next pressed value as bool.
fn ToggleButton<onToggle: fn(bool)>(
    children: Children,
    pressed: bool,
    disabled: bool
) {
    return (
        <button
            class="gandr-toggle-button"
            type="button"
            aria-pressed={pressed}
            disabled={disabled}
            onClick={() => onToggle(!pressed)}
        >
        {children}
        </button>
    );
}
```


**`src/Switch.gsx`**

```gsx
// Experimental caller-owned switch. The explicit switch role and checked
// state make the native button understandable to assistive technology.
fn Switch<onToggle: fn(bool)>(
    children: Children,
    checked: bool,
    disabled: bool,
    label: string
) {
    return (
        <button
            class="gandr-switch"
            type="button"
            role="switch"
            aria-label={label}
            aria-checked={checked}
            disabled={disabled}
            onClick={() => onToggle(!checked)}
        >
            <span class="gandr-switch-track" aria-hidden="true">
                <span class="gandr-switch-thumb"></span>
            </span>
            {children}
        </button>
    );
}
```


**`src/Progress.gsx`**

```gsx
// Determinate progress indicator. Native progress semantics and rendering are
// retained; the caller owns the value and max signals.
fn Progress(value: i64, max: i64, label: string) {
    return (
        <progress
            class="gandr-progress"
            value={value}
            max={max}
            aria-label={label}
        ></progress>
    );
}
```


**`src/TextField.gsx`**

```gsx
// Package-owned controlled text field. The caller owns value and receives
// bounded UTF-8 updates through the existing typed string callback ABI.
fn TextField<onEdit: fn(string)>(value: string, label: string, disabled: bool) {
    return (
        <label class="gandr-text-field">
            <span>{label}</span>
            <input
                type="text"
                value={value}
                disabled={disabled}
                onInput={(event) => onEdit(event.currentTarget.value)}
            />
        </label>
    );
}
```


**`src/Checkbox.gsx`**

```gsx
// Caller-owned native checkbox using the existing bool event ABI.
fn Checkbox<onChange: fn(bool)>(
    checked: bool,
    label: string,
    disabled: bool
) {
    return (
        <label class="gandr-checkbox">
            <input
                type="checkbox"
                checked={checked}
                disabled={disabled}
                onChange={(event) => onChange(event.currentTarget.checked)}
            />
            {label}
        </label>
    );
}
```
<!-- /gandr:example -->

Enter, Space and pointer clicks use the browser's native button behavior. A
disabled button does not invoke its callback. The activation handler updates
ordinary signals in the caller; the library does not create another state model.

## Native disclosure

Accordion takes a title string and Children. The title becomes a native summary
inside details. The browser manages its open state and keyboard behavior.
This is a simple disclosure, not an application-controlled accordion group.

## Caller-owned toggles

`ToggleButton` accepts `pressed: bool`, `disabled: bool`, [`Children`](../../reference/children.md), and a
typed `onToggle: fn(bool)` callback. It exposes `aria-pressed` and sends the
next value when the native button is activated. `Switch` follows the same
contract with a canonical `checked: bool` prop, `role="switch"`,
`aria-checked`, and a required accessible `label`. Both controls use native
Enter/Space behavior and disabled suppression;
the package does not own a second state store or runtime callback registry.

## Determinate progress

`Progress(value: i64, max: i64, label: string)` emits the native
`<progress>` element. The required label supplies its accessible name while
the caller owns the integer value and maximum. This first package slice is
determinate only; it does not add a parallel meter or indeterminate API.

## Native checkbox

`Checkbox(checked: bool, label: string, disabled: bool, onChange: fn(bool))`
is a caller-owned native checkbox. The existing checkbox event ABI sends the
browser's next `checked` value to the owner's typed handler. Keyboard and
pointer behavior, checked-state updates, and disabled suppression remain native;
the package does not introduce a second state model.

## Controlled text input

`TextField(value: string, label: string, disabled: bool, onEdit: fn(string))`
is a controlled native text input. The caller owns the value and receives
bounded UTF-8 updates from the existing typed input event path. Its label is
rendered next to the input, and disabled behavior remains native; arbitrary
attribute forwarding is intentionally outside this package slice.

## Styles and source

The file picker exposes the real example, eight component sources and package
stylesheet. Styles use semantic classes, normal selectors and CSS custom-property
fallbacks for colors and focus treatment. Load the package stylesheet with the
components. This preview serves the exact stylesheet copied by the package build.

## Current integration

The package preview compiles through supported `--include` composition. Its
source and checks live in `extensions/ui`; generated outputs live under `build/`.
There is no general package import resolver or arbitrary attribute forwarding.
This package contains no React, Tailwind or JavaScript UI runtime. The
[UI overview](index.md) shows its working scope; future components are
listed on the [roadmap](../../design/burndown.md).
