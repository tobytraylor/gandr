---
title: "Conditional classes / Gandr"
description: "Select CSS class names with boolean signals and keep stylesheet rules static."
eyebrow: "BUILDING APPS"
---

# Conditional classes

Use a class object to turn semantic CSS classes on and off with ordinary signal reads.

## Let state choose classes

An inline [`class`](../../reference/class.md) object maps literal class names to boolean expressions. A true
condition includes the class; a false condition leaves it out. Read signals by
name, just as you do in text and other reactive expressions.

<!-- gandr:example {"ref":"ExampleConditionalClassesPlayer"} -->

**`ConditionalClasses.gsx`**

```gsx
// Solid-style conditional classes. Object keys are class tokens and values
// are Goose booleans; the compiler emits one retained class binding per key.
fn App() {
    signal active = false;
    signal disabled = true;
    return (
        <section>
            <button
                class={
                    [
                        "base",
                        { "active highlighted": active, disabled: disabled }
                    ]
                }
                onClick={() => { active = !active; disabled = !disabled; }}
            >
                Toggle classes
            </button>
        </section>
    );
}
```


**`conditional-classes.css`**

```css
.base {
    padding: .8rem 1.2rem;
    border: 2px solid #667085;
    border-radius: .6rem;
    background: #182230;
    color: #f8fafc;
    cursor: pointer;
}

.base.disabled { opacity: .65; }
.base.active { background: #234f39; }
.base.highlighted { border-color: #6ce9a6; }
```
<!-- /gandr:example -->

The Code tab shows the real source that produces the Preview. Change the signals
and inspect the element: stylesheet definitions stay static while class membership
changes at the normal reactive publication boundary.
The example's `disabled` class is visual styling; the native `disabled` attribute
is a separate control over button behavior.

## Keep base classes

Use a class array to combine ordinary static class strings with conditional
objects. Nested arrays use the same model. Quoted keys can contain hyphens or
multiple space-separated classes. Conditions use Goose `bool` values rather than
implicit numeric or string truthiness.

This follows [Solid 2's class model](https://docs.solidjs.com/reference/solid-web/jsx-properties/class/),
adapted to Gandr's bare signal reads and static types. Gandr does not use a
separate `classList` attribute or `class:` directive.

## Render and resume

The server emits the initial classes from the same state used by browser Wasm.
Resumption retains that HTML; subsequent updates change the affected class tokens.
Staged writes become visible with the ordinary flush/microtask rules.

The initial compiler slice uses inline objects/arrays with literal class names
in the default synchronous profile. It does not check that a stylesheet declares
each class or that an ancestor supplies a required CSS custom property.

Read the [class reference](../../reference/class.md) and [styling guide](styling.md).
