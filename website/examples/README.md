# Current example publication status

When introducing a concept, start with the smallest complete example that
demonstrates it. Add reactive behavior, edge cases and combinations in later
examples once the basic idea is visible.

The current inventory is generated from the authored catalog into
`build/site-examples/manifest.json`; its counts change as source groups are added.
The current timed release session qualified ten new code-only source groups with
native/Wasm lifecycle checks and exact source-file hashes. The source-view
aggregate was compiled and rendered directly; this is not a full-site preview
sweep. Earlier counts/check descriptions below are historical milestones.

The new route-layout example uses an explicit Goose catalog file list rather
than a new JSON application manifest. It displays actual website route files
through the shared List/Tree file picker directly above the code.

# Website capability examples

Open `/learn/examples` on the local site. The nested sidebar groups focused teaching examples by topic; each public walkthrough has a stable page. Supporting source variants are sections of that walkthrough, with their former URLs retained as compatibility pages. Runnable entries have Code and Preview view buttons. A preview embeds the existing native/Wasm demo and retains its state while switching views. Navigation/reload starts a new page. The Code view and direct demo links work without JavaScript; switching views uses a compiler-generated GSX signal.

Complete applications live separately under `/samples`. The Todo sample is the first application there: its source, configuration, build script, README and stylesheet remain under `examples/apps/todo` and are read directly by the generated source view. The old `/examples/todo` path remains a compatibility alias while links move to `/samples/todo`. A deterministic exact-source archive is linked from the sample page; it requires the Gandr checkout and native Goose toolchain described in its README.

[catalog.goose](catalog.goose) is the authored catalog: group, title, source path, live route if applicable, explanation, limitations and related B-IDs. [tools/examples.goose](../../tools/examples.goose) reads the actual source files and emits highlighted-at-compilation GSX components plus a test manifest in `build/site-examples/`. There is no second handwritten copy of an example's code. [scripts/build-site.py](../../scripts/build-site.py) runs this Goose generator and includes its output for teaching example and complete sample pages. Python orchestrates the build; the application state and catalog generation are Goose/GSX.

The small files in `website/routes/learn/examples/` and `website/routes/samples/` declare `fn Page()` and select their generated component. They are authored routing inputs. Generated components and manifests are build outputs; do not edit them.

## When adding a capability

1. Update the smallest coherent walkthrough that teaches the capability before adding a peer-level example. Add or update its real source and focused capability tests. A runtime-library demo must say that it uses explicit wiring; do not present design sketches as compiler-supported features.
2. Add/update a catalog entry with its group, stable slug/component, source path, explanation, exact limits and related backlog ID. Keep entries in contiguous topic groups. Use an empty preview route for code-only entries and explain why.
3. For a genuinely new teaching topic, add the matching `website/routes/learn/examples/SLUG.gsx` wrapper selecting the named component. Complete applications use `website/routes/samples/SLUG.gsx` and the catalog Samples section. The empty slug is `index.gsx`. Use a working same-origin demo route when an executing web interface exists; the source must correspond to that demo. Supporting libraries and host harnesses are separate from the displayed entry source and must be identified in its explanation where relevant.
4. Build with `python3 scripts/build-reactor.py` and run the capability's focused compiler/native/Wasm/browser and affected-page checks. During the current review workflow, defer the full suite and whole-site sweep until Toby agrees the increment; afterward run `npm test -- --site-only` and the consolidated checks. The explorer tests compare rendered source with the file, validate the tree/current entry, exercise each preview, check retained tab state, keyboard navigation, no-JS source/direct links and mobile layout. Extend the preview exercise when adding a new demo type.
5. Update the backlog/capability documentation with the example URL and evidence. Updating an implementation's example is part of completing that capability.

An earlier catalog milestone had 35 teaching examples and one complete application sample, with 25 live previews across both sections, including
three ordinary Goose foundation programs, three Solid-documentation adaptations,
reactivity/composition/async/server examples and code-only bindings, formatting
and documentation tools. Runtime-library demos still use explicit wiring. This
explorer and the selected documentation checker do not establish complete B001
coverage or B015 Solid conformance.


## What is tested today

The project build compiles the actual GSX demo sources into native models and browser Wasm; the runtime demos compile ordinary Goose using their own adapters. The catalog generator reads those source files to produce the Code views. The site suite compares rendered code text with the current file byte-for-byte as decoded UTF-8, checks links/current selection, and executes all twenty-four embedded previews in Chromium and Firefox. It asserts representative behavior: counter increments, shipping quantity, discount state, live prop totals, retained keyed row state, compiled async results 89/204 and failure/replacement, coherent async signal totals 180/188, generated server-function calls and score updates, task result 42, stream zip values and completed output production. It also checks view retention, source-only/no-JS access and layouts. Capability-specific suites supply deeper checks, including native/Wasm value parity and lifecycle/error cases where implemented. The raw bindings fixture is exercised by `npm run test:bindings`; it is not one of the catalog's live previews. That separate runner must be invoked to establish its current result, rather than inferred from a site-only pass.

