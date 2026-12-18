---
title: "class / Gandr"
description: "Static class strings and reactive boolean class objects."
eyebrow: "DOM REFERENCE"
---

# class

Declare CSS classes with a string, an inline boolean object, or an array combining them.

## Class values

A static string declares ordinary classes. An inline object associates a literal
class name with a Goose boolean expression. An array combines static strings,
conditional objects and nested arrays.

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

Object keys can be identifiers or quoted strings. Quoted keys support hyphenated
names and groups of class tokens. Signal reads establish reactive dependencies;
conditions must have boolean type.

## Publication

Native rendering and browser updates use the same conditions. Browser updates
toggle affected class tokens after staged values commit. The initial resumed
HTML already has its correct classes.

## Supported scope

This is the default synchronous GSX compiler's inline class-value slice.
Dynamic keys and arbitrary runtime class maps are outside this contract.
Class tokens must be distinct within one composed class value; overlapping
base strings or object keys receive a diagnostic in this initial slice.
`classList` and `class:` are not alternative authoring forms.

The compiler checks conditions, not stylesheet selector matching or required
theme providers. See [conditional classes](../learn/building/conditional-classes.md)
for the walkthrough and [styling](../learn/building/styling.md) for ordinary CSS.
