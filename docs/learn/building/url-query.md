---
title: "Typed URL query state / Gandr"
description: "Read and update bounded typed route query values in native Goose and browser Wasm."
eyebrow: "BUILDING APPS"
---

# Typed route state.

Decode route query values once, update the keys your route owns, and preserve the rest.

Gandr's typed query codec is a host-independent foundation for route state. It
compiles as ordinary Goose for the native server and browser Wasm targets.
It is not yet a browser history adapter or a two-way signal binding.

## Read and update typed values

The source-backed example below is a complete Goose program. It reads an
integer and UTF-8 value, updates those owned keys, and leaves the unrelated
`view` parameter in place.

<!-- gandr:example {"ref":"DocRouterQuery"} -->
```goose
// Read typed route state, update the keys owned by this route, and serialize it.
import std;
import query from "../../../packages/routing/query";
import url from "../../../packages/routing/query/third_party/goose-url";
import text from "../../../packages/runtime/tasks/third_party/goose_text";

fn main() {
    let params = query::parse("page=2&filter=東京+duck&view=grid");
    let page = query::i64_value(params, "page");
    let filter = query::text_value(params, "filter");
    assert(page.state == query::ReadState.Valid);
    assert(filter.state == query::ReadState.Valid);
    assert(query::set_i64(params, "page", page.value + 1));
    assert(query::set_text(params, "filter", "東京+duck"));
    print(query::serialize(params));
}
```
<!-- /gandr:example -->

The output is produced by running that same source, rather than a handwritten
copy in the documentation.

<!-- gandr:example {"ref":"DocRouterQueryOutput"} -->
```text
page=3&filter=%E6%9D%B1%E4%BA%AC%2Bduck&view=grid
```
<!-- /gandr:example -->

`ReadState` makes the input contract explicit: `Missing`, `Valid`, `Invalid`,
or `Duplicate`. Duplicate keys retain their first decoded value while being
reported, so a route can reject ambiguous input. Typed setters replace all
occurrences of the owned key and preserve unrelated pairs in their existing
order.

Spaces use form encoding (`+`), other bytes use uppercase percent escapes,
and typed text is bounded and validated as UTF-8. Integer parsing uses Goose's
checked standard-library conversion, including the full signed 64-bit range.

## Reused Goose libraries

The byte-level query codec is the pinned Apache-2.0
[carabistouflette/goose-url](https://github.com/carabistouflette/goose-url)
implementation, reviewed through [Awesome Goose](https://github.com/carabistouflette/awesome-goose)
and [Goose Index](https://github.com/safdafang/goose-index). Gandr vendors its
unchanged `url.goose` and `address.goose` source and uses its query parsing,
serialization, and duplicate-replacement operations. UTF-8 validation comes
from the adopted [goose-text](https://github.com/carabistouflette/goose-text)
library.

## Current boundary

This page documents the codec foundation only. It does not bind a query value
to a signal, update browser history, or provide two-way URL/signal
synchronization. Those are later router work and should not be inferred from
this example.
