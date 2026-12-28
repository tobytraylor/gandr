# Executable documentation — first slice

`tools/doctest.goose`, launched by `scripts/gsdoc`, owns extraction, metadata
validation, source generation, process plans and pass/fail decisions. Python
supplies process execution with deadlines, bounded captured output and artifact
publication. There is no second parser or expected-output checker in Python.

The current inventory is [docs/examples.json](../examples.json): twenty-one cases,
nineteen checked and two explicitly skipped design sketches. Coverage is selected,
not repository-wide. Historical design documents and arbitrary inline code are
not silently declared tested.

## One authored source

Website snippets live in `website/snippets/`. The registry refers to their paths;
it does not repeat their code. The Goose tool emits code-view components from
the exact bytes it compiles. The Counter has `include: true`, so that same source
also supplies the executable component inside the landing page. The docs page
uses the same generated code view. Generated representations may repeat bytes;
authors maintain one source file.

`scripts/build-site.py` runs verification before publishing generated snippet
components in `build/doc-examples/snippets.gsx`. A failed check stops
the build and does not replace the last verified display file. That file is an
explicit compiler include and cache input. Each publication records the source
hashes, display hash and exact verification plan/report. Existing explorer demos
continue to read actual source files and have their own native/Wasm/UI tests.
Selected callback and external-starter receipts now share a validator with the
explorer publisher. Broader historical UI associations remain unlinked. The
explorer publishes an explicit verification profile for every entry:
`native-output` is used only for entries backed by a passed documentation run
receipt; `browser-preview` is currently marked `not-recorded` until a post-build
browser receipt is associated; and entries without a runnable
preview are `source-only`. A profile is metadata about evidence, not a claim
that an unassociated test passed.

For the bounded native-output slice, `tools/examples.goose` requires all of the
following before publishing an Output block: the documentation publication
receipt must match the current registry and generated display hashes; the run
report must have the same plan hash; a unique case must be present with
`status: passed`, the exact catalog source path and current source hash; and a
nonempty native artifact hash must be recorded. Missing, failed, stale or
ambiguous receipts stop generation. This keeps source publication independent
of the later browser receipt while ensuring that terminal output is never a
handwritten label.

The reusable receipt validator is `src/lib/example_evidence.goose`, used by both
the publisher and `tools/example_verify.goose` / `scripts/gexample-verify`.
Its version-1 input is deliberately small:

```json
{
  "version": 1,
  "examples": [{
    "id": "stable-example-id",
    "profile": "native|wasm-browser|...",
    "source": {"path": "...", "sha256": "..."},
    "artifacts": [{"path": "...", "sha256": "..."}],
    "host": {"path": "...", "sha256": "..."},
    "harness": {"path": "...", "sha256": "..."},
    "requiredTests": [{"id": "suite/case"}],
    "tests": [{"id": "suite/case", "status": "passed",
               "target": "stable-example-id", "profile": "native",
               "sourceSha256": "..."}]
  }]
}
```

`host` and `harness` are required for `wasm-browser`, optional for other profiles;
source,
artifact and an explicit nonempty required-test identity list are required.
Goose re-hashes every
referenced file and rejects duplicates, missing/failed tests, target/profile
mismatches, source drift, artifact drift and incorrect required-test counts.
Selected receipts currently cover `callbacks` as `wasm-host` (native/Wasm
parity with a controlled host) and `starter` as `wasm-browser` (a real external
native host plus Chromium and Firefox). These profiles are deliberately distinct.
The keyed collection example now has a `wasm-browser` receipt covering its
native SSR, Chromium and Firefox interaction checks; the flat-record store
example has a `wasm-host` receipt covering native/Wasm state parity, staged
draft publication and disposal. Their actual tested artifacts are retained in
`build/example-verification/keyed/` and `build/example-verification/store/`.
Publication calls the same complete validator before replacing its display and
manifest; it rejects stale artifacts, failed required tests and wrong target
identities. An absent selected receipt leaves an explicit unlinked status rather
than inventing a pass. Existing malformed/stale receipts fail the build.
Browser observations can be emitted by a test runner without hashing the whole
website publication, avoiding a circular site-build dependency.

## Annotation contract

In selected Markdown, every `goose` or `gsx` fence needs a JSON object after the
language containing a unique `id` and `mode`. IDs use lowercase letters, digits,
hyphens and underscores, at most 80 bytes. Modes are:

- `compile`: build ordinary Goose natively; GSX additionally transpiles and builds
  a native initial renderer and browser Wasm using the default synchronous profile.
- `run`: perform those builds and run the native executable. Optional `stdout`
  compares exact UTF-8 bytes. Alternatively, an immediately following `output`
  fence supplies expected stdout, including its trailing newline.
- `reject`: require an actual positive compiler error exit and the declared
  `diagnostic` substring. Timeouts, crashes and launch failures cannot satisfy it.
