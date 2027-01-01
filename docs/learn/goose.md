---
title: "Getting started with Goose / Gandr"
description: "Learn the language foundation before Gandr adds signals and components."
eyebrow: "GETTING STARTED"
---

# Getting started with Goose

Write and run an ordinary Goose program. Gandr uses the same language when
you add signals and components.

Save this program as `hello.goose`. After [installing Goose](https://aardappel.github.io/goose/index.html#install-a-release), run
`goose run hello.goose`. To build a standalone executable, use
`goose build hello.goose`, then run `./hello`.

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

Types follow parameter names. If you usually write `return value * 2;`,
you can use that here too. A final expression such as `value * 2` supplies
the same result. Use `let` for a binding you keep and `var` for one you
update. Read [Running a program](https://aardappel.github.io/goose/docs/tutorial.html#2-running-something)
and [Familiar syntax](https://aardappel.github.io/goose/docs/tutorial.html#3-familiar-syntax)
in the upstream tutorial for more commands and examples.

## Continue through the language

1. [Values and types](goose/values-and-types.md) introduces structs, byte
   strings, enums, and payload matching.
2. [Memory and arrays](goose/memory-and-arrays.md) explains how to choose an
   array, borrow a slice, and control the lifetime of its storage.
3. [Control flow and errors](goose/control-flow-and-errors.md) shows how a
   helper can return a failure to an enclosing call.
4. [Generics and interoperability](goose/generics-and-interop.md) covers
   specialized functions, trailing blocks, and typed links between values.

See [Goose features](goose/features.md) for the language at a glance and
[Why Goose](why-goose.md) for why Gandr uses it. This track follows the Goose
authors' [tutorial](https://aardappel.github.io/goose/docs/tutorial.html), with
focused examples checked against the project's native Goose toolchain.
