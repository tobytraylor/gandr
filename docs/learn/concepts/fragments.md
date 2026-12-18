---
title: "fragment composition / Gandr"
description: "Compose sibling GSX output without introducing a wrapper element."
eyebrow: "THE GANDR NOTEBOOK / GSX"
---

# Fragment composition

Anonymous fragments keep markup structure small while preserving ordinary component composition.

## Siblings without a wrapper

An empty GSX tag pair groups several children while emitting each child
directly. Nested fragments are flattened into the surrounding output, so the
HTML tree contains only the elements you wrote:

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

Fragments are returned directly with `return <> ... </>` or nested inside
ordinary elements and components wherever that composition is supported.
They do not accept attributes or a keyed API. Choose a semantic element when a
wrapper is part of the document structure.
