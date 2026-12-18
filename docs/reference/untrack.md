---
title: "untrack / Gandr"
description: "Read a value without following its future reactive changes."
eyebrow: "REACTIVITY REFERENCE"
---

# untrack

Read a value without following its future reactive changes.

## Purpose
An untracked read does not contribute a reactive dependency. Seeding a new signal from untrack(existing) creates independent source state instead of a read-only derivation.

## Visibility
Ordinary untracked reads use the committed value. untrack is not a way to preview queued writes or to force an unresolved async value to become ready.

## Limits
The async-view profile rejects untrack of async-dependent pending data. General dynamic ownership and field-level reactive tracking are outside this profile.

## Related entries
Compare [latest](latest.md), which previews queued event values, with [signal](signal.md), which establishes reactive state. The [effect reference](effect.md) exercises the scalar forms.
