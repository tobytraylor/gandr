# Compiler diagnostics (B084 first slice)

Gandr's compiler keeps its historical fail-fast text diagnostics by default.
An opt-in machine-readable mode is available with:

```text
gsxc SOURCE --diagnostics json --out DIRECTORY
```

JSON mode emits one fatal diagnostic object on stdout and suppresses normal
successful-build status text. Bootstrap/build logs remain on stderr. The
current format is deliberately small:

```json
{
  "format": 1,
  "severity": "error",
  "code": "GANDR-R001",
  "message": "...",
  "location": {
    "file": "SOURCE",
    "line": 1,
    "column": 1,
    "columnUnit": "unicode-codepoint"
  },
  "excerpt": {
    "text": "fn App() { return (<Missing />); }",
    "caretColumn": 26,
    "columnUnit": "unicode-codepoint"
  },
  "help": { "path": "docs/diagnostics/GSX001.md" }
}
```

`code` is either a stable repair-guide identifier or `null` when the compiler
has not classified the failure. Format 1 keeps the field additive so existing
consumers can ignore it. The initial classified codes are `GSX001` (unknown
component), `GSX002` (unknown component property), `GANDR-R001` (called a
first-class signal read), `GANDR-R002` (tracked value declared with `let`) and
`GANDR-R003` (write to a read-only prop/derived signal). They identify the
supported correction represented by the accompanying hint; they are not a
promise that every compiler error has a code yet.

`location` is `null` when the compiler does not have a trustworthy position.
When `location` is known, `excerpt` contains the normalized authored source
line and a one-based Unicode-codepoint caret column. When the position or
source snapshot is unavailable, `excerpt` is `null`; the compiler never
manufactures a span. The excerpt is intentionally a complete line in this
first slice, with long-line handling left for a later bounded-diagnostics
increment. For the five classified repair codes, `help.path` points to a
version-matched guide shipped under `docs/diagnostics/`; unclassified errors
omit `help`. The path is relative to the Gandr SDK/framework root and is not a
network URL.

The first slice does not infer semantic spans through includes, recover to
report multiple errors, emit fix-it edits, or provide an LSP. Five common
repair sites now have stable codes as described above; all other failures
remain unclassified. It intentionally does not claim complete source
provenance.

Three supported errors carry conservative repair hints: old getter-call syntax
should use a bare signal read; a reactive `let` should use `signal` or an
intentional `untrack(...)` snapshot; and props/derived signals are read-only.
These hints do not reintroduce removed Solid APIs.

Unknown capitalized GSX elements and unknown component properties are also
strict errors with bounded, declaration-order `supported components:` or
`supported props:` hints. The opening-tag name and attribute name retain their
original source positions through the shared AST, so text and JSON diagnostics
point at the name being repaired. The list is intentionally deterministic and
bounded; Gandr does not guess with fuzzy suggestions. Included component nodes
retain their included filename and source snapshot, so lowering reports the
included file rather than applying its offset to the main page. Lowercase
unknown HTML elements retain the existing intrinsic-element diagnostic. This
remains a diagnostic convenience, not a language-server.

Unknown expression bindings likewise retain the parser's authored name
position, including the originating file and source snapshot for imported
components. Their message, unclassified `code: null`, and no-help behavior
are unchanged; only trustworthy `location`/`excerpt` fields are populated.

The contract is covered by `tests/diagnostics.py` and the focused B225 checks
in `tests/diagnostic_hints.py`; generated fixtures and
reports belong under `build/diagnostics` and are not authoring sources.


## Compiler-owned LSP direction — December17 (B312)

Toby selects the upstream Goose packaging model: a language-server mode in our
Goose-written compiler/toolchain, with shared analysis/diagnostics and a thin
editor client. A separate editor-side GSX parser/type checker is not the plan.
Keep ordinary Goose support delegated to upstream where practical. The command
spelling, staged LSP capabilities, nonfatal analysis entry point and generated
Goose/source mapping need design/proofs at pickup. The protocol's negotiated
position encoding must be distinguished from current compiler JSON columns.

Upstream documents `goose lsp` over stdio, `--stdlib` and `--probe`; it reports
editor features without fetching packages. See [upstream CLI reference](https://github.com/aardappel/goose/blob/master/docs/command_line.md#10-the-language-server).
The B314 foundation now implements native `gsxc --lsp`, also exposed as
`gandr lsp`, plus a thin trusted-workspace VS Code client. Full-document changes
and versioned diagnostics use the same compiler parser, imports and lowerer.
Unsaved GSX buffers overlay disk, including imports; closing an overlay restores
disk input and rechecks open roots. Positions are explicitly UTF-16 for LSP,
separate from the CLI's codepoint columns.

Analysis forks an isolated worker so existing fatal diagnostics cannot terminate
the protocol process. The C sidecar supplies bounded stdio framing and process
mechanics; protocol/document policy and language analysis remain Goose. Each
worker has a three-second limit and is collected; Linux workers die if their
parent exits. No application build, generated outputs, build-config execution or
package fetching occurs during a check. The parent owns at most16 documents of
256 KiB each and accepts1 MiB frames. Standard compile behavior is unchanged.

The first analysis profile is synchronous GSX with a zero-prop root. A standalone
component needing props is parsed and checked through an open consuming root.
Import failures without an edited-root location name the origin and use a
root-level anchor; no fabricated imported span is assigned to the root.
Component completion, hover, definition and current-document outlines now reuse
the compiler AST. LSP document formatting invokes the same native SDK formatter
as the CLI through a bounded private worker; unsaved text returns UTF-16 edits
without source writes. References/rename, semantic tokens, asynchronous
cancellation, profile-aware context and nonfatal multi-error recovery remain B312 work.
Ordinary Goose is still delegated to upstream rather than duplicating its type
checker. An eventual browser compiler must exclude/adapt this POSIX-only editor
worker layer (B094); no browser LSP execution is claimed.

Both Goose library directories were reviewed at pickup. The listed
shetautnetjer/goose-lsp is a client library, not compiler analysis; its tagged
README/source/license could not be retrieved for qualification. Reuse our compiler
and the standard LSP protocol rather than add an unqualified dependency.
Evidence: tests/lsp.py, editors/vscode/lsp.test.cjs and build/ssg-lsp.

## Async expression locations — December18

Async function errors can now use actual argument/expression/return AST positions
against the originating function's stored source snapshot. The shared parser
records token positions for literals, compound/member/index and conditional
expressions; async statement nodes record their starting token. This does not
change AST value semantics or create synthetic spans. Existing missing-path/
graph fallback locations and default-profile diagnostics remain intact.

Seven real CLI cases verify the canonical invalid argument +repair, Unicode
codepoint columns/source excerpts, literal/compound return mismatches, unknown
names and separate function-input source attribution. Existing diagnostics,
excerpt/hint, LSP, outline/formatting and helper/cycle checks are retained. See
tests/async_diagnostic_locations.py and examples/tooling/async-diagnostics.
No new JSON schema, stable code or language-analysis library is introduced.

Async type/arity messages additionally name the called function, public argument
number, expected/actual source-level types and expected/received counts. Return
mismatches name the function and both types. Record labels preserve authored
names (User/Product), not generated Record_ names. Stable message prefixes and
format1/schema/codes/locations remain unchanged. Nine CLI cases, including
nominal-record and arity errors, pass against both checkout and packaged native
compiler. Text labels are resolved to handles before borrowing arena views.
