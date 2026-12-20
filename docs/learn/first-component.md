---
title: "Your first component / Gandr"
description: "Write and run a component directly from its documented source."
eyebrow: "GETTING STARTED"
---

# Your first component

A signal holds the counter value. Clicking the button stages an increment;
Gandr publishes the write at the event boundary and updates the button text.
You do not need to update the DOM yourself.

<!-- gandr:example {"id":"first-counter","mode":"compile","preview":true} -->
```gsx
fn App() {
    signal count = 0;
    return (
        <button onClick={() => count++}>
            Clicked {count} times
        </button>
    );
}
```
<!-- /gandr:example -->

Continue with [signals](concepts/reactivity.md) and
[components](concepts/components.md).
