---
title: "Your first component / Gandr"
description: "Write and run a component directly from its documented source."
eyebrow: "GETTING STARTED"
---

# Your first component

A signal holds the counter value. Clicking the button stages an ordinary write;
the framework publishes it and updates the text. This complete example is
written here in Markdown. The website builds its preview from these same bytes.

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

An HTML comment marks the complete example for the website build. GitHub still
shows a normal code block. Smaller explanatory fragments can remain ordinary
fences; they do not need a browser preview.

Continue with [signals](concepts/reactivity.md) and
[components](concepts/components.md).
