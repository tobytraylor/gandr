---
title: "Control flow in GSX / Gandr"
description: "Use conditional expressions for values, Show for supported component branches and For for keyed lists."
eyebrow: "CONCEPTS"
---

# Control flow in GSX

Choose a value with a conditional expression, choose a component lifetime with
[`Show`](../../reference/show.md), and render a keyed collection with
[`For`](../../reference/for.md). Gandr does not currently have an `If` element.
Ordinary Goose `if` and `for` statements remain distinct from reactive markup.

## Choose a displayed value

This complete component uses a boolean signal to choose its button text:

<!-- gandr:example {"id":"control-flow-condition","mode":"compile","preview":true} -->
```gsx
fn App() {
    signal enabled = true;
    return (
        <button onClick={() => enabled = !enabled}>
            {enabled ? "Enabled": "Disabled"}
        </button>
    );
}
```
<!-- /gandr:example -->

The button remains the same DOM element. Only its displayed value changes.
A derived signal can use the same conditional expression to choose which
source values it tracks; see [conditional dependencies](conditional-dependencies.md).

## Choose a component branch

In the supported async-view profile, use
[`Show`](../../reference/show.md) around one component child:

<!-- gandr:example {"id":"control-flow-show-fragment","mode":"skip","reason":"Syntax fragment requires the surrounding async-view component declarations and capability adapter; complete checked example is linked below."} -->
```gsx
<Show when={visible}>
    <Panel input={input} />
</Show>
```
<!-- /gandr:example -->

When hidden, that child has no active lifetime and its async work does not
start. Showing it creates the child; hiding it cancels its exclusively owned
work and removes its DOM. Showing it again creates fresh local state. Read
[conditional async children](conditional-children.md) for the complete running
example and supported nesting/boundary combinations. This fragment requires
that profile and the surrounding declarations; it is not a standalone default
profile program.

## Render a keyed list

Give each record a stable integer key. This complete example reverses two rows
without changing their identities:

<!-- gandr:example {"id":"control-flow-for","mode":"compile","preview":true} -->
```gsx
struct Item { id: i64, name: string }

fn itemKey(item: Item) -> i64 { return item.id; }

fn ItemRow(item: Item) {
    return <li>{item.name}</li>;
}

fn App() {
    signal items = [
        Item { id: 1, name: "Ada" },
        Item { id: 2, name: "Grace" },
    ];
    return (
        <section>
            <button onClick={() => items = [items[1], items[0]]}>Reverse</button>
            <ul>
                <For each={items} keyed={itemKey}>
                    {item => <ItemRow item={item} />}
                </For>
            </ul>
        </section>
    );
}
```
<!-- /gandr:example -->

The key belongs to the record, not its position. Reordering retains the row's
DOM and any supported row-local state. Removing a key disposes that row;
adding a new key creates a fresh row. Duplicate keys are rejected at commit.

The default profile currently reserves up to eight rows per list within the
page's state bound. It supports bounded record values and does not provide
nested lists or arbitrary render factories. See the
[`For`](../../reference/for.md) reference for the exact key and tracking rules.
