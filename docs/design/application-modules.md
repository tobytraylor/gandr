# Application modules (B099)

The first B099 slice makes GSX source dependencies explicit while preserving
Goose's existing module/package model. A GSX file may import another project
local GSX file with one canonical form:

```gsx
import .shared.card;
```

The complete checked source is `examples/modules/app.gsx` with
`examples/modules/shared/card.gsx`; it passes the imported User record to Card.
Default component inputs and explicit GSX includes are supported. Ordinary
Goose helpers now also work inside standalone async functions and shared
async-view functions; see [async helper imports](async-module-imports.md) for
the checked profiles, ownership and private-server limits. General imports
across server/layout inputs and visibility rules remain B099 integration work.

Private async-view component entries now use the same dotted imports. The
[shared-state project](../../examples/async_app_state/README.md) imports its two
views as separate real files. They share one application signal through readonly
props and typed callback props, while each remounted view gets fresh local state.
`npm test -- --shared-app-state-only` checks native ownership and the actual
SSR-resumed Chromium client. This is conditional view composition within one
module, not URL navigation or grouping separately compiled filesystem routes.
Imported component record declarations still belong in `--functions`. Server-only
resource contracts are rejected before emitting an imported private view; they
cannot bypass the resumable-page boundary through a child file. General
server/action/stream component imports remain outside this increment.

The dotted relative path is resolved as `shared/card.gsx` relative to the
importing file. Imported declarations are
available to the existing compiler namespace, so this slice does not invent a
second component export syntax. Components and record declarations retain the
existing duplicate-name diagnostics. Imports are compile-time source
dependencies; they do not create browser fetches or runtime module objects.

Resolution walks the transitive graph once, rejects missing files, absolute
paths and cycles, and retains the original source file for diagnostics. Missing
dotted GSX targets and cycle-closing imports now report the authored dotted
path position in the importer, in default and private async-view inputs, with
M018/M019 offline repair guidance. Every
imported source is included in the generated source fingerprint and listed in
the manifest's `dependencies` array (each entry has `path` and a SHA-256 of the
exact raw source bytes, before CRLF normalization), so build orchestration can
verify a page before reusing it. Shared dependencies are visited once
even when two modules import them.

This is intentionally a bounded project-local slice. Server-only/browser-only
visibility, explicit exports, package registries, remote version pins and
general Goose-function calls from rendered GSX remain follow-up work. The
current ordinary-Goose bridge is narrower: `import messages from "../messages"`
resolves the package's `messages.goose` and discovers fieldless enums plus
functions with scalar, enum, text or supported record results/parameters. Record
parameters and results support integer/boolean fields and bounded literal text
fields, with owned copies and capacity checks at the adapter boundary.
Calls such as `messages::welcome(messages::Locale.en, "Ada")` are type-checked
and emitted into both native and browser modules. Unsupported struct shapes,
generics, references, mutable globals, extern/native declarations and
compile-time capability builtins (`embed_file`, `embed`, `compile`) are
rejected before code generation. A helper package may now contain a bounded
relative closure: for example `helpers/math.goose` may use
`import detail from "./detail";`, resolved to `helpers/detail/detail.goose`.
Every member is scanned once, must use the matching namespace, and contributes
its raw-byte SHA-256 to the dependency manifest. Missing files, cycles,
matching native `.build` sidecars and non-relative application imports remain
errors anywhere in the closure. Generated GSX imports retain one package-root
import; a handwritten native Goose root still imports each package it calls
directly, as required by Goose's package model. Imported package namespaces
must match their aliases and be declared once per file. The contract is side-effect-free reactive helpers by
convention; no new `pure` keyword is introduced.

Imported records support one to eight fields and retain module-qualified
nominal identity. A generated adapter constructs the foreign argument by value,
calls the helper once and copies any record result into local representation.
Bounded literal `u8[..N]` fields (N 1..256) retain their UTF-8/size
validation. For a record parameter, the generated adapter checks the owned
UTF-8 byte length and copies live bytes into a fresh bounded Goose field before
the helper call; it never truncates or borrows the text. Raw fixed arrays and
slices/growable fields remain rejected by the record bridge. Nested record
results and matching nested record arguments are supported by the default
adapter, subject to the depth guard and 32 expanded-leaf bound. The async
imported-result profile adds the checked depth-two/eight-leaf shape described
below. The canonical
`examples/modules/record-args` source covers record-to-record/scalar calls,
updates and equal writes; isolated instrumentation checks call counts without
adding side effects to the teaching helper.

### Imported enum fields — default synchronous profile

Imported records may also contain a previously declared, fieldless nominal enum
field in the default synchronous profile. The adapter preserves that qualified
enum type directly; it does not coerce the value to an integer. Generated state
validation retains the enum membership check. The separate standalone
`--async` foreign-record adapter maps these nominal members to checked ordinal
cells; see [foreign enum-record adapters](foreign-enum-records.md). Foreign
imported enum-record adapters remain gated in async-view, actions, collections
and public RPC codecs. Authored records have a separate qualified private
async-view enum-cell path; that does not admit foreign enum-record adapters
there. These paths reuse the existing enum metadata and record emitters; see
[the synchronous record proof](record-enum-fields.md) and
[async owned values](async-values.md).

