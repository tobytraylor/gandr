---
title: "Goose memory and arrays / Gandr"
description: "Understand Goose data stacks, inline arrays, slices and safe references."
eyebrow: "GETTING STARTED / GOOSE"
---

# Memory and arrays

Goose has no heap allocator or garbage collector. Dynamic values live on a
compiler-assigned data stacks. A resizable value grows at the top of its data
stack. Each live resizable value needs its own stack so it has room to grow.
When its owning scope ends, Goose restores the previous stack top and can
reuse that storage. The native call stack holds call frames and fixed-size
locals where possible.

```text
scope entry   stack top → |
scope grows   stack top → [scratch bytes]|
scope exits   stack top → |
```

The array spelling says how the value can change:

| Type | Meaning |
| --- | --- |
| `T[k]` | fixed-size array |
| `T[]` or `T[varint]` | length fixed when constructed |
| `T[..k]` | inline room for up to `k` elements |
| `T[..]` | inline room with capacity chosen at construction |
| `T[>..]` | grow-only value, the usual builder form |
| `T[>..<]` | grow-and-shrink value for stack or queue behavior |
| `T[:]` | borrowed slice into an existing array |

<!-- gandr:example {"ref":"DocGooseArrays"} -->
```goose
import std;

fn sum(values: const i64[:]) -> i64 {
    var total = 0;
    for value in values { total += value; }
    return total;
}

fn main() {
    let fixed: i64[3] = [2, 3, 5];
    var small: i64[..4] = [];
    var grown: i64[>..] = [];
    for value in fixed {
        small.push(value);
        grown.push(value * 2);
    }
    let view = grown[0..3];
    print(small.len, " of ", small.cap, "; sum=", sum(view));
}
```
<!-- /gandr:example -->

**Output**

<!-- gandr:example {"ref":"DocGooseArraysOutput"} -->
```text
3 of 4; sum=20
```
<!-- /gandr:example -->

Use a fixed array when the count is known. Use a bounded inline array for a
small field inside a record. It reserves its full capacity where it lives,
and exceeding that limit stops the program. Where you would use a Rust
`Vec` or C++ `std::vector` as a builder, start with a grow-only array.
Its owner keeps the elements at the top of a data stack, so growth leaves
existing elements in place. `view` borrows three elements and `const i64[:]` gives
`sum` read-only access. The borrow has the lifetime of its owner.

Read the upstream [array family](https://aardappel.github.io/goose/docs/tutorial.html#5-the-array-family),
[slices](https://aardappel.github.io/goose/docs/tutorial.html#7-slices-that-cannot-dangle),
and [inline data](https://aardappel.github.io/goose/docs/tutorial.html#8-nested-data-stays-inline).
A finished growable array can be copied to `T[]` when the result needs to
live inline in another value.

## References survive growth when the owner permits it

`push` can return a reference to the inserted element. A grow-only array keeps
that element in place while the array grows, so a later write can use the same
reference. The reference is rooted in the array and cannot be stored somewhere
that outlives the array.

<!-- gandr:example {"ref":"DocGooseReferences"} -->
```goose
import std;

struct Entry { value: i64 }

fn main() {
    var entries: Entry[>..] = [];
    let first .= entries.push(Entry { value: 1 });
    for value in 2..10 { entries.push(Entry { value: value }); }
    first.value += 10;
    print(entries[0].value);
}
```
<!-- /gandr:example -->

**Output**

<!-- gandr:example {"ref":"DocGooseReferencesOutput"} -->
```text
11
```
<!-- /gandr:example -->

The [safe references lesson](https://aardappel.github.io/goose/docs/tutorial.html#11-lifetimes-that-do-not-nest)
shows the rejection when a reference would escape its root. A `T[:]` view is
the right choice when a function only needs to read a range.

## Owning and borrowing across calls

To hand a result to the caller, return an owned value. This function takes
a borrowed name and builds a new byte buffer for the caller.

<!-- gandr:example {"ref":"DocGooseResults"} -->
```goose
import std;

fn greeting(name: const u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    result.append("Hello, "); result.append(name); result.append("!");
    return result;
}

fn main() { print(greeting("Ada")); }
```
<!-- /gandr:example -->

**Output**

<!-- gandr:example {"ref":"DocGooseResultsOutput"} -->
```text
Hello, Ada!
```
<!-- /gandr:example -->

A local value belongs to its scope. The final print in this program reports
`unknown identifier: labels`. If a helper needs longer-lived storage, return
its value or write to a buffer owned by the caller.

<!-- gandr:example {"ref":"DocGooseInline"} -->
```goose
// This example intentionally fails to compile at the final print.
import std;

fn main() {
    {
        var labels: u8[][>..] = [];
        for index in 3 { labels.push(str("page-", index)); }
        print(labels);
    }
    print(labels); // Error: labels is out of scope here.
}
```
<!-- /gandr:example -->

Read [Where values live](https://aardappel.github.io/goose/docs/tutorial.html#4-where-values-live)
for stack assignment, copies, and the rules for storage that outlives a call.

## Why this matters to Gandr

Request-owned component state can be grouped by scope, and a response can be
built in contiguous buffers. This is a language property that Gandr uses. It
does not make every transport operation zero-copy, and external allocations
still follow their adapter's ownership rules.

Source adapted from the [Goose features](https://aardappel.github.io/goose/index.html#features)
and [Goose tutorial](https://aardappel.github.io/goose/docs/tutorial.html).
