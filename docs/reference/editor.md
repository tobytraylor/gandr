---
title: "Editor and language server / Gandr"
description: "Use compiler-owned GSX diagnostics and formatting from VS Code or another LSP client."
eyebrow: "TOOLING REFERENCE"
---

# Editor and language server

The native GSX compiler has a stdio language-server mode. The VS Code extension
is a thin client: it forwards edited text and displays the compiler's diagnostics.
It also provides TextMate highlighting and the existing Goose-written formatter.

Included-file errors retain their actual source location. An editor can navigate
to that file through the diagnostic's related information; its position uses
UTF-16 columns, including for characters outside the basic multilingual plane.
When no trustworthy location exists, the compiler supplies no invented related
range. Repair-guide paths and source excerpts also remain in diagnostic data
for editor integrations; this metadata does not itself add a repair action.

Parsed documents can report several definite unknown-component tags, unknown
component prop names, missing required props and scalar-literal prop-type mistakes together, including errors in included components and
markup-valued [`Children`](children.md) props. Prop names are checked against the component's
normal declaration metadata, so generic callback props and named [`Children`](children.md)
parameters are accepted without a second editor-only type table. Missing required
callbacks are reported too; nested `children`, explicit named slots and empty
Children defaults retain their ordinary rules. This bounded
preflight stops at 64 diagnostics or its 48 KiB collected-record budget. Each
record first attempts its complete source excerpt; only when that record would
exceed the remaining budget (or the per-record bound) is it compacted. A compact
record omits the excerpt but keeps the repair code, guide, and an exact internal
UTF-16 point when the source prefix is valid UTF-8. Invalid UTF-8 never produces
a fabricated related range. Direct number/boolean/string values for declared
`i64`/`bool`/`string` props use the normal expression checker and expected/received
messages. Other expressions retain normal checking. It does not recover arbitrary syntax, type errors,
or lowering failures. Malformed syntax and the normal CLI still follow their
fail-fast diagnostic paths; CLI format-1 excerpts and fail-fast ordering are
unchanged.

## Start the server

An installed tool bundle exposes:

```sh
gandr lsp
```

For a contributor checkout, use `scripts/gandr lsp`, or invoke the compiler
endpoint directly. Explicit shared definitions and an entry name can be supplied
to the direct endpoint:

```sh
scripts/gsxc --lsp --include components.gsx --root Page
```

The endpoint uses normal LSP Content-Length framing on standard input/output.
Compiler/bootstrap messages stay on standard error. It is not an HTTP service.
The installed native endpoint needs no separately installed Node or Python.

## VS Code

For a local checkout, build and install the private VSIX:

```sh
python3 scripts/package-vscode.py
code --install-extension build/gandr-gsx-0.0.12.vsix
```

The same versioned package is available from the running Gandr site at
[`/downloads/vscode/gandr-gsx.vsix`](/downloads/vscode/gandr-gsx.vsix). The
download manifest at [`/downloads/vscode/manifest.json`](/downloads/vscode/manifest.json)
contains the package version, byte count and SHA-256 checksums for the VSIX and
the portable Goose/GSX/Markdown grammar files. Download the manifest with the
package and verify the recorded hash before installing it:

```sh
curl -fsSLO https://your-gandr-host.example/downloads/vscode/gandr-gsx.vsix
curl -fsSLO https://your-gandr-host.example/downloads/vscode/manifest.json
sha256sum gandr-gsx.vsix
```

The public download is a private, unsigned VSIX rather than a Marketplace or
Open VSX publication. It contains the extension client and grammars, but not
the native compiler or `gsxfmt`; install the Gandr tool bundle or point
`gsx.formatter.path` at a trusted formatter executable.