## Selected executable documentation under B001

[The documentation checker](../../docs/design/documentation-testing.md) now extracts selected
Markdown/comment fences and verifies the website's shared snippet files. The
website build runs it before generating code views. The landing Counter is one
source in `website/snippets/Counter.gsx`: it is compiled for checks and emitted as
the live component plus its highlighted code view. The docs page reuses that
code view. Metadata in `docs/examples.json` references files and explicit context,
not another handwritten copy of the source.

The `/examples/documentation` entry displays the actual documentation-comment
fixture. It is code-only; use the CLI to see its verified execution. Current
coverage is 22 documentation cases: 20 verified and two reasoned design skips. Historical docs, other compiler profiles and complete explorer/UI result
associations remain B001 follow-ups. The current catalog counts are listed above; capability-specific tests supply
deeper verification independently.

Preview frames currently accept static same-origin root-relative URLs with `lazy` loading; executable/external/dynamic sources are rejected by the compiler. The Code view is initially selected so hidden previews do not start their background I/O. These are trusted project demos, not a sandbox for user-provided code. The view selector uses native buttons with `aria-pressed`, operable with Tab/Enter/Space; it does not claim the arrow-key behavior of an ARIA tree or tablist widget.

The owned async record/string example at `/examples/async-records` compiles the actual `examples/async_records` source and runs `/async-records`. It is covered by the dedicated native/Wasm/HTTP/browser suite plus the explorer loop. See [the contract](../../docs/design/async-values.md) for bounded result types and remaining gaps.


