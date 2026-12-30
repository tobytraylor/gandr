# Examples outside the website — discussion inventory, December27

> Approved and implemented December27. The inventory counts and proposal below describe the pre-cleanup tree; see the implementation result at the end. No historical results or global port reservations were removed.

Requested alongside B045 Learning consolidation. **Nothing in this inventory
has been deleted or moved.** Lack of a catalog entry does not mean a file is
unused, nor does it mean the website does not execute it.

The literal-reference inventory is
`build/example-content-review/outside-website.json`. It compares declared
catalog/project/documentation sources with authoring files under `examples/`
and looks for explicit consumers in website, scripts, tests, packages and
extensions. It is not a complete import graph and cannot prove dead code.
Hidden configuration files and generated/cache trees are outside these counts.

## What is actually outside the source catalog

There are 591 non-numbered visible authoring files. Of these, 447 are explicitly
listed in catalog/project/documentation inputs. The other 144 comprise:

- 50 files in the five families below, none explicitly listed as catalog source;
- 92 additional helpers, harnesses, controls and supporting files within
  otherwise published families;
- the two root-level browsing/activation files, `README.md` and `env.sh`.

Another 456 visible files are in the numbered editable Learn workcopies.
These are the existing installed projects, not 456 additional tutorials. Some
workcopies correspond to now-consolidated variants. The updated association map
selects the owner for future preparation; existing folders remain pending the
requested discussion, rather than silently removing someone’s project.

## Candidate decisions, in order

| Family | Visible files | Actual consumers | Recommendation to discuss |
| --- | --- | --- | --- |
| `examples/database_mutations` | 4 | `extensions/db/check_mutations.py` uses the valid/invalid Goose and native SQLite adapter fixtures | Move to a clearly named DB test-fixture directory. Their location under examples implies a public teaching project, but removing them outright would remove mutation validation. |
| `examples/development-modules` | 2 | `tests/native_route_modules.py` and `scripts/profiling/native_modules.py` | Move to `tests/fixtures` and update the two consumers. These are minimal rebuild/profiling inputs rather than a lesson. |
| `examples/legacy/reactive` | 8 | `website/build.py`, `website/host/reactor.goose`, reactive/graph checks | Best candidate for retiring an old prototype as a whole, if its `/customers` and `/graph-customers` demos and associated build/test paths are no longer wanted. It currently executes in the website; deleting only the directory breaks preparation/hosting. Decide whether any distinct regression should move before retiring it. |
| `examples/interop` | 16 | Runtime task/stream/output servers read its public HTML; original standalone interop/resumption builders and checks also consume it | Split reusable, actively served host assets from the original prototype programs. Move the active assets alongside their owning host/runtime, then discuss retiring the old standalone demo. This is partly implementation support, not an unused example set. |
| `examples/release` | 20 | `scripts/package-tool-dist.py` ships these references; `tests/release_examples.py` executes the shipped runner | Keep delivery validation until a replacement is selected. Reduce parallel teaching by sourcing SDK references from the canonical Learning cases where profiles match; retain a small delivery-only harness. Removing the folder now would break the SDK package recipe and remove its consumer smoke workflow. |

The 92 other unlisted files also need dependency-aware classification. Examples
include `examples/async/conformance.goose`, extra branch/loop rejection controls,
server adapter modules, and Todo's loader/server/test files. Some run or host the
website despite not being shown in Code views. Do not apply a blanket “not in
the catalog” deletion rule to them.

## Recommended agreement before removal

First relocate the six clearly test-only DB/module files. Then decide whether
the two old reactive prototype routes still have a purpose in the public site.
Handle interop by separating active support from its historical prototype, and
handle SDK references as a delivery-source consolidation rather than simply
removing their checks.

After those choices, the intended directory rule can be: `examples/` contains
what a learner browses or installs; compiler fixtures live under tests, reusable
host support under packages, and historical standalone experiments outside the
production source tree. This document proposes that cleanup; it does not carry
it out or authorize losing existing qualification coverage.

## Caller review and concrete recommendation — December27

The follow-up traced the build recipes, runtime imports, asset routes, SDK
runner and corresponding test entrypoints. This remains a read-only source
review: no example, test or active server was removed and no build was run.

### 1. Move the six clearly test-only files

- `database_mutations/{Mutations.goose,Mutations.build,InvalidMutation.goose,sqlite_adapter.c}`
  belongs under `tests/fixtures/database-mutations`. Its one test driver is
  `extensions/db/check_mutations.py`. Keep the SQLite adapter and the negative
  mutation case; update the source imports' relative generated-package paths
  along with the driver. It is validation, not a user application.
