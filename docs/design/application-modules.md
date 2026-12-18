# Application modules (B099)

The first B099 slice makes GSX source dependencies explicit while preserving
Goose's existing module/package model. A GSX file may import another project
local GSX file with one canonical form:

```gsx
import .shared.card;
```

The complete checked source is `examples/modules/app.gsx` with
`examples/modules/shared/card.gsx`; it passes the imported User record to Card.
The verified slice covers default component inputs and explicit GSX includes.
General imports in separate async-function/server inputs or within layout
preparation are not established by this slice and remain B099 integration work.

The dotted relative path is resolved as `shared/card.gsx` relative to the
importing file. Imported declarations are
available to the existing compiler namespace, so this slice does not invent a
second component export syntax. Components and record declarations retain the
existing duplicate-name diagnostics. Imports are compile-time source
dependencies; they do not create browser fetches or runtime module objects.

Resolution walks the transitive graph once, rejects missing files, absolute
paths and cycles, and retains the original source file for diagnostics. Every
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
parameters remain limited to the existing integer/boolean shape; bounded
literal text fields are currently supported only in record results.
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
must match their aliases. The contract is side-effect-free reactive helpers by
convention; no new `pure` keyword is introduced.

Imported records support one to eight fields and retain module-qualified
nominal identity. A generated adapter constructs the foreign argument by value,
calls the helper once and copies any record result into local representation.
Bounded literal `u8[..N]` result fields (N 1..256) retain their UTF-8/size
validation and copy live bytes into existing owned storage. Text-bearing record
parameters, raw fixed arrays, slices/growable fields and nested record fields
remain rejected. The canonical
`examples/modules/record-args` source covers record-to-record/scalar calls,
updates and equal writes; isolated instrumentation checks call counts without
adding side effects to the teaching helper.

Because Goose resolves packages from the root source file, a native application
root must also import each generated package directly. The generated model and
browser source retain their dependency imports, but Goose package imports are
not transitively exposed through a generated root. Gandr's project build derives
these root imports from the manifest; handwritten native roots must include them.

Resolved ordinary dependencies are listed in the manifest with raw-byte hashes.
The generated i18n module is covered by native and Wasm execution checks in the
focused module test. Locale routing, request context and richer i18n behavior
remain separate.

## Imported flat-record results — December16

The ordinary-Goose bridge parses structs with one to eight i64/bool fields and
allows them as helper results. Qualified names preserve nominal identity across
packages. Generated adapters call the foreign helper exactly once, then copy
fields into an independent pointer-free local GSX record; bool fields become
canonical0/1 cells. Neither foreign layout nor a borrowed foreign object is used
as the resumable representation. The existing local record semantics handle
derivations and readonly props after this copy. The subsequent record-argument
slice also accepts these records as helper inputs. Text-bearing record
parameters, raw arrays/slices, nested record fields and general
transitive/native packages remain unsupported in this parameter slice.

Canonical source: `examples/modules/record-result/App.gsx` and its actual
`helpers/metrics.goose`; focused build: `scripts/build-imported-record.py`.
Native and Wasm tests exercise updates, bool normalization, one-call behavior
and exact type separation. Website/consumer roots obtain ordinary imports from
the compiler's `goosePackages` metadata, keeping source hashes and package
identity consistent with other helper imports.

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
