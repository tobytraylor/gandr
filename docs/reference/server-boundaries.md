---
title: "Server-function boundaries / Gandr reference"
description: "The bounded Loading, Errored and Reveal integration with typed server functions."
eyebrow: "FULL-STACK REFERENCE"
---

# Server-function boundaries

Use the existing async signal and boundary syntax across native and browser targets.

## Compilation and dispatch

`--async-view --functions SHARED.gsx --server-functions SERVER.gsx --support NATIVE.goose`
produces separate native and browser model/task/owner modules plus an RPC registry.
The checked server examples combine Loading, an Errored fallback and static
Reveal policies in this profile. No additional authoring keyword, resource wrapper or manually
written fetch stub is required.

Native SSR invokes server bodies in process. Browser signals use generated typed
same-origin POST calls. Scalar-only profiles retain strict v4 framing. Profiles with public string or flat-record
parameters use the checked v5 framing described in [Text](text.md); endpoint schema includes server sources and the boundary integration
marker. Existing boundary manifest formats remain distinct and matched across
targets. A changed or incompatible state image rejects before activation.

## Imported type visibility

Components and shared functions cannot construct records declared only in the
server input or read members of server-private imported enums. Public records
and enums declared in shared input remain available, while private server code
may use its own imported types. This source guard prevents a type-shaped
expression from pulling a native-only module into Wasm; it is not a general
export annotation model or an RPC codec expansion.

## Readiness, failure and lifetime

Loading uses nearest readiness and retains ready data during refresh. Errored
projects a safe failure and keeps that fallback through scoped retry. Reveal
coordinates first visibility while independent work starts together; handled
error output follows the ordinary ordering rules. Reset authority requires the
live generation and visible fallback. Old completions, disposed callbacks and
duplicate resets reject.

A source update supersedes affected requests. Browser abort closes the RPC;
native disconnect cancels exclusively owned HTTP work. Cancellation is not a
rendered application failure. This is not a promise of database rollback or
preemption of arbitrary external drivers.

Completed success and safe-error native images resume without refetch or initial
DOM rewriting. Pending images reject. HTTP SSR still waits for a complete valid
image; this integration adds no streaming or pending socket/task transfer.

## Current limits and verification

Existing static boundary/task limits apply, and direct Reveal membership stays
Loading/Reveal. The server examples on this page now qualify two independent
static Loading/Errored scopes: one scope can fail or recover while the sibling
retains its completed result. Nested server error trees, broader error policy
and the separate private async-view profile remain distinct gates; this server
integration does not establish those combined profiles. The checked
examples use scalar results and the dashboard adds owned string arguments; broader result types retain their own existing
contracts and are not established by this integration. Rich/domain errors,
production authentication/context adapters, mutations and production HTTP remain open.

Source plans and verification receipts bind actual inputs, native/browser models,
RPC registry, public Wasm and focused tests. The dashboard additionally checks
its standalone native host, source tabs and exact download. This is trusted
repository evidence, not an attestation against a malicious harness.

See [the full-stack guide](../learn/building/full-stack-boundaries.md),
[Loading](loading.md), [Errored](errored.md),
[Reveal](reveal.md), and the [complete sample](../../examples/apps/dashboard/README.md).
