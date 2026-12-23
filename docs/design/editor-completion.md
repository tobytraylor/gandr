# Compiler-owned GSX completion

The native LSP owns completion and closing-tag analysis. The VS Code extension
forwards standard requests and converts the returned completion items or text
edits; it does not parse GSX or infer component signatures.

The cursor classifier in `packages/compiler/completion_context.goose` recognizes
tag and attribute positions while excluding comments, strings and interpolated
expressions. Completion filters the compiler's supported intrinsic tags,
attributes and applicable events by the typed prefix. Already supplied
attributes are omitted; components receive their declared props and callbacks
rather than arbitrary DOM attributes. Closing edits handle unmatched ordinary
tags and fragments, without duplicating existing closers or closing void tags.
Completion items that replace a typed tag or attribute prefix carry an explicit
LSP `textEdit` range. The range is derived from the original document bytes and
converted to negotiated UTF-16 line/character coordinates; it never points
into the completion-only projection. Applying `<Ca` → `Card` or `<Card ti` →
`title` therefore replaces the prefix instead of appending to it. Original
CRLF and Unicode bytes remain unchanged outside that range.
When the cursor is inside an existing tag, closing-tag, or attribute name,
the replacement extends through the remaining name token (`<Ca|rd>`,
`ti|tle=` and `</di|v>`). Quoted attribute values are not treated as names and
are never included in a completion edit.

For component metadata, `completion_projection.goose` preserves imports, type
declarations and complete function signatures, replacing function bodies with
parseable placeholders. The ordinary parser and import resolver analyze that
completion-only input in the isolated analysis process. The original text still
determines cursor positions. Incomplete signatures yield no invented metadata;
diagnostics, normal compilation, hover and definitions retain their own paths.
Unsaved imported components use the existing overlay mechanism.

This increment does not provide async project configuration, arbitrary recovery
of incomplete imported modules, references, rename or a general Goose language
server. B312 remains open for that work. VSIX 0.0.10 enables GSX on-type
formatting and accepts an explicit project-local `gandr` launcher, including
`${workspaceFolder}` expansion. Published SDK 0.1.0-beta.1 predates this increment.

Reuse review: Awesome Goose and Goose Index were consulted for this work. Reuse
Gandr's compiler parser, module resolver and native LSP; no new library or
editor-side semantic implementation is needed. Ordinary Goose editing continues
to use upstream Goose's LSP.

Focused proofs are `tests/completion_context.py`,
`tests/completion_projection.py`, `tests/lsp_completion_context.py`, the existing
LSP/failure tests and `npm test --prefix editors/vscode`. The completion test's
`--command` option repeats its requests against a separately packaged compiler.
These checks exercise stdio and provider behavior; they do not claim a VS Code
extension-host UI or Marketplace publication.

The client suppresses cancelled and stale results. The native server handles
a matching `$/cancelRequest` for active analysis or formatting workers and for
requests still in its bounded FIFO: active work aborts/reaps, while queued work
is marked cancelled and answers `-32800` without starting a worker. Typed numeric
and string IDs are matched exactly; notification and malformed frames retain
their normal handling. See [the transport contract](lsp-cancellation.md).
Completion-only projection state is changed in
the forked child, which exits after one analysis, so it does not persist into
the parent or a later request.
