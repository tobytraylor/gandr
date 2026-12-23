# B010 bounded owned-text keys

The existing named `For` key-function syntax now admits a direct `string`
record field in addition to `i64`. Text keys use the existing bounded
`owned_text::Text` representation and live-byte equality; they do not add
fields to `KeyedMeta` or change integer-key pages.

Text-key groups retain the normal eight-slot/generation/reconciliation limits.
UTF-8 validity, canonical zero tails, duplicate keys, stale generations and
state-image validity remain enforced by the existing record and keyed checks.
The generated diagnostic `group_key` accessor remains integer-only: querying a
text-key group fails closed. Text-key verification should use the framed state
image rather than a new public accessor.

This is a bounded synchronous slice. Nested lists, dynamic capacity, async
producers, general stores and arbitrary key expressions remain unsupported.

## Reuse and verification

The December22 review consulted [Awesome Goose](https://github.com/carabistouflette/awesome-goose)
and [Goose Index](https://github.com/safdafang/goose-index). No matching GSX keyed
owner/reconciliation implementation was found. Reuse the existing adopted text
representation and `owned_text::same` live-byte comparison; retain Gandr's
generation checks and transactional reconciliation. No package or ABI is added.

[Native/Wasm checks](../../tests/keyed_text_keys.py) exercise Unicode keys,
reordering, local state, renamed generations, duplicate rejection and malformed
frame rejection. The separate [browser harness](../../tests/keyed_text_keys_browser.mjs)
checks real DOM identity in Chromium and Firefox. These are focused checks;
they do not establish general nested-list or asynchronous ownership support.
