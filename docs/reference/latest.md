---
title: "latest / Gandr"
description: "Preview queued event state without publishing a new committed view."
eyebrow: "REACTIVITY REFERENCE"
---

# latest

Preview queued event state without publishing a new committed view.

## Purpose
In supported event expressions, latest(expression) evaluates a projection using queued source values. It does not update the committed view, the DOM or effects.

## Ordinary reads
An explicit source name on the right-hand side remains a committed read. Compound assignment targets and updater arguments use queued values. latest is the explicit way to request a queued projection rather than changing all read semantics.

## Async limits
Source-only latest works in the async-view profile. Async-dependent latest and general async flush scopes remain unsupported and are diagnosed. No optimistic update lane is supplied by this operation.

## Examples
See [flush](flush.md) for publication and the [reactivity guide](../learn/concepts/reactivity.md) for the scheduling model.