Preview activation uses a GSX `previewStarted` flag to switch the iframe
loading attribute from lazy to eager once. Returning to Code keeps it eager. This explicitly resumes a deferred load
when the hidden panel is shown, retaining the same iframe and URL across Code /
Preview switches. The compiler permits iframe loading literals or a conditional
between lazy/eager literals, with the ordinary boolean condition checks.
Both browsers must preserve the no-preview-navigation-before-click and
state-retention assertions; do not force navigation from the test as a workaround.
[HTML iframe loading steps](https://html.spec.whatwg.org/multipage/iframe-embed-object.html).

Browser checks use the owning preview iframe's contentDocument and execution
context to establish readiness. Firefox's cached Frame URL may remain blank;
the output demo additionally creates a nested document that can share its URL.
Do not select a global Frame by matching URL or replace the iframe URL from a
test. Preserve actual source fidelity, no early preview navigation, and retained
application/file selection when switching views.

Independent async children use the real IndependentChildren.gsx input and
separate native/Wasm lifecycle fixtures. During development run the focused
--independent-children-only command and affected-page checks; defer whole-site
sweeps and the full suite until the current review is agreed.

Conditional children use ConditionalChildren.gsx, /conditional-children and
--conditional-children-only for focused native/Wasm/compiler checks. Browser
mount/removal checks run separately against the reserved-port native preview.

The latest focused publication checks pass for conditional children and the
teaching/Samples changes. The full site sweep remains deferred; the earlier ToDo
embedded Code/Preview retention failure stays parked and is not claimed fixed.
Complete sample downloads use exact authored project files, a deterministic ZIP
and explicit current checkout/toolchain prerequisites.

Loading.gsx, `/loading-boundaries` and `--loading-only` supply the first bounded
Loading review increment. `node tests/loading_browser.mjs` checks exact source,
first fallback/reveal, retained DOM, coherent refresh, failure/retry and remount
in both browsers without running the full site sweep. Native SSR stays completed-only.

Errored.gsx, `/errored-boundaries` and `--errored-only` supply typed fallback and
scoped retry. `node tests/errored_browser.mjs` covers real explorer/source docs,
retained content/state, failed retries, stale reset, sibling progress and
completed-error SSR/resumption. The `/errored-boundaries/error` native variant
initializes the same owner through the example's failing-input event. Catalog
source-only `Example…Source` components embed the canonical file in Markdown.

Reveal.gsx, `/reveal-boundaries` and `--reveal-only` add bounded direct Loading
ordering. `node tests/reveal_browser.mjs` covers the real iframe and controlled
matched native-image/Wasm fixtures for the other static policies, without
presenting those fixtures as additional production server adapters. The normal
native `/reveal-boundaries/open` variant also verifies completed open-group SSR.

OwnedText.gsx and TextInputs.gsx use build-text.py and canonical source plans.
Their two browser receipts cover native/Wasm images and actual controls in both
engines. The dashboard additionally demonstrates owned UTF-8 query arguments,
checked v5 RPC, supersession and a matching standalone native application.
Use npm test -- --text-only for the focused value/argument/compiler checks;
text_browser.mjs and server_boundaries_browser.mjs verify actual publication.

ShippingEstimate.gsx, DerivedCart.gsx and ReactiveProps.gsx have canonical
shipping/cart/props source plans in the normal build-solid.py flow. Run
node tests/solid_examples.mjs --publication for their native/Wasm/Chromium/Firefox
and exact Source receipts (use GANDR_EXAMPLES_ORIGIN=http://127.0.0.1:5575 for the
running preview). Reports and screenshots belong under build/solid-examples-review,
not immutable historical results. The three receipts associate existing behavior
with its actual authoring files; they do not add framework runtime features.

Teaching entries share the Learn sidebar and native outline with the guides. The catalog, source files and Code/Preview players are unchanged in ownership: one canonical source feeds both locations. Old `/examples/*` and Source URLs remain compatible aliases. Multi-file entries use one file picker above the full-width code area, backed by the same Goose signals. The picker, code pane, and any verified terminal output share one card. Files spanning directories open in Tree mode and offer List/Tree controls. Files all sharing one directory show only their list, without either view control or unused tree state. Complete applications remain in Samples.

### Per-page generated includes

The generator also writes `build/site-examples/modules/*.gsx` and a checksum/
symbol index at `build/site-examples/modules.json`. These modules reconstruct
`examples.gsx` exactly. Website-only include planning uses the shared Goose AST
to select the modules a route needs, including references through layouts and
shared components. Markdown annotations select the same generated players; the
standalone article and authored example remain canonical. The aggregate is
retained for documentation synchronization. Parallel page compilation changes
neither source ownership nor Code/Preview behavior; see
[incremental-builds.md](../../docs/design/incremental-builds.md).


## Consolidated walkthroughs

The authored `chapter(owner, title, summary, members)` groups existing sources
under one public walkthrough. Supporting entries keep their primary source,
project files, direct demo and verification identity; they are omitted from the
example navigation and appear as ordered source sections on the owner page.
Only the primary preview is embedded. A direct link can run a supporting
variant without implying that different entrypoints/profiles form one app.

Six walkthroughs now own 25 former peer-level variants: controlled text,
static Loading fallbacks, effect cleanup, component callbacks, helper repairs,
and saved async locals/mutation. The Meet Gandr overview links to the complete
Goose foundation lesson instead of repeating those programs.

Generated source aliases canonicalize old requests in the native host. The 25
supporting cases no longer have separately compiled route wrappers; the static
exporter writes 50 tiny Learn/Source redirect documents instead. New wrappers
are required only for owner/standalone entries, not chapter sections. Source views and compiler
repair sources remain available. Learn associations select the owner project;
existing editable workcopies are not deleted when a source becomes a section.
New feature increments should extend these progressions rather than reproduce
this catalog's former one-page-per-increment pattern.

## Choose previews for clarity — December 29

Keep an interactive preview when seeing the behavior teaches something the code
alone leaves unclear: focus, committed versus queued values, keyed identity,
retained local state, lifecycle ordering, or a visible locale change. Use a
source-only display for straightforward syntax and value passing, or another
variant of an already illustrated behavior. Decide this for each new example;
a new catalog entry does not automatically need a compiled demo route.

The catalog's `preview` field is the single selection authority. An empty URL
produces source-only explorer and documentation players, including single-file
examples. The landing counter remains interactive. The async execution animation
runs directly inside `/learn/concepts/async-dispatch` instead of another route.

This pass retains 22 of the original 44 demo URLs:

| Concept | Retained previews |
| --- | --- |
| Focus and event ordering | `logical-refs`, `ref-focus-reentry`, `ref-focus-writes` |
| Flush and callback timing | `callback-flush`, `callback-argument-snapshots`, `keyed-callback-flush`, `flush-values`, `returning-callbacks` |
| Keyed state and collection changes | `keyed-checkbox`, `indexed-draft`, `collection-insert`, `collection-clear`, `collection-structure`, `keyed-callbacks`, `keyed-context-callbacks`, `nested-collection-draft` |
| Scope and field updates | `ancestor-context`, `record-leaf-updates`, `nested-record-leaf-updates` |
| Locale switching | `i18n` |
| Nested layouts | `route-layouts`, `route-layouts/details` |

There are 21 filesystem preview pages and one checked package preview (`i18n`).
The enum-callback and record-text-arguments isolated previews are no longer built;
their source remains available. Complete samples, verified Markdown-owned
previews, and separately prepared runtime/HTTP applications retain their existing
contracts. Preview content always comes from the actual example source.
