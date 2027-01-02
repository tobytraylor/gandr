---
title: "Owned values and coherent updates / Gandr"
description: "See who controls a value, what survives an update, and when related values appear together."
eyebrow: "CONCEPTS"
---

# Owned values and coherent updates

## Who controls the value?

A component owns the writable signals it declares. A child can read a value
passed as a prop and follow its updates. If the child needs to edit a value
independently, it can seed its own signal with
[`untrack(prop)`](../../reference/untrack.md). If it needs to change the
parent’s value, it can call a [callback](../../reference/callbacks.md) supplied
by the parent.

The same model applies to numbers, booleans, and text. Here the parent owns
`name` and derives `label`. The child displays `label`, while the button
changes `name` in the parent.

<!-- gandr:example {"ref":"ExampleOwnedTextPlayer"} -->

**`examples/text/OwnedText.gsx`**

```gsx
fn TextLabel(text: string) { return (
        <p>{text}</p>
    );
}
fn OwnedTextDemo() {
    signal name = "Goose";
    signal label = name == "" ? "Empty": name;
    return (
        <main>
            <TextLabel text={label} />
            <button onClick={() => name = "Gandr"}>Change</button>
        </main>
    );
}
```
<!-- /gandr:example -->

## What does it mean to own the data?

An owned value carries the data it needs for its lifetime. A borrowed value,
such as a Goose slice, refers to storage controlled by another scope. In the
example, the string signal owns its UTF-8 bytes. An async call that needs a
supported string argument after suspension copies it into storage owned by the
call. Learn more about [Goose memory and arrays](../goose/memory-and-arrays.md)
and the [text value and wire limits](../../reference/text.md).

## When do related updates appear?

A handler stages signal writes. Ordinary reads still see committed values.
When the update publishes, Gandr commits the sources and their derivations,
updates the DOM, then runs effects that observe the new view.

An async update can hold a related group until all of its required results
are ready. In the [dashboard walkthrough](/#coherent-updates), revenue and
expenses both depend on `month`. While February’s requests are pending,
January’s month, revenue, expenses, and profit stay visible. When both results
are ready, February’s values appear together. Activity follows a separate
signal and can update while the dashboard waits. If the month changes again
before the earlier requests finish, their retired results cannot replace the
current view.

Read about [async dependencies](async.md), [previewing staged values](../../reference/latest.md),
and [working with form controls](../building/forms.md#text-fields-and-textareas).
