---
title: "ARIA, data and visibility attributes / Gandr"
description: "Standard metadata attributes and native boolean visibility."
eyebrow: "REFERENCE"
---

# ARIA, data and visibility attributes

Use ordinary GSX attributes for application metadata, accessibility state and hidden visibility.

## Reactive metadata

Standard aria-* and data-* names accept supported scalar and bounded-text values. The example's boolean accessibility state, text data-state and numeric data-count change through the existing staged publication boundary. Static and dynamic text are escaped during native rendering.

<!-- gandr:example {"ref":"ExampleCustomAttributesPlayer"} -->

**`examples/reactivity/CustomAttributes.gsx`**

```gsx
fn CustomAttributes() {
    signal active = true;
    signal count = 0;
    return (
        <section
            aria-labelledby="custom-attributes-heading"
            data-testid="custom-attributes"
        >
            <h2 id="custom-attributes-heading">Accessible custom attributes</h2>
            <button
                aria-expanded={active}
                aria-pressed={active}
                data-state={active ? "active": "idle"}
                data-count={count}
                onClick={() => { active = !active; count++; }}
            >
                Toggle state
            </button>
        </section>
    );
}
```
<!-- /gandr:example -->

The generated data-gs-* names belong to Gandr's binding and lifecycle protocol and are rejected in authored markup. Attribute spelling checks do not validate the entire ARIA vocabulary or prove that a complete page is accessible; choose roles and state relationships appropriate to the actual control.

## Boolean hidden

Use `hidden={condition}` with a boolean. True emits the native presence attribute; false omits or removes it. This keeps component state and work mounted, unlike Show disposal. See [visibility and retained state](../learn/concepts/visibility.md) for an executing example.

## Native progress

The progress element accepts integer value and max expressions in the current numeric profile. Omitting value uses native indeterminate semantics. The optional [UI package](../extensions/ui/index.md) provides a labeled determinate wrapper; it forwards ordinary native progress behavior rather than drawing a JavaScript progress widget.
