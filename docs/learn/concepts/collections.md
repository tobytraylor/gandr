---
title: "Collections and identity / Gandr"
description: "Use stable keys to retain the right child state and DOM."
eyebrow: "CONCEPTS"
---

# Collections and identity

Use stable keys to retain the right child state and DOM.

## Keyed identity
A key identifies an item within its list. Moving an item should move its existing child range, retaining local state and inputs. The [keyed users example](../../../examples/reactivity/examples/KeyedUsers.gsx) demonstrates the first bounded GSX For implementation.

## Tracking and updates
The keyed slice tracks whole records. A changed item can update its live props while other retained children keep their state. This is not general field-level store tracking. Duplicate keys are rejected transactionally without replacing the committed view.

## Separate compiler profiles
The default keyed profile is bounded to eight slots per list within a 63-field page limit. Records may contain integer, boolean and bounded owned UTF-8 string fields; keys remain integer fields and records are still compared as whole items. The experimental collection backend supports runtime-sized benchmark rows, cached templates and dirty-row discovery. It does not supply collection SSR/resumption, nested lists or row-local reactive state.

## What to use today
Read the [For reference](../../reference/for.md) and the example's capability limits. Do not infer a complete general-purpose store API from the benchmark renderer. See [Benchmarks](../../../website/benchmarks/README.md) for measured application workloads and saved artifact sizes.
