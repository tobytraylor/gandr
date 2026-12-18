# Independent static async children — B007/B004

December 11, 2026 implementation/review slice. This is new compiler/runtime work,
not only a documentation inventory. Actual input:
[IndependentChildren.gsx](../../examples/async/IndependentChildren.gsx).

`src/compiler/async_owners.goose` emits lifetimes and dependency-coherent update
groups for multi-instance `--async-view` programs. The single-instance path keeps
its existing specialization. Parent indices come from the shared static GSX
lowerer. `src/runtime/tasks/component_scopes.goose` stores bounded static
lifetimes with opaque identity/slot/generation handles. It uses B003's monotonic
identity allocator; request execution, results and cancellation remain B003.
This is not a second task scheduler or a connection to B054 output streams.

Each microtask flush is one logical change. Conservative transitive dependencies
expand its field mask; overlapping pending groups merge. Disjoint changes can
publish separately. Shared parent changes and multiple writes within one flush
remain atomic. Copy only a completed group's fields into the committed image;
do not expose another group's tentative fields or clear its queued writes.
Failures block their own group rather than preventing independent service.
Global status remains diagnostic and can report failure during sibling progress.

A static child owns its jobs. Retirement cascades through its actual static
parentage, cancels exclusive jobs, prevents retired computation/events/effects/DOM
writes and rejects stale tickets. Program storage is replaced only after its
queued cancellation commands drain. Child setup completion is tracked separately
from mounted lifetime. Handles from another page owner are rejected.

Current bounds: 64 static instances, 63 fields, four async signals. Retired static
slots are never remounted/reused; generations are checked but not recycled.
Renderer/test `dispose_child` retires work without removing rendered DOM. General
conditional mounting, output handles, shared tasks/cache consumers, cleanup hooks,
Loading/Errored/Reveal and streaming SSR remain open. Neither a handwritten host
retirement call nor this static example completes those broader features.

Manifest format 5 remains structurally compatible and adds componentOwnership:1
and parent indices for multi-instance async programs. The schema includes a new
static-component-owners-v1 contract marker, rejecting old images. State images
remain complete initial views and do not serialize pending/retired lifetimes.

Build: `python3 scripts/build-independent-children.py`.
Focused tests: `npm test -- --independent-children-only`; this compiles actual
input, checks native/Wasm and host behavior, and instruments generated native
code with ASan/UBSan (leak sanitizer disabled in this environment). Evidence lives
under build/independent_children and is archived after publication checks. The
full suite and broad integration sweeps await Toby's review agreement.

Review the [Learn article](http://localhost:5575/docs/concepts/ownership),
[Reference](http://localhost:5575/docs/reference/ownership) and
[example](http://localhost:5575/examples/independent-children). In particular,
review same-flush coherence, overlapping update groups and the boundary between
static lifecycle interop and eventual dynamic component authoring.

The current [Solid 2 migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md)
was rechecked December 11: nested roots follow their parent by default, reads
stay committed until flush and resource tuples are replaced by async computations.
This slice keeps Gandr syntax and adds no removed lifecycle/resource helper API.

Review evidence: [static-owners-20261211T213230Z](../../results/batches/static-owners-20261211T213230Z/manifest.json).
Fifteen native/Wasm lifecycle cases and their ASan/UBSan runs, eight Wasm/host
checks and ten Chromium/Firefox publication checks pass. The final preview is
on port 5575. The full suite was deliberately not run.
