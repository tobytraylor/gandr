---
title: "fragments / Gandr"
description: "Group sibling GSX elements without adding a DOM wrapper."
eyebrow: "LANGUAGE REFERENCE / GSX"
---

# Fragments

Use an empty GSX tag pair when a component needs to return or nest siblings without an extra element.

## Syntax

Use `return <> ... </>` for an anonymous group of siblings. Keep the fragment
directly after `return`; parentheses are unnecessary for GSX fragment roots:

<!-- gandr:example {"ref":"ExampleFragmentsPlayer"} -->

**`examples/reactivity/Fragment.gsx`**

```gsx
// Fragments emit sibling elements without introducing a wrapper node.
fn FragmentExample() {
    return <>
        <p>First sibling</p>
        <>
            <p>Nested sibling</p>
            <p>Another sibling</p>
        </>
    </>;
}

fn App() {
    signal count = 0;
    return <>
        <FragmentExample />
        <p>{count}</p>
        <button onClick={() => count += 1}>Increment</button>
    </>;
}
```
<!-- /gandr:example -->

Fragments can be nested and can appear among ordinary intrinsic elements. They
emit their children in order and do not create a wrapper element in the HTML
tree.

## Limits

Fragments have no attributes or keyed API. They are only a grouping construct;
use an ordinary element when the browser needs a semantic or styling wrapper.
