---
title: "Gandr UI / Extensions"
description: "Optional native controls with typed callbacks and ordinary CSS."
eyebrow: "EXTENSIONS / UI"
---

# Gandr UI

Optional extension: native buttons, typed activation callbacks, caller-owned toggles, checkboxes and text, native progress and an accordion, with package-owned CSS.

## Native behavior, ordinary CSS

Button and IconButton preserve native keyboard activation and disabled behavior. IconButton requires an accessible label. ToggleButton and Switch use caller-owned bool state and typed callbacks; Switch requires an accessible label. Checkbox preserves native checked/change semantics and caller-owned bool state. TextField uses a labeled native input and a typed text callback. Progress uses native value/max semantics. Accordion uses native details and summary elements.

## Try the package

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

[Read the package guide →](guide.md)

## Current scope

The package uses supported compiler includes for composition. General package imports, arbitrary attribute forwarding and a complete headless component suite are outside this slice.

For the broader component-library direction, see the [UI package roadmap](../../design/burndown.md).
