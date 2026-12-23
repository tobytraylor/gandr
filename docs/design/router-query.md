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
uppercase percent escapes. A malformed query invalidates the complete parse.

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