- `skip`: require a nonempty `reason`. This explicitly records a design sketch,
  not successful compilation.

`prefix` and `suffix` supply explicit setup/import/entry-point context. There is
no guessing or retrying the snippet under alternate wrappers. `root` selects a
GSX entry component, default `App`. Run-mode GSX stdout is its initial HTML;
dynamic browser behavior needs a separate UI test. Reject-mode GSX tests the
transpiler's rejection, not downstream native/Wasm failure. Current snippet
imports resolve from their generated directory; use explicit context rather
than assuming relative imports resolve beside the document.

The same fences work in contiguous `///` comments and `/** ... */` documentation
comments. One conventional decoration space is removed; source/output spacing
otherwise stays intact. Quoted strings and ordinary comments do not become doc
examples. Backtick and tilde fences with matching delimiters are supported;
longer outer fences protect nested illustrations. This is a bounded fence
extractor, not a complete CommonMark renderer.

Static literal `code` elements with `language-goose`/`language-gsx` in registered
GSX files require an `id` and matching `inline` metadata. The preferred website
workflow is a source-backed generated code-view component. A new unclassified
literal in registered site inputs fails verification. Dynamic code strings,
arbitrary HTML/entity decoding, other GSX profiles and automatic setup inference
are unsupported.

## Running and evidence

Run `python3 scripts/test-doc-examples.py` for the actual inventory or
`npm test -- --docs-only` for the regression/mutation checks.
The normal test workflow includes those checks. Native memory checks use
`python3 scripts/check-doc-sanitizers.py` (ASan/UBSan; LeakSanitizer disabled).

Each attempt gets a fresh directory. Plans, source inputs, process arguments,
stdout/stderr, exit/status observations and generated artifacts are retained
under `build/doc-examples-*`. The Goose verifier checks current source,
registry and compiler-input hashes, required process stages, expected output and
the presence of native/Wasm artifacts. Reports link to those exact attempts.
This is reproducibility evidence for trusted repository documentation, not an
OS sandbox or a signed attestation against maliciously fabricated observations.

Inputs are bounded to 8 MiB per selected source, 512 examples and 64 KiB each for
snippet/context. Processes default to a 30-second deadline and 1 MiB captured
stdout/stderr; the host kills their process group when a limit is observed.
Output files can briefly exceed that limit between polling intervals. UTF-8 is
required. Failure messages identify the original file, block/literal line and
example ID; downstream compiler messages retain generated paths. Exact
token-level source maps remain B084 work.

Remaining B001 work: expand the selected inventory to adopted reference/tutorial
content, extend explorer/UI verification associations beyond selected receipts, and
support additional compiler profiles without duplicating runtime behavior in
the checker. This slice does not complete the full documentation release gate.

Complete Goose snippets registered as whole files now compile their canonical
source path, preserving relative imports. Exact generated snapshots remain
hashed and displayed; wrapped/fenced/context examples continue compiling their
generated input. The plan records compileSource. Selected original/input hashes
are rechecked before publication; this does not infer every transitive import
as a new source-plan profile. Twenty-eight checker/sanitizer cases include a
real relative helper and post-extraction source-edit rejection.

Current documentation reports default to build/, including
build/documentation-examples.json and build/documentation-checks.json. Set
GANDR_DOC_RESULTS_DIR for a separate focused run. Historical results/ is not a
mutable report cache. Legacy defaults hit loose historical report paths during
this increment; the incident and captured current bytes are recorded in
build/failure-review/legacy-report-incident. Immutable batch packets are intact.


## B132 boundary example receipts

The canonical Goose profile planner and v2 evidence validator also cover
boundary-children, loading-errored and reveal-errored. Actual source entries,
functions, support/server templates, compiler/runtime/bridge, native reactor and
transport, builders and test fixtures are hashed before/after each build. The
browser harness executes the native and sanitized probes, compares Wasm output,
checks completed/error resumption, compares served Wasm and exercises both real
browser engines. Only the exact required observation set publishes a receipt.
The explorer validates current inputs/artifacts before showing verified status.
Thirty-three focused negative/positive checks cover the three published receipts,
including failed/missing tests, source/artifact mismatches and altered plans.
See [the contract and focused commands](boundary-composition.md). This remains
selected example coverage; it does not close the full B001 adoption gate.

## Runnable documentation players and copying — B148/B149

Complete catalog examples with meaningful previews can be embedded as
`:::example ExampleNamePlayer`. Goose generates their code from the same actual
file as the explorer, and their GSX/Wasm tabs preserve the loaded iframe when
switching views. The hidden iframe starts with native lazy loading; first Preview switches
it to eager loading, matching the explorer mechanism. Multiple players have independent owners/state. Short fences,
partial app files, design sketches and native-only code/output stay code blocks.
DocCounter uses the exact verified landing Counter and a minimal /demos/counter
shell. Individual documentation app files are not disguised as runnable apps.

