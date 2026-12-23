# Imported Goose record-constructor navigation

The language server recognizes a qualified imported record constructor such as
`helpers::Profile { count: 1, label: "π 🪿" }` using the same parsed GSX node
that lowering validates. Hover reports the nominal imported record and its
bounded field types; definition returns the helper source URI and the exact
record-name range recorded by the module scanner. Field names inside the
constructor also retain compact source spans and navigate to their declared
field origins.

The bounded field-name slice preserves source positions through CRLF lines, non-BMP text,
comments and whitespace around `::`. Alias-only positions, strings, comments,
local record constructors and the character immediately after the final name
return the protocol's empty result. The default GSX analysis and the prepared
standalone `--async` and shared `--async-view` profile queries are covered by
`tests/lsp_imported_record_profiles.py`. This feature does not add overlay
indexing, field-read navigation, rename, a second parser or arbitrary
cross-package symbol search.

The proof is `python3 tests/lsp_imported_records.py`. It covers both the
temporary CRLF fixture and the canonical source pair
`examples/tooling/lsp/Records.gsx` plus `examples/tooling/lsp/helpers/helpers.goose`.
It complements `tests/lsp_imported_functions.py`; neither proof writes workspace
source files.

An unknown qualified record remains a compiler diagnostic, not an invented
navigation target: `helpers::Missing { ... }` reports M004 at the authored type
name and identifies the defining import/module context. The code-only
`examples/tooling/lsp/UnknownRecord.gsx` example pairs this actionable failure
with the repaired `Records.gsx` constructor; it does not add a new profile or
admit unknown records.
