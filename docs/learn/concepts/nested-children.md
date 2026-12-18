---
title: "Nested conditional children / Gandr"
description: "A bounded nested Show branch inherits its parent's async lifetime."
eyebrow: "CONCEPTS"
---

# Nested conditional children

A nested Show is reached only while each selected parent branch is alive.

## Parent first, child second

The [nested children example](../../../examples/async/NestedChildren.gsx) uses two
ordinary [`Show`](../../reference/show.md) branches. The inner branch does not exist while the outer
branch is hidden, so it cannot start work early. Once the outer branch is
mounted, the inner condition controls its own child lifetime.

Hiding the outer branch retires both owners and rejects late events or results
from the old generation. Showing it again creates fresh branch generations.
This preserves sibling isolation while making the parent lifetime the boundary
for the nested subtree.

## Current bounds

This is a compiler-checked nested ownership slice, not general dynamic
component discovery. Branches and their ancestors are unkeyed. Conditions are synchronous booleans
from always-live inputs; branch-local selectors are not supported. Component types are
known at compile time, and fallback/render-function children, arbitrary keyed
lists and streaming SSR remain separate work. The source-backed example includes
the native/Wasm lifecycle proof; its browser preview uses the same generated
ownership model.

See the [Show reference](../../reference/show.md) and [async ownership guide](ownership.md)
for the surrounding lifecycle rules.