Generic site clipboard controls sit outside pre/code nodes, including selected
project source panes. Copy uses textContent, never syntax-highlight markup or
control labels, and gives success/failure feedback. Native Clipboard API is
preferred; the legacy selection-based fallback is only for unavailable APIs.
Browser tests substitute clipboard capabilities so they do not modify the user's
system clipboard. Browser failure and fallback cases are checked explicitly.

## B185 existing teaching example associations

Shipping, derived cart and live props use the existing native model fixtures and
actual served browser modules. Their canonical plans drive source/output paths in
scripts/build-solid.py and capture the unchanged authoring files, compiler/library
roots, browser bridge, native page host, ports and the existing test harness.
Run tests/solid_examples.mjs --publication after building. It compares native/Wasm
initial and updated values, checks completed resumption and served Wasm bytes,
executes both browsers without remounting, and compares each explorer Source view
with the actual input file before publishing separate v2 receipts.

The harness supports GANDR_EXAMPLES_ORIGIN for the running reserved preview;
otherwise it owns the configured examples test port. Touched reports/screenshots
now go into build/solid-examples-review; historical results are not overwritten.
Its older escaping/invalid-image checks remain in the regular regression mode,
rather than extending this focused publication increment into a broad edge pass.
These three associations expand selected B001 coverage; they add no new runtime
feature and do not establish automatic coverage of every documentation fragment.


## Standalone Markdown is the documentation source — B311

The canonical articles live in `docs/learn`, `docs/reference` and
`docs/extensions`. They contain their own headings, prose, real code and output,
and repository-relative links. They can be read on GitHub without the website.
GSX layouts under `website/layouts` add the website shell; generic route mounts
preserve `/docs` and `/extensions` URLs. Generated route/link metadata maps
repository links to site URLs, including named index pages. The compiler accepts
`--content-routes FILE` for this mapping; the website creates that file from
route discovery and explicit example aliases.

The implemented optional HTML-comment annotations are documented with actual
examples in [the reference](../contributing/documentation.md). There are two owners:

- **Markdown-owned complete examples:** `gandr:example` metadata with `id`,
  `mode` and optional `preview:true` before a normal fence. `gsdoc` extracts the
  exact bytes, verifies the normal compile/run/reject/skip contract, and generates
  display components and verified preview artifacts under `build/doc-examples`.
  The first inline browser preview accepts a complete default synchronous GSX
  component without hidden prefix/suffix. Native run examples retain verified
  output. Original Markdown paths/lines remain in the verification report.
- **Source-linked reusable examples:** a paired region with `ref` contains normal
  labeled fences for every registered source file. Goose tooling derives those
  representations from the existing source-display AST. The content compiler
  compares their bytes before using the Markdown fence bodies in the player.
  Edit the real project source, then run `make docs-sync`; an ordinary build uses
  `gsdoc sync ... --check` and rejects stale regions without writing them.
  The existing async and multi-file build profiles remain responsible for their
  execution evidence. Full application samples stay real downloadable projects.

Small explanatory fragments remain ordinary fences. The existing checker can
classify selected fragments using compile/run/reject/skip metadata and explicit
context; this migration does not claim every unannotated fragment is executed.
One visual async illustration has an explicit `kind:"illustration"` annotation
and a readable text diagram fallback. It is not reported as compiled code.

`gsdoc sources` exports registered code/language/file labels from the same AST;
`gsdoc sync` refreshes only source-linked regions and preserves surrounding
prose. Three-or-more backtick/tilde fences allow nested documentation examples.
Inline preview publication checks verified source/artifact hashes and retires
only recognized generated preview sources for removed examples. Failed
verification does not publish replacement display components.

December27 build reuse: the verification fixture also writes the completed HTML
and state image for a requested preview. The existing native preview host serves
those bytes with the same verified client Wasm at `/_docs/previews/ID`; the site
does not mount and compile a second GSX wrapper. Source, HTML, state and Wasm
hashes remain checked. Documentation extraction/verdicts and preview HTML remain
Goose-owned; Python only captures and copies their artifacts. A focused check of
the three actual Markdown previews, native host checks and an executed client
increment pass under `build/website-prerequisite-reuse/`.

Focused proof: `python3 tests/standalone_docs.py` exercises mounted external
content trees, native rendering, relative named-index links, stale-fence failure
and explicit sync, Markdown-owned native/Wasm examples and preview retirement.
The existing 28 documentation checks and ASan/UBSan extractor checks also pass.
Full-site browser publication is verified separately. This is not general MDX,
arbitrary inline async compilation, comprehensive UI test association or SSG.

Reuse review: both Goose directories were consulted for this capability.
Awesome Goose did not expose a Markdown implementation; Goose Index listed
`rekanalar/goose-markdown`, but its actual README/source/license could not be
retrieved for qualification. Reuse Gandr's existing Goose Markdown/AST and
checker machinery for this increment; the B300 post-launch library review stays
open. No broad Markdown dependency migration was performed.
