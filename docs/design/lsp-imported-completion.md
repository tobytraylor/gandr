# Imported helper completion

The compiler LSP offers a bounded member list when the cursor is in a
validated `alias::member` expression and the alias is an ordinary imported
Goose package already loaded by the current analysis. Candidates come from the
existing `ImportedFunction` table, including the function's parameter and
result types; the completion edit replaces the full member token, including
any suffix after the cursor. The normal 64-item response limit and
original-source UTF-16 ranges apply.

This is deliberately narrower than general expression completion. Comments,
quoted text, plain element text, dotted objects, invalid aliases and unknown
modules return no candidates. The first slice does not execute helpers, infer
modules from names, or promise unsaved `.goose` helper overlays. Ordinary GSX
member prefixes at the end of an incomplete body use the existing completion
projection. Async-view components retain that projection too, including
incomplete component tags. Standalone/shared async function inputs must remain
valid for their profile parser; failed function analysis returns no completion.

The implementation reuses compiler module resolution and imported-function
metadata rather than adding a second type checker or editor-side parser.
Awesome Goose and Goose Index were reviewed for a reusable Goose LSP/library;
no drop-in GSX member-completion implementation was identified, so no new
dependency is introduced.

Focused evidence: `tests/lsp_imported_completion.py` covers prefix filtering,
UTF-16 edits with CRLF/non-BMP text, fragment/void markup boundaries,
attribute expressions, and negative comment/string/plain-text, unknown-alias,
and dotted-object cases. Profile and async-view component coverage is in
`tests/lsp_imported_completion_profiles.py`.
