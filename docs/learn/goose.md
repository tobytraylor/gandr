---
title: "Getting started with Goose / Gandr"
description: "Learn the language foundation before Gandr adds signals and components."
eyebrow: "GETTING STARTED"
---

# Getting started with Goose

Learn the language foundation before Gandr adds signals and components.

The examples below are adapted from the Goose authors’ [Goose by example tutorial](https://aardappel.github.io/goose/docs/tutorial.html). We took their teaching material as the starting point and adapted the programs for this site. Read [Why Goose](why-goose.md) for the language’s design choices.

## Values and functions
Gandr is based on Goose. Ordinary Goose functions have typed parameters. let prevents reassignment of the binding; var permits it. Neither declaration makes an entire object graph deeply immutable.

<!-- gandr:example {"ref":"DocGooseBasics"} -->
```goose
import std;

fn twice(value: i64) -> i64 { value * 2 }

fn main() {
    let answer = twice(21);
    var count = 0;
    count += 1;
    print("answer=", answer, " count=", count);
}
```
<!-- /gandr:example -->

**Output**
<!-- gandr:example {"ref":"DocGooseBasicsOutput"} -->
```text
answer=42 count=1
```
<!-- /gandr:example -->

## Scope errors are caught before running

`labels` is declared inside the inner block. The first `print(labels)` is in
that block and is valid. The final print tries to use the same name after the
closing brace, where it is no longer in scope. The compiler rejects the whole
program before either print runs.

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

**Compiler error at the final print**
```text
error: unknown identifier: labels
    print(labels); // Error: labels is out of scope here.
          ^~~~~~
```

Remove the final print, or move it inside the block, to make the program valid.

## Safe references
The .= binding in this example keeps a reference to an entry while its containing array grows. Goose checks the reference lifetime without authored Rust-style lifetime annotations.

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

## Records and fieldless enums
Goose records group typed fields, while fieldless enums provide a checked set of values. This original Gandr example is inspired by the upstream tutorial, but the source and output below are maintained and verified here.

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

## Function blocks
Generic function blocks are compile-time arguments. A trailing block can return from its enclosing function, which keeps the call direct and checked.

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

## Returning owned text
Functions can return an owned `u8[>..]` result. The caller receives the value without writing a manual lifetime annotation or claiming a borrowed result.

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

## Goose versus Gandr
These are ordinary Goose programs. The current GSX compiler implements a bounded subset and adds reactive declarations, markup and owned async lowering; it does not accept every upstream Goose program inside a component.

These examples adapt the Apache-2.0 [Goose by example tutorial](https://aardappel.github.io/goose/docs/tutorial.html). Also see [Why Goose](https://aardappel.github.io/goose/index.html#why-goose) and [Goose features](https://aardappel.github.io/goose/index.html#features). Next: [reactivity](concepts/reactivity.md).
