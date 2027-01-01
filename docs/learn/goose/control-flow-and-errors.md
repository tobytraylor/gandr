---
title: "Goose control flow and errors / Gandr"
description: "Use expressions, match, guards, defers and return-from error propagation in Goose."
eyebrow: "GETTING STARTED / GOOSE"
---

# Control flow and errors

Goose treats `if`, `match`, blocks and loops as ordinary control flow. A block
has a value, so a conditional assignment does not need a temporary variable.

Like a ternary expression, `if score >= 90 { "excellent" } else { "keep going" }`
produces a value. Use `match` to cover alternatives, as in the
[payload enum example](values-and-types.md#enums-and-matching).

`guard` makes a precondition explicit for the rest of a block. `defer` keeps
cleanup beside setup and runs when that block exits, including an early return.
The upstream tutorial's [control-flow section](https://aardappel.github.io/goose/docs/tutorial.html#3-familiar-syntax)
has the complete loop, guard and defer syntax.

## Returning an error through callers

A function can return several values, such as `i64, bool` for a number and
its validity. The caller can bind them with `let value, ok = load(12)`.
Goose also has `return … from` for a failure discovered several calls below
the function responsible for reporting it.

<!-- gandr:example {"ref":"DocGooseReturnFrom"} -->
```goose
import std;

fn required_value(configured: i64) -> i64 {
    guard configured > 0 else { return 0, false from load; }
    return configured;
}

fn scale(configured: i64) -> i64 {
    return required_value(configured) * 2;
}

fn load(configured: i64) -> i64, bool {
    return scale(configured), true;
}

fn main() {
    let value, ok = load(12);
    print(value, " ", ok);
    let fallback, found = load(0);
    print(fallback, " ", found);
}
```
<!-- /gandr:example -->

**Output**

<!-- gandr:example {"ref":"DocGooseReturnFromOutput"} -->
```text
24 true
0 false
```
<!-- /gandr:example -->

`required_value` normally returns an integer to `scale`. On failure it
returns `0, false` from the active `load` call, skipping the rest of
`scale` and `load`. The result must match `load`'s return types, and the
compiler checks that the call path has a `load` to return from. Read the
upstream [errors lesson](https://aardappel.github.io/goose/docs/tutorial.html#12-errors-and-return--from)
for additional error conventions and restrictions.

Gandr's server and async profiles add their own typed cancellation and result
rules. Those framework rules are documented in [async](../concepts/async.md),
[server functions](../building/server-functions.md), and [server actions](../building/server-actions.md).

Source adapted from the Apache-2.0 [Goose tutorial](https://aardappel.github.io/goose/docs/tutorial.html).
