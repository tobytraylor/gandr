---
title: "Static search / Extensions"
description: "An experimental Goose-built static text index and native/Wasm query library."
eyebrow: "EXTENSIONS / SEARCH"
---

# Static search

An optional Goose package builds a static text index and queries the same bytes natively or in Wasm.

## Build once, query without a server

The builder precomputes token postings from explicit public documents. Queries rank title matches before headings and body text, with prefix matching, stable ties and bounded UTF-8 snippets. The library accepts borrowed index bytes; it does not open files or make requests.

## Public content only

The website exporter supplies rendered Learn and Reference content and its source provenance. Navigation, code displays and private design documents are excluded. The build records rendered-content and index hashes.

## Current scope

This is a bounded library and build-time foundation, verified with native and Wasm queries. It does not yet provide a search box on this website. ASCII case folding and word-prefix matching are supported; fuzzy matching and multilingual normalization are outside this slice.

[Read the package guide →](guide.md)

[Search integration roadmap →](../../design/burndown.md)
