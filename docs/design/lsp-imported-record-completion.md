# Imported Goose record-constructor completion

Completion recognizes an imported constructor member such as
`helpers::Profile { ... }` using the ordinary parsed module metadata. The
bounded candidate has a record item kind, a nominal field summary, and an
explicit text edit replacing the entire member token, including any suffix
after the cursor. Edit ranges use the original UTF-16 coordinates, preserving
CRLF and non-BMP prefixes.

Inside an admitted imported constructor, completion also offers the declared
field keys:

```gsx
let profile = helpers::Profile { cou|nt: 1, label: "π 🪿" };
```

Field candidates use LSP `CompletionItemKind.Field` (kind `5`) and carry the
nominal detail `helpers::Profile.count: i64` or the corresponding supported
field type. The edit replaces the complete field-name token, including text
after the cursor, without inserting a constructor snippet or changing the
record literal. Existing imported-module visibility rules apply: public
records and fields are offered, while server-only aliases remain absent from
shared/component queries.

Unknown aliases remain empty, and an unfinished `helpers::` query offers only
records actually supplied by that imported module. This is a completion
projection, not a second parser or a declaration/indexing service. Standalone async and shared async-view function inputs use the same metadata
when their bodies are valid. Server-only aliases are excluded from component
completion; a public-record positive control verifies that the empty private
result is not a failed query. The thin VS Code client preserves Struct and
Field kinds and plain-name edits.

This slice is deliberately constructor-scoped. It does not add completion or
navigation for local record declarations, arbitrary member reads, field
references, rename, snippets, unsaved Goose overlays, or a workspace-wide
symbol index.

Proofs: `tests/lsp_imported_record_completion.py`,
`tests/lsp_imported_record_completion_privacy.py` and
`editors/vscode/lsp.test.cjs`.