The [extension guide](../../editors/vscode/README.md) covers installation and
formatter settings. Reload the VS Code window after changing server configuration. In a trusted
workspace it looks for `scripts/gsxc`, then falls back to installed [`gandr lsp`](#start-the-server).
For an explicit native compiler path:

```json
{
  "gsx.languageServer.path": "/path/to/gandr/bin/gsxc",
  "gsx.languageServer.enable": true
}
```

The client sends versioned GSX document changes. Private SDK15 supports
ordered incremental UTF-16 edits as well as complete replacements. The server reads
unsaved buffers instead of overwriting files; an edited imported component also
rechecks open consuming roots. Results for an older editor version are ignored.
Closing a document clears its diagnostics and restores disk content for imports.
The **Gandr language server** output channel contains launch/protocol errors.

## A diagnostic and its repair

The first file intentionally names an undeclared component. The second uses a
supported intrinsic button and ordinary signal reads/writes. The documentation
build checks the intended rejection and compiles the correction; the LSP proof
sends these same files as unsaved document text.

<!-- gandr:example {"ref":"ExampleLanguageServerPlayer"} -->

**`Invalid.gsx`**

```gsx
fn App() {
    return <>
        <p>🦢</p>
        <Missing />
    </>;
}
```

**`Correct.gsx`**

```gsx
fn App() {
    signal count = 0;
    return
    <button onClick={() => count++}>{count}</button>
    ;
}
```

**`References.gsx`**

```gsx
import helpers from "./helpers";

fn Card(value: i64) {
    return
    <p>{value}</p>
    ;
}

fn App() {
    let first = helpers::adjust(1);
    let second = helpers::adjust(2);
    return <>
        <Card value={first}></Card>
        <Card value={second} />
    </>;
}
```

**`helpers/helpers.goose`**

```goose
namespace helpers;

fn adjust(value: i64) -> i64 {
    return value + 1;
}

struct Profile { count: i64, label: u8[..16] }

enum Mode { cold, warm }
```

**`Records.gsx`**

```gsx
import helpers from "./helpers";

struct Local { count: i64 }

fn App() {
    // Constructors and typechecked member reads expose field hover and definitions.
    // The outline includes Local and these immutable bindings; adjust has parameter hints.
    let profile: helpers::Profile = helpers::Profile {
        count: helpers::adjust(2,),
        label: "π 🪿"
    };
    let local: Local = Local { count: profile.count };
    return
    <section>
        <p>Count: {profile.count}</p>
        <ProfileLabel profile={profile} mode={helpers::Mode.warm} />
        <p>Local: {local.count}</p>
    </section>
    ;
}

fn ProfileLabel(profile: helpers::Profile, mode: helpers::Mode) {
    // Field completion after profile. uses this declared record prop type.
    return
    <p>Label: {profile.label} ({mode == helpers::Mode.warm ? "warm": "cold"})</p>
    ;
}
```

**`UnknownRecord.gsx`**

```gsx
import helpers from "./helpers";

fn App() {
    let missing = helpers::Missing {
        count: 1,
        label: "π 🪿"
    };
    return <p>{missing.count}</p>;
}
```

**`DuplicateTypes.gsx`**

```gsx
import duplicate from "./duplicate";

fn App() {
    let mode = duplicate::Mode.cold;
    return <p>{mode}</p>;
}
```

**`duplicate/duplicate.goose`**

```goose
namespace duplicate;
enum Mode { cold, warm }
enum Mode { cold, warm }
```

<!-- /gandr:example -->

`References.gsx` contains two `Card` uses and two `helpers::adjust` calls,
with their helper declaration in `helpers/helpers.goose`.
The source compiler can find their references, optionally including the
declaration. This is a source viewer, not a browser-hosted editor; diagnostics
and navigation run through the native language server.

## Current analysis profile

Successfully checked component signals and immutable lets with `i64`, `bool`
or bounded string values support hover and Go to Definition at their declaration
names, bare reads and direct/named-callback assignment targets. Types and lexical
identities come from normal lowering;
same-named bindings in different components stay distinct. Find References
returns same-document scalar reads and direct/named callback writes, including
the declaration only when requested. Results use checked identity, physical
deduplication and the existing 512-location/64KiB response limits. Unresolved
or non-consuming documents get no guessed binding type. Workspace searches,
rename, general expression recovery and navigation for record-valued locals
and resource handles remain pending.

The source VS Code adapter proactively cancels pending semantic requests
before sending a GSX overlay open, change or close, while retaining its
document-version checks. It conservatively cancels across open documents because imported GSX
overlays may affect another query; it does not duplicate the native dependency
analyzer. A later query uses the updated overlay.

The source compiler supports hover and Go to Definition for validated ordinary
Goose helper calls such as `helpers::adjust(value)`. It reuses the imported
function signature and exact declaration range from compilation, including
CRLF and non-BMP UTF-16 positions. This applies to default GSX, standalone
`--async` inputs and shared async-view function inputs. An alias by itself,
an incomplete call or unsupported syntax has no fabricated target. General
Goose symbol indexing and rename remain open. Private SDK15 includes
this compiler metadata and hover/definition support.

Qualified imported record constructors such as `helpers::Profile { ... }`
also provide hover and Go to Definition on the final type-name token. The hover
shows the nominal record and its field types; the definition points to the
actual Goose struct declaration. Local records use their retained GSX
declaration origins. Alias tokens, comments and strings gain no invented target. The authored constructor example
(`examples/tooling/lsp/Records.gsx`) is part of the code-only editor
source group. Field names inside that constructor now provide the same bounded
hover/definition navigation to the declared field in the imported Goose
source. Actual typechecked record member reads also offer hover/definition,
using the compiler-resolved field identity for local and imported nominal records
in default GSX and standalone async analysis. This does not guess types from a
receiver's spelling. Hovering the direct NAME receiver of a resolved record
member read can show its nominal type; that receiver still has no variable
definition target. Untyped/incomplete reads have no fabricated result. Local record and field declaration tokens can also start hover/definition,
using their retained declaration origins. General field indexing, rename,
workspace indexing and unsaved Goose overlays remain outside this slice.

Find References on a checked record member's field token now returns reads of
that same nominal field in the current document, with the optional declaration.
It does not include constructor keys, draft writes or other documents. It uses
resolved field identities, so unrelated records with a field named `label` are
not combined.

An unknown imported record is reported at its authored type name with M004 and
the defining module context; the editor does not fabricate a hover or definition
for it. See the paired unknown-record diagnostic example (`examples/tooling/lsp/UnknownRecord.gsx`)
and repaired constructor in `Records.gsx`.

Duplicate imported enum or record declarations produce the compiler-owned M012
diagnostic with an offline repair guide. Keep one definition for each qualified
type and rename or remove the duplicate; changing only an import alias does not
create a second nominal type. `DuplicateTypes.gsx` and
`duplicate/duplicate.goose` in the language-server source group provide the
source-backed example. This guide covers declarations, not function overloads
or a general workspace index.

Imported record field and empty-record errors also have offline M009/M010
repair guides. The [rejected and corrected source examples](/learn/examples/imported-record-diagnostics)
show the bounded field contract and retain the actual imported helper location.
These are diagnostic examples, not a browser-hosted editor.

The source compiler now also supports **Find References** for component
declarations, opening tags, paired closing tag-names and imported helper call
members, plus the current-document checked scalar references described above. A query on a closing tag-name resolves to the same component set as a
query on its opening tag. Results cover the currently analyzed source/import
closure, use exact UTF-16 locations, and can include the declaration. Parsed
uses are deduplicated by physical location.
The query returns a request error if its complete result exceeds512 locations
or64 KiB; it never presents a truncated list as complete. Self-closing tags,
fragments, intrinsic void elements, ordinary Goose bodies and unrelated
workspace consumers add no closing-tag locations. Default GSX, standalone
async and shared async-view function inputs are covered. This increment is
source-qualified; private SDK15 predates it. Goose symbol indexing and rename
remain outside this bounded references slice.

Imported member completion suggests functions after `helpers::ad` and record
constructors after `helpers::Pro`; `helpers::` lists matching declared members.
Record entries include their nominal field types and use the editor's Struct
item kind. The plain-name edit replaces the full current member token, including
its suffix after the cursor. Default GSX supports an unfinished body; async
function inputs require valid profile analysis. Async-view component tags keep
their existing incomplete-buffer completion. Suggestions use already-loaded
ordinary Goose packages; comments, quoted/plain markup text and unknown aliases
do not invent candidates. Shared/component queries exclude server-only record
aliases. Unsaved `.goose` helper overlays remain unsupported.

The server uses the same GSX parser, import resolver and lowerer as compilation.
By default it checks a synchronous zero-prop entry named `Page`, `App` or an
explicit root. Async applications supply their normal compiler profile inputs
as described below.
A component requiring props is parsed alone and semantically checked through an
open consuming root. Diagnostic positions use LSP UTF-16 coordinates, including
characters outside the basic multilingual plane. A compiler error without a
trustworthy position is anchored at the document start; an imported error names
its originating file rather than claiming that its position belongs to the root.

### Async profile inputs

An async-view editor session containing async functions needs the same function
and support inputs as its normal compilation. Configure one profile for the
editor window:

```json
{
  "gsx.languageServer.arguments": [
    "--async-view",
    "--functions", "${workspaceFolder}/Functions.gsx",
    "--support", "${workspaceFolder}/capabilities.goose"
  ]
}
```

Reload the editor window after changing these arguments. The thin extension
passes known profile flags as literal process arguments; the native compiler
validates their combinations. This setting does not select different profiles
per document in the same window.

For a command-line editor, the installed launcher accepts the same inputs:

```sh
gandr lsp --async-view --functions Functions.gsx --support capabilities.goose
```

The private job-free conditional owner instead uses `gandr lsp --async-view`
without `--functions`; add `--support EFFECTS.goose` for effect helpers.
It shares the compiler's scalar/Show/feature validation, including rejection of
unsupported field types. Completion projection retains its existing bounded
recovery behavior; it does not make unsupported source compile successfully.

Standalone `--async` and `--actions` with their server-function inputs are also
supported. Open GSX function and server inputs use unsaved overlays, so a changed
signature can diagnose a consuming component before saving. Goose support
modules remain disk-backed inputs. Parsing and semantic checks produce editor
diagnostics without generating an application or executing its code. A missing
or invalid support input reports an analysis error; it is not silently ignored.

The first Linux native profile supports 16 open documents, 256 KiB of UTF-8 per
document and 1 MiB protocol messages. Each check uses an isolated analysis worker
with a three-second limit. A failed check does not terminate the language server.
Editor checks do not run `build.goose`, fetch dependencies, emit model files or
invoke a C/Wasm build. Normal compile commands retain their existing diagnostics.

This profile advertises full-document synchronization, diagnostics, bounded
component/intrinsic-tag completion, compiler-typed component props and
callbacks, exact component hover, exact component definition locations, a
component outline, document formatting and conservative closing-tag edits.
Completion is triggered by `<`, `/` and space inside an opening tag. It filters
by the typed prefix, omits attributes already supplied and limits events to
applicable tags. Component props and callback signatures come from the normal
compiler, including unsaved imported components. To recover an unfinished local
body, completion analyzes preserved declarations with placeholder bodies;
incomplete signatures do not produce guessed types. This recovery is specific
to completion and does not change ordinary compilation or diagnostics.

The compiler supplies `textDocument/onTypeFormatting` edits after `>` for
unmatched ordinary tags and fragments (`</>`). Void or self-closing elements
and already-following closing tags receive no duplicate. VSIX 0.0.10 enables
on-type formatting for GSX; disable `editor.formatOnType` for GSX to opt out.
Unsupported or ambiguous contexts return no result. These expanded completion
features require the current compiler and extension; SDK 0.1.0-beta.1 predates
them.
Incremental edits are supported, while workspace-wide references, rename, semantic tokens and general parser/type-error recovery remain pending. The bounded references slice covers analyzed-source component opening/paired-closing tags and imported helper calls; it does not infer capabilities from an arbitrary workspace. The documented async profile flags supply build context. Ordinary Goose files use
upstream [goose lsp](https://github.com/aardappel/goose/blob/master/docs/command_line.md#10-the-language-server).

## Document outline

Clients can request `textDocument/documentSymbol` to list component functions,
authored record types/fields and component signal/let declarations in the open document.
Supported async-input documents also list their own declared functions, helpers
and parameter names under their containing function. VS Code uses this standard capability for its Outline view.
The compiler returns function, struct and field symbols with exact UTF-16 identifier locations,
including after non-BMP text. Unsaved edits update the list. Imported component
declarations stay in their own file instead of appearing as local definitions.

The current response is a flat symbol list from successful compiler analysis;
field entries name their containing record; signal/let entries name their
component. Immutable lets are constants, while signals are variable symbols.
It does not include all ordinary Goose declarations, and it is not workspace-symbol search. Failed
analysis and closed documents return an empty list. The extension needs no
second symbol parser or additional user-installed runtime.

## Document formatting

LSP clients can request `textDocument/formatting` for an open GSX document. The
compiler passes the unsaved text to the SDK's native `gsxfmt` peer, the same
Goose-written formatter used by the [format command](compiler.md#formatting-and-documentation).
It returns a whole-document edit with a UTF-16 range, or no edit when the text
already has the requested layout. The request never overwrites the source file.

Standard LSP options `tabSize` (1–8) and `insertSpaces` select indentation. The
optional `printWidth` setting accepts 40–240 columns and defaults to 80. Like
the CLI formatter, this is structural formatting rather than semantic checking:
an unknown component can still be formatted. Unsafe or failed formatting returns
no edit and a server log message; diagnostics remain a separate request path.

The formatter runs in a private worker under the existing three-second limit.
Keep `gsxfmt` beside `gsxc` when relocating the native SDK. No shell, generated
application build or separately installed Node/Python runtime is involved.
VS Code retains its single existing CLI-backed formatting provider; other LSP
clients can use this standard endpoint.

## Completion replacement ranges

The compiler supplies an explicit replacement range for partial tag and
attribute names, including an existing suffix after the cursor. Ranges use
UTF-16 coordinates from the original unsaved buffer. The private VSIX 0.0.12
passes those ranges to VS Code; cancelled or stale results still yield no edit.
Cancellation discards stale results in the client, stops a matching active
native analysis or formatting worker, and skips matching queued requests before
they start. Other requests retain their order. IDs keep their integer/string
identity; an unknown cancellation does not affect a later request. Older SDKs
only discard the result or reach the worker deadline.

Local record constructors also offer declared field names while editing a
component body. For example, after declaring `struct Local { label:string }`,
completion inside `Local { la` offers `label`. It filters supplied fields and
replaces the full token using UTF-16 ranges. This uses the same safe component
projection as existing constructor completion; it is not general completion
for arbitrary variable field reads or incomplete async bodies.

A direct record-typed component prop also offers its declared fields: after
`fn Label(profile: helpers::Profile)`, completing `profile.la` can offer `label`.
The compiler uses that component's header and nominal record metadata, with
the same field details and UTF-16 edits. This bounded recovery requires a closed
body and declines callback-arrow scopes, chained receivers and inferred locals.
The source example `examples/tooling/lsp/Records.gsx` includes this form.

Imported enum type names also complete after the module qualifier:
`helpers::Mo` offers `Mode` with the standard Enum kind. The edit replaces the
whole current type token, including a suffix after the cursor, using UTF-16
positions. Only validated, visible, non-empty imported enums are offered.

Known qualified imported enums also offer member completions: after a validated
`helpers` import, a prefix such as `helpers::Mode.co` can offer `cold`. Candidate
variants retain nominal module identity and source edit ranges; unknown aliases
and private server modules are excluded. General enum value inference stays outside this bounded completion slice;
exact local enum type names are supported as described below.

## Imported helper parameter hints

`textDocument/signatureHelp` returns the declared argument and result types of
known imported Goose helper calls in successfully parsed source. The active
parameter follows the cursor; commas inside a nested call or record initializer
do not advance the outer parameter. Labels show available type metadata, without
inventing parameter names. Unknown or private helpers return no signature.
Incomplete-call recovery and general variable type inference remain pending.

Declared local async enums also offer variant completion through their exact
type name, alongside the imported-enum completion path. Full-token UTF-16 edits
replace an existing suffix; unknown names do not produce guessed variants.

Authored local record constructors and their initializer keys now support hover
and definition too. Definitions use the retained declaration file, including
GSX imports, and fields map by name even when initializers are reordered. These
queries do not infer the types of arbitrary `value.member` expressions.

The source VS Code adapter maps these compiler-owned hints and enum variants to
standard VS Code objects and retains outline symbol kinds/container names. It
registers `(` and `,` for parameter hints, plus `.` and `:` for qualified value
completion. The native-backed adapter test passes; existing installed VSIX/SDK
artifacts are unchanged until a packaging checkpoint.

In successfully parsed async function inputs, hovering a known declared
function-call name shows its parameter/result signature, including [`async fn`](async.md)
where applicable. Definition jumps to its authored name. This path does not
apply to a GSX component-local callback or infer arbitrary local variable types.

Explicit nominal record annotations on component [`signal`](signal.md) and `let` bindings
also support hover and definition. The selectable span is the final type name,
including when the qualified annotation contains whitespace/line comments. The module
alias and primitive type names do not produce a record-navigation result.


Async let/var record annotations also retain their exact final type token for
hover and definition, without changing statement/binding diagnostic spans.
The focused profile conversation checks a local record plus primitive and
variable negatives; arbitrary variable/member inference stays out of scope.

Parameter hints additionally recognize complete same-file declared async/sync
function calls in supported function inputs. These labels include actual
parameter names and types from the function table. The existing argument scanner
and UTF-16 label ranges are shared with imported helper hints. A component-local
callback, a declaration name or a cursor outside arguments does not enter this
path. Incomplete-call recovery remains pending.


Record parameter and return annotations in supported async function inputs also
support type hover/definition. Their final type token is retained during parsing;
module aliases and primitive names do not become record results. Local, parameter
and result annotations share the same record-origin lookup.

Find References additionally supports same-file declared async/sync functions,
from a declaration name or a call. It honors `includeDeclaration`, uses original
UTF-16 ranges and the existing deduplication/512-reference/64KiB bounds.
Parameter tokens do not become references, and queries do not cross files to
expose private functions from another input.
This is current-file navigation, not workspace indexing or rename.


Standalone inline async enums now retain their declaration/member origins,
so the existing enum hover, definition and reference queries work for `Mode.cold`
as well as supported qualified imports. Positions use the actual parsed buffer,
including Unicode trivia. Ordinals and runtime enum behavior are unchanged.


With server-profile analysis, unqualified enum navigation is limited to enums
originating in shared input; server-only enums remain private to their source.
Qualified imported enum rules are unchanged. Put an enum in shared functions
when browser/shared code needs to name its members.


Inline enum declaration tokens also support type hover and member references.
Bare variables with matching enum names stay outside type navigation. Document
outlines include same-file inline enums and members, using standard Enum and
EnumMember kinds and member containers. Imported enum declarations stay in
their own file. The source VS Code adapter preserves these kinds; packaging
remains a separate checkpoint. Existing typed-local and inline-enum examples
use this same compiler metadata.


Function outlines additionally include parsed `let` constants and `var`
variables in supported async/synchronous function bodies, with the containing
function named on each item. Nested branches and loops reuse their parsed body
lists and the existing depth bound. Function parameters now retain parser name
positions and appear as Variable items under the function. Counted/ranged
`for` bindings likewise use their actual token positions, including after
comments; [`while`](async.md#while-loops-and-later-turns) does not invent a binding. These are declaration items,
not a new variable-type inference engine.


In supported async function inputs, parameter declaration names and explicitly
annotated let/var declaration names now show their declared types on hover.
The result uses retained name tokens and already-checked signature/annotation
types, including nominal records. Ordinary variable reads, inferred local
names and primitive type-keyword tokens keep their existing unsupported hover
behavior. This adds no variable type inference, definition/reference engine or
runtime value inspection.

Ordinary component prop declarations also retain their exact name tokens.
They appear as Variable outline items under their component, and hovering a
declaration name shows its qualified parameter name and declared type. For
example, `Panel.value` can show `i64`. This does not add hover or definition
for arbitrary variable uses. Duplicate header props identify the repeated name.
The final record type-name token in a component prop annotation also supports
hover and Go to Definition, for local and qualified imported records. Alias
tokens and primitive type keywords do not acquire record navigation targets.

Nominal enum annotations also support hover and Go to Definition on their final
type-name token in component props and supported function signatures/local
annotations. The compiler reuses declared enum identities and visibility rules;
a same-spelled ordinary variable does not become an enum type query.