Because Goose resolves packages from the root source file, a native application
root must also import each generated package directly. The generated model and
browser source retain their dependency imports, but Goose package imports are
not transitively exposed through a generated root. Gandr's project build derives
these root imports from the manifest; handwritten native roots must include them.

Resolved ordinary dependencies are listed in the manifest with raw-byte hashes.
The generated i18n module is covered by native and Wasm execution checks in the
focused module test. Locale routing, request context and richer i18n behavior
remain separate.

## Imported flat-record results — December16 (historical slice)

This original increment parsed structs with one to eight i64/bool fields and
allowed them as helper results. Its flat-shape restrictions are superseded by
the bounded nested contract below. Qualified names preserve nominal identity across
packages. Generated adapters call the foreign helper exactly once, then copy
fields into an independent pointer-free local GSX record; bool fields become
canonical0/1 cells. Neither foreign layout nor a borrowed foreign object is used
as the resumable representation. The existing local record semantics handle
derivations and readonly props after this copy. The subsequent record-argument
slice also accepts these records as helper inputs, including bounded text
fields. Text is checked and copied into the imported Goose `u8[..N]` field at
the generated adapter boundary; raw arrays/slices, nested record fields and
general transitive/native packages remain unsupported in this parameter slice.

Canonical source: `examples/modules/record-result/App.gsx` and its actual
`helpers/metrics.goose`; focused build: `scripts/build-imported-record.py`.
Native and Wasm tests exercise updates, bool normalization, one-call behavior
and exact type separation. Website/consumer roots obtain ordinary imports from
the compiler's `goosePackages` metadata, keeping source hashes and package
identity consistent with other helper imports.

## Nested imported results and arguments

The default imported-helper bridge copies nominal nested record results and
matching nested record arguments. Each record level retains the one-to-eight-field
bound; conversion is guarded by the depth and expanded-leaf limits (at most 32
expanded leaves). The async imported-function profile has the checked two-level,
eight-leaf shape in the example. Bounded UTF-8
text and canonical booleans are validated while the result is copied. Async
conversion is transactional: malformed or over-capacity child results fail
without publishing a partial parent or leaking payload accounting. The default
adapter retains its checked assertion failure policy. An async copied result may
survive an await and a later coherent completion; it is not a borrowed object.

The source-backed proof is
[`examples/async_imports/NestedResults.gsx`](../../examples/async_imports/NestedResults.gsx),
[`NestedResultsPage.gsx`](../../examples/async_imports/NestedResultsPage.gsx) and
[`nested_result_helpers.goose`](../../examples/async_imports/nested_result_helpers.goose).
Native and actual Wasm checks cover the owned UTF-8 result, async retention,
default GSX rendering, malformed UTF-8 and capacity rollback. This does not add
raw arrays, slices, native capabilities or nested public RPC codecs; those remain
outside the imported-result contract.

## Imported record text results — December17

`examples/modules/record-text/App.gsx` imports `people::Person`, whose declared
result contains `title: u8[..16]`, `active: bool` and `visits: i64`. The helper
returns the result through ordinary Goose, and generated native/browser
adapters preserve nominal identity while copying live UTF-8 bytes into the
existing bounded owned representation. There is no terminator or padding
convention. The source supports the default `Gandr` result and dynamic `AdaN`
formatting. Native and actual client-Wasm event/flush checks cover matching
committed state bytes, equal updates, disposal, invalid UTF-8 rejection and one
helper invocation per evaluation. The separate conformance Wasm is compiled
only. Chromium and Firefox exercise live updates and the exact source-backed
Learn preview.


### Consumer filesystem check roots — fixed December 17

B313 verification exposed a filesystem-site check failure: GSX lowering accepted
an ordinary Goose helper, but the generated Goose-check root lacked its root
package declaration. The retained original failure is
`build/ssg-lsp/ssg-test-retry.log`.

The check path now writes the compiler manifest's `goosePackages` declarations
before the generated route forwarder. Native and browser code retain the same
resolved package identity and source hashes; module separation is unchanged.
`tests/site_helper_check.py` proves installed scaffold/check/build/export with
the actual text-record helper, emitted page Wasm and exact route/helper source
hashes. Its consumer PATH excludes Python and Node. The focused proof uses the
current installed bundle rather than silently rebuilding it.

## Imported helper body trivia — December22

Quoted capability names, braces and EOF markers retain string-token semantics.
Inside imported function bodies, ordinary and nested Goose block comments are
skipped before capability-name and brace checks. Their raw bytes still belong
to the dependency fingerprint. Real capability identifiers after a comment
remain rejected; an unfinished comment reports M005 at its opening delimiter.
This adapts the existing scanner without a copied comment buffer or a new
parser library. It does not introduce block comments into GSX expressions or
imported signature parsing. Native/Wasm body fixtures and retained-output
checks use the actual source-backed helper-literal group.
