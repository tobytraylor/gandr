---
title: "Goose values and types / Gandr"
description: "Learn Goose bindings, structs, enums, strings and the types used by Gandr."
eyebrow: "GETTING STARTED / GOOSE"
---

# Values and types

Goose keeps familiar declarations while making the storage type explicit. Use
`let` for a binding that is not reassigned, `var` for a binding that changes,
and `const` for read-only data. Types follow names and inference handles the
common scalar cases.

<!-- gandr:example {"ref":"DocGooseRecords"} -->
```goose
import std;

enum Visibility { Draft, Published }
struct Article { title: u8[..16], visibility: Visibility }

fn main() {
    let article = Article { title: "Gandr", visibility: Visibility.Published };
    if article.visibility == Visibility.Published { print(article.title, " is published"); }
}
```
<!-- /gandr:example -->

**Output**

<!-- gandr:example {"ref":"DocGooseRecordsOutput"} -->
```text
Gandr is published
```
<!-- /gandr:example -->

Strings are `u8` arrays. A record can contain strings and arrays directly, so
the declaration describes the value that is stored rather than a graph of
implicit heap objects. Field defaults and omitted fields are described in the
[upstream tutorial](https://aardappel.github.io/goose/docs/tutorial.html#3-familiar-syntax).

See [Strings are byte arrays](https://aardappel.github.io/goose/docs/tutorial.html#6-strings-are-byte-arrays)
for text representation and Unicode handling.

## Enums and matching

Fieldless enums are checked names. Data-carrying enums use the same `enum`
syntax and are selected with `match`. A `match` expression must cover the
variants that its type permits, so a misspelled state is a compile error.
Read the upstream [enum and match section](https://aardappel.github.io/goose/docs/tutorial.html#9-enums-in-two-sizes)
for sized variants and pattern details.

A payload arm can bind the data it matches. Ordinary `Delivery` reserves
space for its largest variant. Use `Delivery..` when each value should
occupy the size of its current variant. Packed variable-size elements
generally call for iteration or a separate index.

<!-- gandr:example {"ref":"DocGooseEnumMatch"} -->
```goose
import std;

enum Delivery { Waiting, Delivered { days: i64 } }

fn describe(status: Delivery) -> u8[:] {
    match status {
        Waiting => "in transit",
        Delivered detail => if detail.days > 1 { "delivered" } else { "next-day delivery" }
    }
}

fn main() {
    print(describe(Delivery.Waiting));
    print(describe(Delivery.Delivered { days: 1 }));
}
```
<!-- /gandr:example -->

**Output**

<!-- gandr:example {"ref":"DocGooseEnumMatchOutput"} -->
```text
in transit
next-day delivery
```
<!-- /gandr:example -->

## What Gandr adds

GSX adds [signals](../../reference/signal.md), reactive expressions and markup.
See [Goose helpers and records in GSX](../building/modules.md) for supported
ways to use these types in a component. Continue to
[memory and arrays](memory-and-arrays.md) before writing larger component state.

Source adapted from the Apache-2.0 [Goose tutorial](https://aardappel.github.io/goose/docs/tutorial.html),
with Gandr's source-backed example registry supplying the displayed program.
