---
title: "Text / Gandr reference"
description: "Bounded UTF-8 signals, text control events and owned async parameters."
eyebrow: "LANGUAGE REFERENCE"
---

# Text

A checked owned representation shared by native and browser models.

## Values and state

[`signal name = "Gandr"`](signal.md) creates owned text; [`signal label = name`](signal.md) creates a
read-only derivation. A component parameter declared `string` is a live
read-only prop. `.len` returns UTF-8 byte length. Equality compares live bytes,
not arena handles or unused capacity. Conditional string values are supported;
concatenation and general string methods are not implemented in this slice.

Each value is at most 256 UTF-8 bytes. State images validate length, UTF-8 and
zeroed unused storage before activation. Writes use the ordinary staged queue;
invalid owned text rejects the transaction. Completed native images resume
without initial DOM rewriting or refetch. Strings are not changed to UTF-16.

The default owned-text manifest is format 14 / `owned-text-v1`. Text controls
select format 15 / `text-input-v1`; async ownership metadata remains distinct.
Always ship matching model, Wasm and bridge builds.

## Controls and events

Static `input` type text/search, an omitted type, and `textarea` accept a string
`value`. `onInput={(event) => text = event.currentTarget.value}` supplies owned
text through the checked event payload. Other event-target members, numeric
values and authored textarea children combined with value reject. Keyed and
collection-profile text controls remain unsupported.

Input SSR uses an escaped value attribute; textarea SSR uses escaped body text
and preserves an initial newline. Browser updates use the value property.
Equality skips writes; active selection is retained and clamped to the new
length. IME input publishes after composition, with the duplicate trailing input
suppressed. Invalid UTF-16 or more than 256 UTF-8 bytes rejects without truncation.
Lifecycle/generation checks reject events from retired controls.

## Async and server arguments

Defined async functions and pure helpers accept a bounded signature-sized sequence of mixed `i64`,
`bool` or `string` parameters. Pure helpers still return scalar values. Text is
owned across nested calls and suspension. Extern capability adapters remain
one integer argument/result; records and collections are not parameter types.

A server profile with any public string parameter uses registry format 5 /
`typed-server-functions-v5` and `/_gsx/rpc/v5/SCHEMA/FUNCTION` URLs. All public
requests in that profile begin with `GSXA1` and a newline. Schema-ordered scalar
fields end in newlines; strings use a decimal UTF-8 byte length, a colon, raw
bytes and a newline. Exact count, canonical numbers/booleans, UTF-8, bounds and
end-of-body are checked before invocation. Request bodies are at most 384 bytes;
an overfull aggregate fails before dispatch. Each text argument still has its
own 256-byte bound. No JSON runtime is introduced.

Scalar-only profiles retain v4 and its exact legacy framing, including an empty
body for zero arguments. Result codecs are unchanged. Native in-process calls
are not limited by the HTTP body bound. Endpoint identities are not credentials;
authentication, request context, mutations and production transport remain open.

## Examples and verification

[Owned text](../../examples/text/OwnedText.gsx), [text inputs](../../examples/text/TextInputs.gsx) and the
[dashboard sample](../../examples/apps/dashboard/README.md) display their actual compiled source.
`npm test -- --text-only` exercises focused native/Wasm/sanitizer and compiler
checks. Publication additionally checks actual Chromium/Firefox controls,
source fidelity, served Wasm and profile receipts.
