---
title: "Visibility and retained state / Gandr"
description: "Hide content without removing its component or state."
eyebrow: "CONCEPTS"
---

# Visibility and retained state

Use the native hidden attribute to hide a panel while keeping its state mounted.

## Hide the view, keep the value

Click Toggle panel, then Increment retained count while the panel is hidden. Showing it again reveals the updated count. The existing component and signal stay in place; hiding has not created a replacement instance.

<!-- gandr:example {"ref":"ExampleHiddenPanelPlayer"} -->

**`examples/reactivity/HiddenPanel.gsx`**

```gsx
fn HiddenPanel() {
    signal hidden = false;
    signal count = 0;
    return (
        <section>
            <button onClick={() => hidden = !hidden}>Toggle panel</button>
            <div hidden={hidden}>
                <p>Retained count: {count}</p>
            </div>
            <button onClick={() => count++}>Increment retained count</button>
        </section>
    );
}
```
<!-- /gandr:example -->

`hidden` requires a boolean. Native HTML includes the attribute only when true, and browser updates add or remove it. It does not pause tasks, dispose effects or cancel requests. The browser's usual hidden-element behavior applies.

## Choose visibility or lifecycle

Use hidden when the component should keep its state and work while its content is not shown. Use the supported [Show lifecycle](conditional-children.md) when the branch should be removed and its obsolete work retired. Neither operation is a cache of a previously disposed component.
