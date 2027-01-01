# Typed route query state (B017 slice)

Gandr's first URL-state slice is a small, host-independent query codec in
`packages/routing/query/query.goose`. It is intended to be the shared foundation for
the later URL-bound signal adapter; it does not yet read or write browser
history and does not make a GSX signal two-way by itself.

```goose
let params = query::parse("page=2&enabled=true&filter=東京+duck");
let page = query::i64_value(params, "page");
let enabled = query::bool_value(params, "enabled");
let filter = query::text_value(params, "filter");
if page.state == query::ReadState.Valid { query::set_i64(params, "page", page.value + 1); }
```

Reads return a typed `ReadState`: `Missing`, `Valid`, `Invalid`, or `Duplicate`.
Duplicate keys retain their first decoded value but are
reported explicitly so a route can reject ambiguous input. `set` replaces the
first matching key and removes later duplicates; unrelated keys retain their
order. Values are bounded to 256 bytes and text reads/writes require valid
UTF-8. Serialization uses form rules: spaces become `+`, and other bytes use
uppercase percent escapes. Malformed percent escapes invalidate the complete
parse, including any preceding pairs. Parsing accepts at most 1024 nonempty
pairs and 65,536 input bytes, excluding the optional leading `?`.

`Params.valid` describes structural parsing. The underlying byte codec accepts
arbitrary decoded bytes, so `x=%FF` is structurally valid while
`text_value(params, "x")` returns `Invalid`. Typed text access requires valid
UTF-8 within the 256-byte value bound. Empty `&` segments do not consume pair
slots.

Serialization has a separate 65,536-byte encoded-output bound. Percent
expansion can exceed it even when the original raw input fits. `serialize`
returns empty bytes on that failure; empty output alone does not establish
that the input had no pairs. A rejected setter preserves the previous ordered
keys, values and duplicates. A successful setter still replaces the first
matching pair and removes later matches.

The implementation was checked against the community ecosystem before this
slice was written. [Awesome Goose](https://github.com/carabistouflette/awesome-goose)
and [Goose Index](https://github.com/safdafang/goose-index) list
[carabistouflette/goose-url](https://github.com/carabistouflette/goose-url),
Apache-2.0, pinned at `52cc3c9`. Its byte-oriented RFC 3986/form-query codec
has matching strict percent decoding, `+` handling, duplicate preservation,
and bounded query pairs, and was inspected from its source and API contract.
Gandr vendors the pinned `url.goose` and its required `address.goose` unchanged
under `packages/routing/query/third_party/goose-url/`, including the upstream
license, compiler revision, and source commit metadata. The local `query`
module is only a typed policy wrapper over `parse_query`, `format_query`, and
`query_set`; it does not duplicate their percent/form implementation. This
slice intentionally does not claim browser WHATWG URL semantics.

Run the focused proof with `python3 tests/router_query.py`. It compiles the
same Goose example to a native executable and browser Wasm (the test executes Wasm and compares its output with native). Browser history
integration and signal synchronization remain a later B017 increment. The
Learn guide now separates codec mutation, URL composition and history/state
reconciliation; setting empty text stores an empty value rather than deleting
a key.

The boundary regression is `python3 tests/router_query_bounds.py`, also included
in `npm test -- --query-codecs-only`. It executes the same fixture natively and
as optimized Wasm, checking malformed escapes, typed UTF-8 validity, exact
pair/input/text limits and failed-update preservation. This is codec evidence;
it adds no browser location, history or signal adapter. The December24 reuse
review checked Awesome Goose, Goose Index and the pinned Apache-2.0 source/API:
retain the existing `goose-url` dependency and typed wrapper, with no migration
or additional parser.

## Struct-backed query fields

`query::read_record` and `query::write_record` specialize over a Goose struct.
An `i64`, `bool`, or `u8[..query::MAX_VALUE_BYTES]` field declares the key and
encoding. Explicit defaults apply only to absent keys. A missing required
field, malformed value, or duplicate returns the first failing field in
declaration order and preserves the preceding output. The writer updates a
candidate query and commits it after every field fits the codec. Unknown keys
already in the query retain their relative order.

The [Learn example](../learn/building/url-query.md) uses `ProductSearch`.
`tests/router_query.py` checks record names and types, unchanged outputs on
rejected updates, and native/Wasm agreement. Route association and history
still need separate integration.
