# Compiler diagnostics

The resumable and filesystem-site project CLI exposes the same source records through
`gandr check [PATH] --diagnostics json`. Success is quiet; native generated-code
validation is still performed, with bounded native error details and null
source/code metadata when no GSX provenance is available. Configuration errors
use the same unclassified format, with bounded native compilation/trap details
when a build command fails. Successful command output stays on stderr, keeping
JSON success quiet. The shared log reader avoids cutting UTF-8 sequences.
Filesystem checks forward GSX page/shared-source records unchanged, use isolated
temporary page outputs and preserve published artifacts. Discovery/native-tool
failures use the existing unclassified record with null GSX provenance. Ordinary
text checks retain their behavior. Focused proof:
`tests/project_json_diagnostics.py`, with SDK argument/pin routing in
`tests/native_watch_cli.py`. This reuses the compiler formatter, argument parser
and existing native checks, without another diagnostic schema or dependency.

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
  "message": "unknown component Missing",
  "code": "GSX001",
  "location": {
    "file": "SOURCE",
    "line": 1,
    "column": 21,
    "columnUnit": "unicode-codepoint"
  },
  "excerpt": {
    "text": "fn App() { return (<Missing />); }",
    "caretColumn": 21,
    "columnUnit": "unicode-codepoint"
  },
  "hint": "supported components: App",
  "help": {
    "path": "docs/diagnostics/GSX001.md"
  }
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

The December21 source increment adds `GANDR-M023` for async argument-type
mismatches and `GANDR-M024` for arity mismatches. Local and imported calls name
the function, one-based argument or argument counts, and nominal expected and
received types. Human hints and JSON `help.path` use the shared guide registry.
The actual bad/correct guide bodies run under the async profile in
`tests/async_diagnostic_messages.py`; their documentation fences explicitly
skip the default synchronous compiler. Four positive profiles retain identical
generated application bytes. Broader classifications remain pending.

Callback argument, owner-signal assignment, flush-result and returning-result
mismatches also include authored expected/received types and retain the actual
argument/assignment/result source location. These callback sites keep `code:
null` rather than assigning an unrelated repair classification. Focused checks:
`tests/callback_diagnostics.py`, including CRLF/Unicode and included source.

The same focused lane now checks callback names/argument counts, component
value and fn-signature mismatches, missing props, and inherited context type,
signature and missing-provider errors. Component errors point at arguments or
the invocation; context errors use the authored `from(...)` requirement.
Existing codes remain unclassified at these sites. Runtime/admission rules
are unchanged; the nearest-ancestor lookup is not a new context model.

December26 extends M023/M024 to imported Goose helpers in ordinary GSX. Type
errors name the qualified helper, one-based argument, expected type and received
type, preserving nominal enum/record names; arity errors report both counts.
The existing authored argument/call locations and shared repair links remain.
`tests/imported_helper_call_locations.py` covers scalar/text/nominal mismatches,
included CRLF/Unicode source and retention of prior generated outputs.

