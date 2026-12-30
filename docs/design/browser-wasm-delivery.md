# Browser Wasm delivery across routes

Recorded December17. B029 owns delivery measurements in0.4 Benchmarks and
Optimization; B035 retains separately loaded libraries/islands as a feasibility
review. Current builds emit one client module per interactive route. This is an
initial implementation, not a permanent network-packaging requirement.

Per-route state, validation and incremental outputs can remain separate even if
several routes eventually share a browser download. Repeated runtime/helpers in
different Wasm files may increase the bytes transferred during multi-page use.
Caching each file does not by itself deduplicate common functions across distinct
files. Do not assume one app-wide binary is always smaller for the first visit.

## Compare three packaging shapes

| Shape | Potential benefit | Cost to measure |
| --- | --- | --- |
| One module per route | Fetch only the visited route; small update/invalidation units | Repeated shared code across different visited routes |
| One app-wide or route-group module | Include common support once within a bundle; reuse the same downloaded asset across its routes | Larger first load; a route edit may invalidate more downloaded code |
| Shared code module plus route modules | Cache common code separately while retaining lazy route delivery | Toolchain/linking, memory/table ABI, loader and extra-request costs |

The December29 accepted starting direction is a persistent app-wide or route-group
instance for stateful apps, with independent static pages where appropriate.
Measure that implementation before adding dynamic shared-library infrastructure. This changes browser entry/dispatch generation and
packaging; it is not concatenating existing Wasm files. Generated clients currently
export the same entry names and own route-specific state. A grouped implementation
must preserve per-page schema checks, instance/event lifetimes, cleanup, routing,
server-code exclusion and native-to-browser state compatibility.

## Measurement requirements

Use representative normal apps as well as the documentation site. Compare:

- Raw, gzip and Brotli sizes of all delivered Wasm, JavaScript and state.
- Cold first-page load, realistic sequences of distinct routes, repeat visits,
  and a new release where one route or a common dependency changed.
- Transfer bytes under explicit asset URLs, cache headers, compression and cache
  state; distinguish network reuse from Wasm compilation/instantiation reuse.
- Startup/first interaction, memory, extra requests, and build/incremental costs.
- Correctness with each bundle/bridge/state schema combination.

Preserve route-specific logical build outputs and dependency tracking while
experimenting with grouping; bundle boundaries need not match compiler process
boundaries. Measure the precise group boundaries and loading policy. No new
bundling mode, shared-library ABI or caching policy is implemented by this note.

## Reuse and reference notes

Awesome Goose and Goose Index were rechecked. Continue with the already pinned
Goose-to-Wasm toolchain and existing compiler/bridge contracts for measurement;
no new library was selected or adopted. Actual pinned `goosew --help` exposes
`--wasm-stats`, `--wasm-deps` and `--jobs N|auto` (auto by default). B328 should
account for those existing downstream threads when evaluating compiler parallelism
and avoid assuming every tool is single-threaded. Existence of these options does
not establish Gandr shared-module or multi-route client support.

