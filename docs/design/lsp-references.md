# Compiler-owned references (B312)

Status: bounded source increment qualified. This is not workspace indexing or
rename. The installed SDK15 remains unchanged until a later publication batch.

## Protocol and scope

`textDocument/references` selects a declared GSX component name, a parsed
component opening or paired closing tag-name, or the member token of an
accepted imported helper call such as `helpers::adjust(value)`. It returns
standard `Location` objects from the current analysis's loaded GSX
source/import closure. A query positioned on either side of a paired component
tag resolves to that same component reference set. Required
`context.includeDeclaration` controls whether the trusted declaration is added.

The current scalar-binding slice also resolves checked component `signal`
declarations and immutable `let` declarations of admitted scalar types
(`i64`, `bool` and bounded strings). Same-document results can include
the declaration and cover bare reads, direct event assignments and named
synchronous callback writes, matched by compiler declaration identity rather
than spelling. Props, parameters, resources, record-valued locals, async
locals, workspace search and rename remain outside this slice. The same source
validation, deduplication and response bounds apply.

The later record-field slice accepts the field token of a typechecked member
read. It returns other checked member reads with the same resolved field ID in
the **current document**, optionally preceded by the declared field location.
Same-named fields on different nominal records stay separate. Constructor keys,
draft writes, receiver-variable queries and reads in other documents are outside
this slice. The existing source validation, physical deduplication and response
limits apply; this adds no workspace field index.

The compiler reuses component metadata, paired ELEMENT tag-name spans and
qualified CALL token spans rather than searching text. Strings, comments,
aliases by themselves and unsupported syntax have no fabricated matches.
Self-closing components, fragments and intrinsic void elements add no closing
tag-name location. Ordinary Goose helper bodies and unrelated
workspace consumers are not indexed. Querying an included file by itself sees
that file's analysis closure, not every root that might import it.

Each physical URI/range appears at most once. Locations come from source
snapshots already loaded by the parser or module scanner, with UTF-16 ranges
and escaped file URIs. Current overlays participate in normal GSX import
analysis; no mutable source is reread merely to compute a result range.
Async profile inputs retain their existing successfully parsed analysis
requirements. This feature does not make incomplete imports recoverable.

## Bounds and lifecycle

The response must fit both512 locations and64 KiB of JSON. Exceeding either
bound returns JSON-RPC/LSP RequestFailed (`-32803`), not a successful truncated
list. Invalid `includeDeclaration` parameters return InvalidParams (`-32602`).
The existing active/queued cancellation and version guards apply. A native
analysis fork computes the result without generating or compiling an
application. The VS Code adapter only forwards the request and maps locations;
it does not implement a second parser, resolver or index.

## Reuse review

Both [Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://safdafang.github.io/goose-index/) were consulted
December21. Their listed editor integrations and `goose-lsp` client are not a
GSX symbol resolver. The latter's source page was unavailable during this
review, so no API/compiler/license compatibility claim is made for it.

The pinned Apache-2.0 Goose v2026.6 toolchain documents compiler-owned
references, source-node deduplication and declaration identity in its
`docs/command_line.md` and `docs/design/language_server.md`. That is a useful
protocol/design reference and remains the ordinary Goose language server;
its Goose AST cannot replace Gandr's GSX AST. Reuse Gandr's existing native
transport, parser/import metadata and thin editor client. No new dependency
or wholesale language-server migration is proposed.

## Verification

`tests/lsp_references.py` uses real framed native LSP conversations for exact
component/helper locations, paired closing-tag locations, declaration
filtering, a shifted included GSX overlay, CRLF/non-BMP call positions, URI
escaping, negative token selection, invalid parameters and active/queued
cancellation. It accepts512 locations,
rejects513, and independently rejects a sub512 result exceeding64 KiB. Fixture
file inventories and bytes remain unchanged. Ordinary Goose helper overlays
are not claimed; declarations use the module scanner's disk-backed metadata.

`tests/lsp_closing_references.py` additionally verifies paired and nested
markup, queries positioned on a closing name, unsaved source shifts, UTF-16
CRLF/non-BMP ranges, and self-closing, fragment and intrinsic-void negatives.

`tests/lsp_references_profiles.py` verifies exact helper call/declaration
locations in standalone async and shared async-view inputs. The thin editor
test exercises exact locations, declaration filtering, cancellation, stale
versions and existing workspace trust. Existing native LSP checks still pass.
The authored four-file example is
`examples/tooling/lsp/{Invalid.gsx,Correct.gsx,References.gsx,helpers/helpers.goose}`;
the code-only catalog and editor guide display those actual files.

Evidence is under `build/dec21-lsp-references/`. Rebuilding only the compiler
was sufficient. The small positive example's three generated application files
remain byte-identical before/after the LSP change. No full site build, SDK
publication, listener or consumer dependency was needed.

## December26 — imported enum variants

References also recognize exact qualified enum variant expression nodes, with
optional declaration inclusion using the imported enum origin metadata. The
same UTF-16 formatter, physical span deduplication and existing response bounds
apply. Two requests extend the existing references fixture. Ordinary Goose
helper-body uses and unrelated workspace consumers remain outside this bounded
closure. Standalone inline enum origins are now retained by the source compiler.


## December26 — declared function references

Supported function inputs now resolve same-file declared async/sync functions
from call/declaration tokens. Results reuse `append_reference` source validation,
physical deduplication, UTF-16 conversion and 512/64KiB bounds. The declaration
is included only when requested. Existing profile queries verify both modes and
a parameter-token negative without emitting application files. Cross-file
indexing, ordinary helper-body analysis and rename remain pending.


Inline async enum member references can now start from a declaration token as
well as an expression use. Retained source origins identify those tokens;
`includeDeclaration:false` returns only actual uses. A matching bare variable
name is not treated as an enum type. Two requests extend the existing standalone
conversation, preserving its Unicode and source-output checks.


Typechecked record reads now retain a declaration-field identity for bounded
hover/definition, including local and imported nominal records. This metadata
does not implement field Find References or rename. The same-source LSP tests
and canonical Records example are recorded under continuous `typed-member-nav/`.