Reuse review: [Awesome Goose](https://github.com/carabistouflette/awesome-goose)
and [Goose Index](https://github.com/safdafang/goose-index) were consulted for
this increment. Reuse Gandr's existing async type-name formatter, diagnostic
registry and AST provenance; a generic logger or command runner would not
replace compiler-owned type information. No additional dependency is needed.

`location` is `null` when the compiler does not have a trustworthy position.
When `location` is known, `excerpt` contains the normalized authored source
line and a one-based Unicode-codepoint caret column. When the position or
source snapshot is unavailable, `excerpt` is `null`; the compiler never
manufactures a span. The excerpt is intentionally a complete line in this
CLI format. The LSP separately uses a bounded response and can retain compact
diagnostics when an excerpt will not fit. Selected classified errors include a
`help.path` pointing to a version-matched guide shipped under `docs/diagnostics/`; other errors omit
`help`. The path is relative to the Gandr SDK/framework root and is not a
network URL.

The ordinary compile command remains fail-fast and does not emit fix-it
edits. The initial five repair sites above describe the first implementation;
the current registry also includes the imported-module and async-call codes
documented below. Failures without an assigned code still use `code: null`.
Compiler-owned LSP checks reuse these diagnostics and collect selected classes
of errors; see [bounded editor diagnostics](lsp-multiple-diagnostics.md).
Neither interface claims complete semantic source provenance or general
parser/type-error recovery.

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
uses the same metadata in CLI and compiler-owned editor queries.

Unknown expression bindings likewise retain the parser's authored name
position, including the originating file and source snapshot for imported
components. Their message, unclassified `code: null`, and no-help behavior
are unchanged; only trustworthy `location`/`excerpt` fields are populated.

Event assignment diagnostics now retain the authored action token as well. The
read-only `GANDR-R003` path, invalid setter path and writable-signal type
mismatch path report exact file, line, Unicode-codepoint column and excerpt,
including actions in an included component with CRLF and non-BMP text before
the handler. The focused check also verifies that a rejected compile preserves
the preceding valid output tree. This is source provenance only; it does not
widen assignment typing or add recovery.

R001 called-signal repairs and R002 tracked-let repairs now carry their existing
AST source snapshots as well: R001 points at the called name, R002 at the start
of the initializer expression. Their stable codes, messages, hints and offline
guide paths stay unchanged. CLI text/JSON checks cover included components,
multiline expressions, CRLF and non-BMP characters, preserving all previous
generated files and authored sources on rejection. The LSP verifies UTF-16
ranges and included-file related information; unrelated unlocated failures
retain their conservative null fallback. The actual guide corrections compile
and execute natively. Run `npm test -- --reactive-diagnostics-only`.

For this B084 increment, Awesome Goose and Goose Index were rechecked. The
listed command-fixture/editor tools do not supply GSX binding provenance;
reuse `Node.file`/`source_text`/`pos`, `error_node` and the existing compiler/LSP
diagnostic path. No additional library, parser or diagnostic representation is
needed. This is a bounded feedback repair, not a measured authoring speedup.

The contract is covered by `tests/diagnostics.py` and the focused B225 checks
in `tests/diagnostic_hints.py`; generated fixtures and
reports belong under `build/diagnostics` and are not authoring sources.


## Historical LSP foundation — December17 (B312)

This section records the original foundation. Current editor capabilities and
limits are documented in the [editor reference](../reference/editor.md); later
hover, definition, completion and selected references/rename work supersede
the initial pending-feature list below.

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

## Imported record guidance — December22

M009 and M010 now use the shared offline help registry for unsupported imported
record fields and empty imported records. The former includes fixed versus
bounded text arrays and literal byte capacities; the latter is a current Gandr
bridge limitation, including unused declarations in the imported closure.
`tests/imported_record_diagnostic_guides.py` checks the actual source group with
native/executed-Wasm output, exact diagnostic tokens and retained output bytes.
`tests/imported_record_guide_examples.py` extracts the four real guide fences
and supplies their imported-helper context. No separate diagnostic engine,
package or runtime layout is introduced.

M011/M013 guidance additionally covers imported direct-field counts and portable
extern declarations. The corrected default-profile nested shape retains all
nine scalar values; it does not widen the standalone async leaf bound or add
a host binding. `tests/imported_helper_boundary_guides.py` and
`tests/imported_boundary_guide_examples.py` cover source locations, output
preservation, native/Wasm results and the actual guide fences.

M016/M017 guidance covers helper namespaces and alias-derived native build
sidecars. Missing namespaces use the imported file start as their repair
location; present namespaces retain their actual name token. Package fixtures
and extracted guide contexts verify provenance and preserved prior output.

M005/M006 now have executable incomplete-body and portable-capability repairs.
Body scanning distinguishes name, string and punctuation tokens, preserving
quoted capability names, braces and EOF-marker data. The change reuses the
existing lexer, without an extra scan or runtime layout change. Native/Wasm
fixtures, actual guide contexts, prior-output preservation and a byte-identical
captured successful emission pass; compilation throughput was not measured.

M001/M002 explain imported text result ownership and parameter borrowing. Native
Goose controls accept the rejected signature examples; the help text identifies
Gandr's narrower bridge policy rather than inventing a Goose restriction.
`tests/imported_text_signature_guides.py` checks native/Wasm Unicode/escaping,
exact helper tokens, owned/non-u8 parameter rejection, retained output and the
four actual guide fences. Only offline help mappings change compiler behavior.

Imported function-body block comments now follow pinned Goose's nested-comment
behavior before capability or brace checks. Unterminated comments report M005
at the opening delimiter; real operations following comments retain M006 at
the operation token. The repair reuses lexer tokens and scans comment bytes
in place; expression/signature comment syntax and application ABI are unchanged.

M007/M018 guidance covers portable imports and quoted relative helper paths.
The path resolver now receives the original import-token offset at both
portable and native-header call sites; non-relative path rejection has an
actual importer location instead of null. Admission and resolution rules are
unchanged. A relative path whose helper cannot be resolved also uses M018 at
that known token, with the existing file/package lookup order and a concrete
restore-the-dependency repair. Focused portable native/Wasm, guide-context and
retained-output checks are in `tests/imported_helper_import_guides.py`; missing
portable and native-header targets retain the importing helper filename.
Native-adapter runtime is not newly qualified by this diagnostic slice.

M015/M019 guides explain portable top-level declarations and cyclic helper
imports. Known recursive edges forward their existing path token into M019;
unknown entry edges keep null fallback. Portable native/Wasm, actual guide
contexts, retained output and existing graph/diagnostic checks pass. This is
not a general purity proof or runtime task wait-graph analysis.

M020/M022 guidance keeps package identity and native/portable roles explicit.
The existing guards now retain the conflicting import path and its importer
file when that provenance is available; transitive conflicts point to the
helper import that introduced the conflict. Unknown provenance retains the
null-location fallback. Source-backed mixed-role and alias cases preserve
output; separate portable native/Wasm and
controlled native resource rendering pass with actual guide contexts. The
current module-scanner code-string audit finds20 codes with offline guide
paths. This is selected module admission coverage, not all compiler errors,
all code paths or complete static verification.


## Current classified coverage — December22

The shared `diagnostic_help_for` registry currently maps27 explicitly emitted
code strings to version-matched offline guides:

| Area | Current classified sites |
| --- | --- |
| Components | GSX001 unknown component; GSX002 unknown prop. |
| Reactive declarations and writes | R001 called signal read; R002 tracked `let`; R003 read-only write. |
| Imported modules | Twenty emitted M-codes cover supported types/signatures, body scanning, declarations, fields, packages, imports, graph and profile boundaries. |
| Async calls | M023 argument-type and M024 argument-count mismatches, for local and imported calls. |

The module codes are M001, M002, M004–M013, M015–M020, M022 and M026.
M003, M014 and M021 are not emitted module-scanner codes; the gaps in numbering
do not mean missing guides. M026 is also used for public server-function record
profile guards. Codes classify repair categories, so one guide can cover
several related rejection sites.

This count is a source inventory, not a claim that every error, branch,
compiler profile or runtime failure is classified. Existing retained-output,
source-position, native/Wasm and actual-guide-context proofs remain separate
from the inventory. The frozen module checkpoint is recorded in
[the durable backlog](burndown.md); the installed SDK keeps its own publication
provenance.

Both [Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://github.com/safdafang/goose-index) were revisited for this
review. Reuse the existing compiler registry and source metadata for this
contract clarification; no additional diagnostic engine or dependency was
introduced or qualified.


## Direct helper path provenance — December22

Direct ordinary Goose imports retain their quoted path's original offset on
compiler-only import-edge metadata. Missing targets and existing absolute-path
rejections reuse M018 in default components, standalone async inputs and shared
async-view functions. Direct project-local spellings and file/package lookup
order are unchanged. December29 extends M018/M019 to known dotted GSX
component edges: missing targets and cycle-closing imports retain the leading
dot position in the actual importer, in default and private async-view inputs.
Their existing offline cards now describe those repairs too.

An earlier imported component/helper can replace the shared source context.
The import-only error wrapper restores the actual importing file, including an
unsaved editor overlay, only when reporting a failure. The generic path joiner
remains free of that source mutation, preserving Markdown/link callers and
avoiding an extra source read on successful import resolution.

The corrected component executes natively and in Wasm. Three CLI input profiles
verify exact CRLF/Unicode file/token attribution, supported repair and retained
output; an actual default-profile LSP conversation verifies an unsaved buffer's
range, error clearing and no source writes. Successful emissions in all three
profiles are byte-identical to the prior frozen native compiler with identical
project/framework inputs. These are not new SDK-consumer or universal-editor
claims. See `tests/direct_helper_import_diagnostics.py`,
`tests/lsp_direct_helper_imports.py` and the source-backed
[teaching group](/learn/examples/direct-helper-imports).

This reuses the existing module resolver, parser offsets and common guide
registry. No second diagnostic engine, package resolver or runtime/state ABI
was introduced; the library-reuse assessment above still applies.

## Direct event member writes — December26

The shared action parser distinguishes a dotted assignment/increment from a
method call before applying the ref-operation gate. It reports the actual
root target position, explains that direct writes are unsupported, and qualifies
the owner/draft repair by profile support. Props and derived values remain
read-only. This diagnostic stays unclassified because parsing has not resolved
the target's type/authority. Focus/blur parsing and unsupported-method feedback
keep their existing behavior.

The existing event-assignment location proof covers included CRLF/Unicode,
flat/nested paths, compound/increment forms and unchanged output. Native/actual
Wasm selected-record checks retain valid owner updates and reject alias writes.
Reuse the current token cursor/source positions: Awesome Goose and Goose Index
were consulted, with no external parser or diagnostic engine indicated for this
frontend branch. No library, runtime, state ABI or direct-write admission changes.

## Prop/context value calls — December26

Prop/context values are not signal getters. Their existing rejection now
reports the authored call/read position through the same AST provenance helper
used by other reactive errors. The existing message, null code and absent repair
card/hint remain unchanged. Typed callbacks still take their separate callable
path; bare values retain normal read behavior.

`tests/reactive_diagnostic_locations.py` covers text/JSON parity, included
CRLF/Unicode and retained source/output bytes, with positive bare-read/callback
controls. Rechecked Awesome Goose and Goose Index; reuse the existing node and
error helper rather than adding a parser, diagnostic engine or dependency.
This qualifies CLI provenance, not a fresh editor/browser/SDK campaign.

## Record and expression type feedback — December26

Record construction reuses the existing expected-type formatter to report
`Record.field`, expected type and received type at the initializer. Cardinality
failures keep their established prefix with record/count context; duplicate
fields use the parser's trusted member-name offset and source snapshot. No
field is inferred, defaulted, coerced or admitted by this reporting change.

Existing unary/binary/record-operator/conditional failures use expression-node
provenance. The caret is the expression start, not an invented operator-token
span. Unary failures include the received source type; binary type names remain
nominal. Existing test lanes check exact JSON/text positions and rejection
without modifying generated outputs. Awesome Goose and Goose Index were
consulted; reuse the compiler type table and error-node helper, with no added
library, diagnostic engine or runtime ABI.

## Unknown record members — December26

Record lookup failure identifies `Record.field` and enumerates declared fields
in declaration order. Imported records use the authored qualified type name.
The shared parser preserves a member token offset separately from the expression
start, so ordinary/nested/async reads point at the missing member without
changing the expression location used by other diagnostics. Record initializer
names reuse their existing offsets. Internal lookups without a source node retain
the context message but do not invent a location. Draft/mutable path token
provenance is not extended by this slice.

The reused callback/type-feedback test covers exact messages and source-backed
locations, valid reads, text/JSON agreement and retained generated output. No
new code/card, fuzzy name matcher, runtime behavior or schema is introduced.

## Draft/index and mutation feedback — December26

Owner-update source/authority errors carry the target token. Parsed draft paths
preserve each member's authored position; shared record lookup uses those
positions for missing fields and invalid scalar intermediates. Draft RHS and
index mismatches report received types at the erroneous expression.

Ordinary indexing validates both ends of the bounded-list type range before
looking up record metadata. This closes the reproduced enum-index compiler
bounds error; enum/scalar indexing now rejects as a normal source diagnostic.
A noninteger index is reported separately at the index expression. Existing
valid indices, range behavior and draft authority are unchanged.

Async scalar/record mutation errors identify the target path and authored
expected/received types. The change reuses `source_type_name` and function
provenance; no new conversion or mutation category is admitted. Unknown guide
IDs list available IDs in the existing `unknown-topic` error. Reuse existing
Goose token/type/error metadata after checking both ecosystem directories;
no external matcher or diagnostic framework is added.

## Async declaration and record-initializer feedback — December26

Mutable async paths carry individual source nodes, so missing fields and
non-record intermediates retain their member positions even with spacing and
Unicode before the statement. Duplicate parameters are diagnosed while parsing
the signature; duplicate locals retain the declaration name position. Unknown
mutable targets identify the missing binding without inventing a repair outside
the existing `var` contract.

Async record literals report authored record/field names and expected/received
types/counts, with member-token duplicate/unknown errors. A name-only preflight
preserves the existing declared-field ordering of value lowering. The existing
async feedback table and affected native/O2 mutation trace cover the increment;
no new runtime/type admission or generalized recovery is claimed.

Default literal-zero division/remainder failures now retain the divisor's source
node after normal operand-type validation. The narrow check recognizes direct
`0` and unary `-0`; it does not evaluate arbitrary constant expressions or alter
dynamic arithmetic. Existing Goose checks already reject these literals, even
inside short-circuit expressions. Misspelled enum variants similarly list the
registered qualified members without bypassing server-private type checks.

December26 scope hints: an unknown value binding includes up to sixteen current
binding names in declaration order, while preserving its unclassified code and
source location. Default scopes omit setter-only names and include updater
parameters; async scopes include declared parameters and locals. This is an
actual-scope inventory, not fuzzy correction or workspace name inference.
Unreachable async statements use their own trusted AST position.

Tag and attribute provenance uses the actual name token after trivia, including
Unicode comments. The B225 check now expects the authored prop identifier rather
than its preceding separator. CLI and LSP continue sharing the same AST origins.

Unsupported intrinsic attributes use the trusted ATTR source span. A common
`className` mistake retains its error and adds `use class for CSS class names`.
User-declared component props keep their ordinary prop rules; this is an error
repair hint, not an additional HTML attribute spelling.


Async operand feedback names the operator and expected/received types. Conditional test errors identify the bool requirement; branch errors name both types. Type labels are allocated before borrowing shared text-arena views. The existing async feedback table covers these diagnostics; codes and type gates stay unchanged.


Unknown async-profile calls retain their message/code/location and add a
bounded declared-function hint. The inventory follows declaration order and
omits the current recursive function, private server helpers and calls excluded
by synchronous/mutation context. Imported helper names are not guessed. The
existing feedback table and private-boundary check assert exact hints and
unchanged prior output.


Inline enums declared in the server input now use the same private-value error
as imported server enums. The compiler records ownership while parsing instead
of guessing from an unqualified name. Rejected shared reads retain source
locations and previous output; moving a deliberately shared enum to the shared
functions input is the supported repair.


December26 built-in property diagnostics now identify the member token for
unsupported bounded-string/list properties in default GSX and bounded strings
in async functions. For example, `label . length` reports the existing `.len`
rule at `length`, retaining included-file provenance. The current reactive and
async feedback tables cover the error, Unicode/CRLF coordinates, valid `.len`
and retained generated output. No property alias or runtime behavior is added.

Default GSX conditional errors distinguish the boolean test from incompatible
branch types. Conditional class errors identify the class and its received
type, and invalid array items point at their own expressions. These use existing
nominal type labels and the same text/JSON/source-output preservation checks;
they do not change conditional evaluation, class updates or dependency masks.