Leptos's [binary-size guidance](https://book.leptos.dev/deployment/binary_size.html)
reinforces measuring production/compressed delivery. The WebAssembly
[dynamic-linking convention](https://github.com/WebAssembly/tool-conventions/blob/main/DynamicLinking.md)
describes Emscripten/LLVM-specific machinery and labels its ABI unfinished; do not
assume it is supplied by our direct-Wasm compiler.


Read-only starting inventory: the saved successful258-route website build has
173 filesystem-route client modules (172 distinct byte hashes), totaling
6,789,796 raw bytes or2,930,731 bytes when each is gzip-compressed separately at
level9. Median route module:27,390 raw /16,243 gzip bytes. Separate demo/sample
Wasm, JS and serialized state are excluded. These totals do not describe a typical
visit, actual HTTP transfers, or the size of an app-wide bundle. The two identical
modules are aliases for the ToDo source/preview page; most cross-route sharing
would require actual code analysis and a qualified grouped build, not whole-file
hash matching. Inventory: build/website-coordination-dec17/wasm-delivery-inventory.json.
No delivery timing or new bundling implementation was performed.

## Resumption, activation and update granularity — December18 clarification

Current supported profiles retain server HTML and restore a validated bounded
state image into Wasm, rather than rerunning component templates to recreate
that initial HTML. The bridge still performs binding/activation work and selected
initial effects. This is not zero browser execution or arbitrary suspended
server-task migration. The default solid-bridge auto entry eagerly downloads/
compiles the route Wasm when its script sees solid-state, then binds listeners.

Interaction-triggered code download, hover/focus/visibility prefetch and
independent island activation remain unimplemented. B289 captures a bounded
set of static button clicks after bridge loading begins, not a general lazy
activation loader or events arriving before its script. Route preloading is
a separate navigation capability. Qwik combines state/listener restoration with
lazy symbol loading and proactive prefetch; hover is a possible early-load hint,
not the definition of resumability. See [Qwik resumability](https://qwik.dev/docs/concepts/resumable/)
and [prefetching](https://qwik.dev/docs/advanced/modules-prefetching/).

Fine-grained updates operate within our supported graph independently from
network bundle/island boundaries. A page bundle can update one text node;
multiple independent downloads do not inherently imply fine-grained updates.
The December7 decision deliberately selected per-page code delivery before
independent islands because of runtime duplication and linking/ABI complexity.
A future page-level delayed activation experiment can precede island splitting,
but must handle keyboard/touch/form intents, first-interaction latency, bounded
event capture and cross-region dependencies. No such loader was implemented
by this discussion. Include these costs when comparing route-group bundles.

## Shared application state — December29 review

Toby raised shared state and repeated runtime code while reviewing the native
compiler work. Current route Wasm instances have separate memories and state;
there is no persistent cross-route reactive application owner. Components within
one route can share reactive values, and the generic JavaScript bridge is
shared, but those facts do not deduplicate Wasm runtime code across routes.

For stateful apps, use a persistent application owner above disposable route
owners, initially using an app-wide or grouped static Wasm bundle. Toby accepted
this design direction December29 for B017/B018/B029; the mode is not implemented.
Bundle identity and instance lifetime are separate: one downloaded bundle still
loses state if navigation recreates its instance. Full document reload likewise
requires explicit persistence. Multiple modules could coordinate through a
designed ABI; simply sharing memory or loading the same bridge is insufficient
to establish one reactive graph and ownership model. Keep this distinction in
B035's later linking review.

Leptos provides [application context](https://book.leptos.dev/15_global_state.html),
[context between islands](https://book.leptos.dev/islands.html) and
[lazy code splitting](https://book.leptos.dev/deployment/binary_size.html).
These are references for coherent shared ownership, not evidence that Gandr
already implements equivalent cross-route semantics. Native FTLC integration
does not change browser Wasm packaging or ownership.

### Qualified two-view ownership proof — December29

The [shared-state project](../../examples/async_app_state/README.md) now runs
one native owner and one resumed browser instance containing two conditional
views imported from separate GSX files. Root state persists across switches;
view-local state resets on remount, callbacks update the root, stale generations
reject, and a second SSR owner starts independently. The Chromium check counts
one Wasm fetch/instance and zero async refetches after resumption. This supplies
an ownership building block, not an app-wide filesystem-route bundle, URL
router or delivery-size comparison. Current route packaging remains unchanged.

A separate zero-async-job experiment was not adopted: the existing owner emits
`jobs: Job[0]`, which pinned native Goose rejects as a struct field. A synchronous
owned-view path should avoid allocating a dummy task Program merely to satisfy
that layout. Keep this as a focused emitter follow-up under B007/B018; the
qualified project retains its real initial async read.

### Accepted application direction — December29

Toby agreed to the following separation while the website edit-loop work continues:

- A stateful application or route group has one initial Wasm bundle and a
  persistent browser instance across client-side navigation.
- Application-owned shared state survives route changes; route-local state
  retires with the route and starts fresh on remount.
- Independent static documentation pages can remain separate and need no Wasm
  when they have no browser interaction.
- Establish these ownership lifetimes before adding lazy route chunks. A cached
  download alone does not preserve an instance; full reload persistence remains
  explicit.
- SSR application state remains isolated per request and user.

The synchronous-only application owner and a state layout beyond the flattened
63-field page budget are prerequisites for general apps. The qualified two-view
async proof remains the starting point, not a general router or grouping mode.
App/group declaration, route dispatch and SSR/resume schema details still need
design; no new configuration spelling or compiler implementation is selected.
