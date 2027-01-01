---
title: "Typed URL query state / Gandr"
description: "Read and update bounded typed route query values in native Goose and browser Wasm."
eyebrow: "BUILDING APPS"
---

# Typed URL query values

Declare the query fields your route owns in a Goose struct. Field names are
URL keys, field types select the decoder, and a declared default applies when
the key is missing. A field without a default is required.

Gandr's typed query codec is a host-independent foundation for route state. It
compiles as ordinary Goose for the native server and browser Wasm targets.
It is not yet a browser history adapter or a two-way signal binding.

## Read and update typed values

This program reads an integer `page` and UTF-8 `filter`, updates those owned
keys, and leaves the unrelated
`view` parameter in place.

<!-- gandr:example {"ref":"DocRouterQuery"} -->
```goose
// Read typed route state, update the keys owned by this route, and serialize it.
import std;
import query from "../../../packages/routing/query";
import url from "../../../packages/routing/query/third_party/goose-url";
import text from "../../../packages/runtime/tasks/third_party/goose_text";

struct ProductSearch {
    page: i64 = 1,
    filter: u8[..query::MAX_VALUE_BYTES] = ""
}

fn main() {
    var params = query::parse("page=2&filter=東京+duck&view=grid");
    var search = default<ProductSearch>();
    let read = query::read_record(params, search);
    assert(read.state == query::ReadState.Valid);
    search.page++;
    search.filter = "東京+duck";
    assert(query::write_record(params, search));
    print(query::serialize(params));
}
```
<!-- /gandr:example -->

The serialized query contains the updated page and filter, with the unrelated
view preserved:

**Output**
<!-- gandr:example {"ref":"DocRouterQueryOutput"} -->
```text
page=3&filter=%E6%9D%B1%E4%BA%AC%2Bduck&view=grid
```
<!-- /gandr:example -->

`read_record` accepts `i64`, `bool`, and `u8[..query::MAX_VALUE_BYTES]` fields.
On failure it reports `Missing`, `Invalid`, or `Duplicate` and the relevant
field name, leaving the output struct untouched. A structurally invalid query
reports `Invalid` with an empty field name. `write_record` replaces the
record's keys together and leaves unrelated pairs in their existing order.
The compiler checks field spelling and assignments such as `search.page++`.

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

## Synchronize application state and the URL

A useful URL such as `/products?page=2&filter=duck#results` has three distinct
parts. The pathname selects the page, the query stores shareable input, and
the fragment identifies a location within the document. Passing a complete URL
to `query::parse` is incorrect: supply only its query text, with or without a
leading `?`. Serialization returns query text without a pathname, `?` or hash.

The implemented codec handles the middle of the synchronization flow:

1. Obtain query text from the request or browser location in an appropriate host adapter.
2. Parse it and validate each route-owned value before starting dependent work.
3. Apply a user change with a checked setter, preserving unrelated keys.
4. Serialize the changed query and compose the destination with its pathname and fragment.
5. Navigate or update browser history, then reconcile state when Back/Forward changes the location.

Steps 1, 4 and 5 are not an automatic Gandr signal/history binding. The example
above executes parsing, typed reads, updates and serialization; it never changes
the browser address bar. Assigning a GSX signal does not update the URL, and
mutating a parsed `Params` value does not navigate.

For a shareable filter, decide that the URL is the committed input and keep an
unfinished text edit separate until submission. A page number can default to
one when its state is `Missing`; `Invalid` and `Duplicate` require an explicit
application policy instead of silently using that default. Reset pagination
when a filter change makes the old page inappropriate. These are application
policies, not defaults imposed by the codec.

## Updating, clearing and validating keys

The record writer and the individual setters return success or failure. Check
that result before serializing. The low-level reads retain the first value of
a duplicate pair and report `Duplicate` so callers can decide what to do.
`set_i64`, `set_bool` and `set_text` replace the owned key's occurrences and
retain unrelated parameters. `set_text(params, "filter", "")` stores an empty
value; it does not remove the key. There is no public delete-key helper in this
wrapper. Do not assume Solid's empty/null deletion convention applies here.

Malformed percent encoding invalidates the whole parse. Typed reads distinguish
missing, invalid and duplicate values; text has a 256-byte UTF-8 bound, not a
256-character allowance. Boolean reads use `true` and `false`. The application
must separately enforce domain rules such as a positive page number. An empty
serialization alone cannot distinguish an invalid parse from a valid empty
query; inspect parse validity and read outcomes first.

## Browser history and reactive location

[Solid's navigation guide](https://docs.solidjs.com/routing/solid-router/navigation/)
connects search values to reactive location and history. Gandr does not yet offer
that public router integration. Push versus replace, scroll preservation,
Back/Forward reconciliation, debounced edits and disposal of listeners need a
matched browser adapter; do not simulate two-way binding with mutually updating
effects or copy a JavaScript router model into the GSX application.

Ordinary anchors can link to a known query-bearing destination today. Supported
hosts still need to pass URL input to application work explicitly. The
[documentation host's navigation](../routing/navigation.md) is a separate site
capability, not proof of a general query-bound signal API.

## Current boundary

This page documents the codec foundation only. It does not bind a query value
to a signal, update browser history, or provide two-way URL/signal
synchronization. Those are later router work and should not be inferred from
this example.
