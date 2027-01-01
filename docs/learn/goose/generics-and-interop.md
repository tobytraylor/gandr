---
title: "Goose generics and interoperability / Gandr"
description: "Use generic functions, blocks, links, serialization and C interop in Goose."
eyebrow: "GETTING STARTED / GOOSE"
---

# Generics and interoperability

An untyped function parameter is generic. A trailing function block is also a
compile-time argument, so the compiler can specialize the call without a
runtime callback object.

<!-- gandr:example {"ref":"DocGooseGenerics"} -->
```goose
import std;

fn show_twice(value) {
    print(value, " / ", value);
}

fn main() {
    show_twice(21);
    show_twice("goose");
}
```
<!-- /gandr:example -->

**Output**

<!-- gandr:example {"ref":"DocGooseGenericsOutput"} -->
```text
21 / 21
goose / goose
```
<!-- /gandr:example -->

A trailing block can specialize an iteration helper too. Here
`each_pair` uses the inferred type `T` and compile-time function `F` to
visit pairs. The `return a` in the block exits `first_gap`.

<!-- gandr:example {"ref":"DocGooseBlocks"} -->
```goose
import std;

fn each_pair<T, F>(xs: T[:]) {
    for i in 0..xs.len - 1 { F(xs[i], xs[i + 1]); }
}

fn first_gap(xs: i64[:]) -> i64 {
    each_pair(xs) { a, b => if b - a > 1 { return a; } };
    return -1;
}

fn main() {
    var values: i64[>..] = [1, 2, 5];
    print(first_gap(values));
}
```
<!-- /gandr:example -->

**Output**

<!-- gandr:example {"ref":"DocGooseBlocksOutput"} -->
```text
2
```
<!-- /gandr:example -->

Read the [upstream generics and blocks lesson](https://aardappel.github.io/goose/docs/tutorial.html#13-generics-and-blocks-that-disappear)
for generic constraints, nested blocks and the cases where a block can return
from its caller.

## Links instead of raw pointers

Goose's typed links are relative checked offsets. They can connect records in a
contiguous value without exposing an untyped pointer. A link can be validated
when data is loaded, and the representation can remain position-independent.
The complete rules and index pattern are in the [linking lesson](https://aardappel.github.io/goose/docs/tutorial.html#10-linking-things-without-pointers).

Here `next` stores an optional four-byte offset from the field to another
node in the same array. Use `.=` to bind a reference or set a link. Check the
optional link before reading through it. The nodes can move as a whole while
their relative offsets still describe the same links.

<!-- gandr:example {"ref":"DocGooseRelativeLinks"} -->
```goose
import std;

struct Node { value: i64, next: Node&<u32>? }

fn main() {
    var nodes: Node[>..] = [];
    let first .= nodes.push(Node { value: 10 });
    first.next .= nodes.push(Node { value: 20 });

    let next = first.next;
    if next { print(first.value, " -> ", next.value); }
}
```
<!-- /gandr:example -->

**Output**

<!-- gandr:example {"ref":"DocGooseRelativeLinksOutput"} -->
```text
10 -> 20
```
<!-- /gandr:example -->

## Bytes and C

Some records can be saved and loaded as bytes when their types satisfy the
serialization rules. Goose can also declare `extern fn` bindings and compile
the program to C. Gandr uses the native C path for its server and Goose Wasm
for browser code. Review the [saving and loading lesson](https://aardappel.github.io/goose/docs/tutorial.html#15-saving-and-loading-data-as-bytes)
and [C interop lesson](https://aardappel.github.io/goose/docs/tutorial.html#16-calling-c)
before adding an adapter. C libraries remain an explicit ownership boundary.

## Topics this guide leaves upstream

- [Lifetimes that do not nest](https://aardappel.github.io/goose/docs/tutorial.html#11-lifetimes-that-do-not-nest)
  explains why values with overlapping lifetimes may need separate data stacks.
- [Threads that share nothing](https://aardappel.github.io/goose/docs/tutorial.html#14-threads-that-share-nothing)
  covers worker isolation and typed queues.
- [About the speed](https://aardappel.github.io/goose/docs/tutorial.html#17-about-the-speed)
  discusses Goose's benchmarks and memory layout.
- [Limitations](https://aardappel.github.io/goose/docs/tutorial.html#18-limitations)
  describes storage restrictions and ways to structure code around them.
- [Calling Goose from C](https://aardappel.github.io/goose/docs/tutorial.html#19-calling-goose-from-c)
  covers using Goose from an existing C program.
- [Where to go next](https://aardappel.github.io/goose/docs/tutorial.html#20-where-to-go-next)
  points to the reference, specification, and complete programs.

Source adapted from the Apache-2.0 [Goose tutorial](https://aardappel.github.io/goose/docs/tutorial.html)
and [Goose feature overview](https://aardappel.github.io/goose/index.html#features).