- `development-modules/{a.gsx,b.gsx}` belongs under
  `tests/fixtures/development-modules`. Update `tests/native_route_modules.py`
  and `scripts/profiling/native_modules.py`. Both files are tiny route-build
  inputs and have no independent tutorial purpose.

No extra teaching replacement is needed for these moves.

### 2. Remove the original interop application from normal build prerequisites

`Makefile` currently runs `scripts/build-interop.py` before the modern website
builder. That script invokes two O2 Wasm builds (`app`, `resume`) and three O2
native builds (`server`, `native-join`, `resume-fixture`). These are five
prototype build commands on the ordinary `make build` path; the current website
preparation does not use their resulting standalone executables.

The old server runs the separate `/resume`, `/api/a` and `/api/b` prototype. Its
Goose programs and bridge implement their own hand-wired joins and snapshot
format. Current generated examples already teach async dependencies, retained
publication and native-image activation. Keep any still-useful low-level
64-bit image/bounds check as a small test fixture rather than maintaining this
as another application. Obsolete prototype-protocol tests can retire with the
implementation; there is no need to port every one of them.

Recommended end state: no interop build in `make build`; retain an explicit
fixture/backend check only for the checks we choose to keep. Retiring the
standalone server/native client also removes the only executable imports of
`.tools/research/goose-net`, so its mandatory clone/pin check can leave normal
`scripts/install-toolchain.sh` once those consumers are retired. Historical
research documentation and immutable `results/` remain historical evidence.

### 3. Extract active assets before retiring interop/legacy handlers

Five files in `interop/public` are current website support:

- `compiled-async.html`: read by `examples/async/server.goose`;
- `regions.html`: read by `packages/runtime/output/region_server.goose`;
- `streams.html`: read by `packages/runtime/streams/stream_server.goose`;
- `tasks.html`: read by `packages/runtime/tasks/task_server.goose`;
- `customer.css`: referenced by those demos and several current GSX/async/server
  pages, not just the legacy customer application.

Move these to the website's authored demo/asset area and update the small host
read paths. `index.html` and `style.css` are the original standalone interop UI
and can retire with that application.

There is also an important hidden coupling: the legacy `customer_server.goose`
handles `/customer.css` and `/vendor/{runtime,memory,float,math}.js`. Move those
shared responses into the current host's common asset path before deleting the
legacy handler. Keeping these runtime assets does not require keeping the
customer application's state machines or its backend endpoints.

### 4. Retire the two handwritten reactive customer applications

The eight Goose files in `legacy/reactive` form two self-contained prototype
models/hosts/clients, with dedicated `packages/browser/customer-bridge.js` and
`graph-bridge.js`. The modern compiler does not import these models; it uses
the canonical typed tasks, frames, generated owners and browser bridge.

Their main teaching behavior overlaps the current async/dependency/boundary
examples and dashboard: coherent refresh, dependency ordering, supersession,
cancellation, error retention and completed-state activation. This is a reason
to retire the old applications, not a claim that every outstanding graph or
ownership feature is now complete.

After extracting shared assets, retire together:

- `/customers`, its numbered selections and `/customer-api/*`;
- `/graph-customers` and `/graph-api/*`;
- the two client Wasm build calls in `website/build.py`;
- reactor imports and handle/complete/closed/load hooks;
- the two old models/bridges and their prototype-specific browser suites and
  selectors. Preserve any independently useful check through an existing
  current-model test rather than keeping a second implementation for its tests.

That removes two more prototype build commands from the normal website path.
Keep the historical source in Git history and the prior results unchanged;
there is no need to create another source snapshot folder.

### 5. Keep SDK delivery checks, remove its separate teaching-source fork

The four `release` references are not unused: the package recipe copies them
into the SDK, and `tests/release_examples.py` verifies their shipped hashes,
executes the shell runner without Python/Node on the consumer PATH, and checks
native/O2 agreement. That delivery check is worth keeping. Its independent
`App.gsx` set is unnecessary as an authoring authority.

Use canonical sources instead:

| Current reference | Existing source to use | Harness adjustment |
| --- | --- | --- |
| `sync-signals` | `website/snippets/Counter.gsx`, the actual landing/intro source | Select root `Counter`; check its actual count/doubled fields instead of retaining a separate `positive` field just for the test. |
| `async-loading` | `examples/async/LoadingErrored.gsx` and its published function/capability inputs | Exercise its real boundaries/owner metadata; keep the same first-readiness, failure/recovery and stale-result purpose. |
| `server-call` | `examples/server_functions/RecordParameters{Component,Server}.gsx`, `RecordParameters.gsx` and support | The existing declarations already use the same Profile shape and return its id; the release fork mostly changes a label and UI button. Adapt the probe to that source. |
| `action` | `examples/actions/Optimistic.gsx` plus its shared/server/backend files | Same draft/proposal/confirmed flow and `saveCount` operation. Accept the canonical `attempted` field instead of maintaining a near-copy to preserve old field indices. |

Move the delivery-only runner/probes under tests. SDK samples, if bundled,
should come from these same canonical sources or the existing runnable Learn
projects; scaffold templates remain available independently. There should be
one learner-facing source set, with a delivery harness around it, rather than
a second curriculum under `examples/release`.

This needs a small packager/test change, not a new package system, language
feature, broad requalification campaign or another set of example apps.

### Other unlisted files and existing workcopies

For the other 92 files inside published families:

- Keep actual app support with its app: configuration, native host adapter,
  loader, stylesheet and documented run files. For example, Todo's loader and
  native server are implementation, even though the Code picker does not list
  every file.
- Move pure `conformance`, rejection and backend-control fixtures under tests
  when their callers are adjusted. These should not become new public examples
  just to justify their directory.
- Keep an advanced source case if it is now part of a consolidated walkthrough.
  A case being a supporting section is not grounds to delete its source.
- Prune numbered workcopies that no longer belong to the curated association
  map only after the user agrees to retiring those local copies. They are
  install outputs, not additional canonical sources.

Recommended implementation order: move the six fixtures; detach standalone
interop from the normal build; transfer shared assets; retire the two legacy
apps; consolidate SDK reference inputs. This would eliminate seven prototype
build commands from the `make build` chain without discarding the current
runtime assets or SDK delivery validation. These are source-traced command
counts, not measured build-time savings. Approval to make those removals is
still pending this discussion.


## Implementation result — December27

The six DB/module fixtures are now under `tests/fixtures`, with their drivers
and relative C/Goose includes updated. The standalone interop and legacy
customer/graph applications, dedicated bridges, obsolete measurement scripts
and prototype suites are removed. `make build` no longer invokes their seven
build commands, and setup no longer requires a goose-net checkout. The existing
5576 reservation is retained as historical; no running listener was signaled.

Five active HTML/CSS assets moved to `website/host/demo-assets`; the new
`website/host/demo_assets.goose` owns the shared CSS/vendor responses. Current
runtime hosts and packaging use those paths. Known generated prototype assets
were removed from `build/public`; historical results are untouched and no replacement source snapshot folder was created.
A compact fixed-layout native/Wasm/64-bit round-trip fixture remains under tests.

The SDK no longer ships its separate reference-source curriculum. Its delivery
runner/probes are tests; they compile exact canonical Learning inputs selected
by `tests/sdk_reference_cases.py`. The opt-in clean-container recipe prepares
that same payload separately from the installed SDK. The current private SDK
candidate has 344 manifest files and passes four native/executed-O2 cases with
no Python/Node on the consumer build PATH. No installed SDK or website release
was changed.

Focused validation passes: moved DB mutation/rejection, both moved native/Wasm
route modules without a listener, exact shared asset responses, fixed-layout
round trip, and all four canonical SDK delivery cases. A raw check of the old
flat `website/host/reactor.goose` entry is blocked by a generated-route `messages`
package identity conflict between cached i18n routes and server-enum support.
That failed attempt is preserved; no full site regeneration/build, Docker clean
installation, browser sweep or deployment is claimed. Evidence is recorded in
`build/example-retirement/qualification.json`.

App-specific support stays with its app. Further relocation of narrow
conformance controls within otherwise published families and pruning existing
numbered workcopies remain separate organization work; no such source or
editable project was deleted by inference from this inventory.

## Further retirement candidates — December27

This follow-up is a recommendation, not an executed deletion. The current
lesson association map no longer selects these ten installed workcopies:

- `examples/02-concepts/01-reactive-state/08-textarea`
- `examples/02-concepts/01-reactive-state/01-effect-text-cleanup`
- `examples/02-concepts/02-component-composition/02-bool-callbacks`
- `examples/02-concepts/02-component-composition/06-record-callback`
- `examples/02-concepts/02-component-composition/08-enum-callback`
- `examples/02-concepts/02-component-composition/07-nested-record-callback`
- `examples/02-concepts/02-component-composition/05-zero-argument-callbacks`
- `examples/02-concepts/03-async-execution/28-async-mutable-text`
- `examples/02-concepts/03-async-execution/06-async-mutable-record`
- `examples/02-concepts/03-async-execution/07-async-var-initializer`

Their recorded source hashes match, and none contains extra files. Five have
only the earlier README command updates. Their canonical cases remain in the
consolidated walkthroughs; removing these installed copies would not remove
those teaching cases. Inventory: `build/example-retirement/remaining-candidates.json`.

Two further low-risk candidates are `examples/actions/page.goose`, an unused
placeholder still describing missing owner wiring (the builder reads
`page.goose.in`), and `tests/teaching_sources.py`, an unregistered cosmetic test
that forbids classes/IDs across examples which now intentionally teach them.
Recommend retiring both rather than updating obsolete assertions or stubs.

The handwritten `/solid/examples` menu also repeats a subset of the Learn
catalog and could become a link or alias to `/learn/examples`. Its executing
`/solid` demos and child URLs still serve published previews and must remain.
Other unlisted helpers mostly need classification or relocation, not deletion;
absence from a source picker alone is not evidence that they are unused.

### Follow-up implementation

The ten workcopies above are now removed, along with their parent README links
and `tests/teaching_sources.py`. Before deletion, each workcopy was checked
against its recorded source hashes, extra-file inventory and the current lesson
association map. Canonical source cases remain in the consolidated lessons.

The action host is now ordinary `examples/actions/page.goose`, replacing the
old placeholder with the complete implementation. Its former `.in` input only
substituted three fixed module names; the builder now copies the ordinary
module, and the verification plan tracks that source. The resulting adapter
is byte-for-byte identical to the previously expanded template. Other `.in`
files remain where generation needs variable content; this suffix is a build
template convention, not an application-language requirement.

The standalone `/solid/examples` menu is removed. The Solid/JavaScript
comparisons are linked together in Learn's by-example guide, with attribution
and adaptation notes retained beside the real sources. Existing preview
endpoints remain because Learn embeds them; each native preview now links back
to its corresponding Learn walkthrough rather than the removed menu.

Focused validation checks the retired menu and all ten native preview links,
the action adapter with its root package declarations, its verification input
plan, syntax/format and whitespace. The standalone action-module check needed
the normal root's OS/task imports; the successful root-wrapper check is kept
beside that earlier attempt. No full website build or deployment was run.
Evidence: `build/example-retirement/followup.json` and the adjacent focused logs.

## Refreshed inventory — December29

The earlier approved retirements above were implemented. A fresh read-only
inventory finds 551 non-numbered authoring files, 457 explicitly registered in
catalog/project/doctest inputs, and 431 numbered Learn workcopy files. Every
remaining non-numbered family has a published association: there is no wholly
unpublished family to delete as a unit. The 94 unlisted files include root
browsing files, native hosts, adapters and conformance controls. Literal
registration is an undercount: `Minimal.gsx`, for example, is directly linked by
Learn and used by the starter even though it is not a separate catalog entry.

The remaining 25 unlisted GSX files need file-level decisions. Native/async
conformance cases and zero-callback controls are relocation candidates when they
teach nothing beyond the canonical walkthrough. Async record arguments and
record-owned nested lists are candidates for source-backed sections in existing
reference/walkthrough material, rather than new small navigation entries. Trace
actual callers before moving or removing them; no further deletion accompanies
this inventory. Evidence: `build/example-cleanup-dec29/outside-website.json`.

### December 29 — selective interactive previews

Toby chose roughly half of the small demo previews: keep interaction where it
clarifies timing, focus, keyed state, collection edits, lifecycle behavior or
locale changes; show the other examples as canonical source only. The selection
is documented in `website/examples/README.md` and expressed by the catalog's
preview URLs. Twenty-two of the original 44 preview URLs remain (21 filesystem
pages and one checked i18n package preview). The async teaching animation is
embedded directly in Learn; layout sources remain their actual website route
files. The two unselected isolated package previews are no longer built. The
landing counter, complete samples, Markdown-owned previews and separately
prepared application/HTTP demos remain. Future examples need a deliberate
preview decision rather than another automatically compiled route.
