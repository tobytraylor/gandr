# Reveal ordering: first compiler slice

B126 is the bounded Reveal portion of B005. The canonical example is
[Reveal.gsx](../../examples/async/Reveal.gsx), with preview `/reveal-boundaries`
and explorer `/examples/reveal`. The compiler and publication policy are Goose.
No additional scheduler, JavaScript application model or resource tuple is used.

## Authoring

`Reveal` accepts direct `Loading` or `Reveal` children and two literal props:

| Prop | Values | Default |
| --- | --- | --- |
| `order` | `"sequential"`, `"together"`, `"natural"` | `"sequential"` |
| `collapsed` | Boolean | `false` |

Sequential releases the ready prefix in source registration order. Together
releases all direct slots when each has its own first content available. Natural
lets slots reveal independently. Collapsed sequential groups emit only the
frontier fallback; later fallback tails are empty ranges. The prop is ignored
for the other two orders. No legacy SuspenseList, forwards/backwards or tail API.

These semantics follow [Solid 2 Reveal](https://docs.solidjs.com/reference/solid-js/components-jsx/reveal/)
and its [migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md).
This is Gandr's own explanation and bounded implementation, not full parity.

## Execution and coherent publication

Every live slot starts eligible work eagerly. Order controls first visibility,
not function execution, I/O dispatch or completion order. A later slot may finish
and commit its initial data while hidden; its DOM, events and visible effects
remain gated. An unrelated sibling or shell can publish while the group waits.

The compiler records direct member IDs. Existing Loading owns nearest-boundary
readiness; nested Loading does not become another direct group slot. A direct
slot may reveal its own content with a nested fallback still pending. Synchronous
slots need no asynchronous frame or artificial barrier.

Eligibility is calculated after committed field copies, using both current and
published readiness, matching source dependencies, queued-write barriers and
matching conditional generations. No separate available-result cache or task
queue is introduced. Together/sequential release is applied to the existing
Loading content flags. Released slots stay released during refresh; old content
and local state remain until coherent replacement data publishes.

A whole group can live in a Show child. Closing it cancels owned work and clears
its flags. Remount renews component generations/local state and repeats first
reveal ordering. Stale completions and events reject. A failed first attempt
keeps the existing diagnostic Loading behavior; source changes or remount can
recover. General error-slot and Errored interaction remain open.

Collapsed frontier changes can alter fallback HTML even when a slot's content
flag stays false. The Wasm client tracks that fallback mask separately and
updates the materialized range. Newly placed Show ranges already contain the
right content/fallbacks; nested or newly activated ranges are not placed twice.
DOM placement completes before visible effects run.

## ABI and bounds

Manifest format 10, profile `async-view-reveal-v1`, ownership version 6 and schema
marker `reveal-boundaries-v1`. The manifest records order, collapsed and direct
member IDs. Existing Loading/Errored formats are retained. The State layout
continues to use Loading flags; validation additionally rejects sequential holes
and partial together groups. Completed closed/open SSR images resume without
refetch or DOM replacement. Initial pending images and other policy schemas
reject. Native HTTP remains completed-only; no pending host I/O is serialized.

At most eight total Reveal groups and sixteen total Loading boundaries, with
one to eight direct Loading slots per group. The Reveal profile permits sixteen async
signals. The 63-field and 64-instance bounds still apply. Nested Loading and
whole-group conditional lifetimes are supported. Direct nested groups now compose as described below. Arbitrary child discovery, keyed/dynamic registration, Errored/error escalation,
reactive policy props, server-function integration and streaming SSR are pending.

## Replay comparison (B127)

The public example has three four-item groups with identical source IDs and
latencies: 2000, 4000, 500 and 1000 ms. Item 3 is first to complete. The shared
`RevealFunctions.gsx` helper supplies both displayed delays and the native
HTTP timer adapter through its generated pure function, so the schedule has
one authoring source. The URL carries both run and group identity to avoid
browser cache locks on identical simultaneous GETs; item data and its delay stay the same.
Browser HTTP connection scheduling may add queuing; no transport multiplexing
is implied by eager language dispatch.

Each Reset increments its own integer signal. Literal `Show keyed={true}`
remounts on identity change even while `when` remains truthy. Zero unmounts;
without keyed, Show keeps its original boolean contract. Retirement cancels
pending work before frame reuse, clears only that branch's Loading flags and
renews generations. Keyed snapshots validate the selected identity and active
condition. Keyed pages use format 11, ownership 7 and the `keyed-show-v1` marker;
Reveal additionally uses `async-view-reveal-v2`. Unkeyed formats stay unchanged.
This does not implement keyed/dynamic Reveal slot membership.

Reveal permits sixteen async signals and sixteen total Loading boundaries;
non-Reveal owners retain four/eight limits. Eight total groups and eight
direct slots per group remain the bounds. The twelve-job demo uses a 1024-page
Wasm region budget because the pinned Goose backend's aggregate activation
frames exceed the smaller budget during restore. This is a bounded prototype,
not a memory optimization or a general async graph expansion.

## Focused checks

`npm test -- --reveal-only` builds the comparison plus preserved static policy fixtures,
runs generated-owner native/Wasm parity and ASan/UBSan, checks image resumption
and unsupported syntax. `node tests/reveal_browser.mjs` exercises the real site,
source-backed docs and native preview on reserved port 5575 in Chromium/Firefox.
Development reports stay in build/. Full suite, broad site sweeps and performance
measurements remain deferred.

Completion evidence: [immutable selected sources, artifacts and focused reports](../../results/batches/reveal-20261213T050823Z/manifest.json). 134 lifecycle cases pass native/Wasm and ASan/UBSan; 19 Wasm/resumption checks, 21 compiler checks and 30 Chromium/Firefox publication checks pass. Existing Loading and Errored regression slices also pass. Full suite and performance tests were not run.

B127 evidence: [selected source/artifact snapshot](../../results/batches/reveal-comparison-20261213T061500Z/manifest.json). Twenty-two comparison lifecycle cases pass native/Wasm and ASan/UBSan; three comparison resumption/parity checks, 29 compiler checks and 24 Chromium/Firefox checks pass. The preserved 134 policy lifecycle cases and 19 policy resumption checks also pass. Full suite and performance runs remain deferred.

## Nested groups (B128)

A direct Reveal child registers one tagged composite slot; a direct Loading
registers a leaf slot. Group parent IDs are fixed at compile time. A Loading
child's content severs Reveal membership, so a group there is independent of
the outer coordination while still subject to Loading ancestor visibility.
Automatic discovery through arbitrary component/intrinsic wrappers is rejected.

Readiness computes up the static tree: sequential needs its first slot, together
needs all direct slots and natural needs any slot. Permission then flows down:
sequential allows its current composite to make local progress but only advances
past it at full recursive direct-slot completion; together permits every slot
when all are minimally ready; natural permits each independently. Existing
Loading flags and sticky released content supply refresh retention. No group
readiness fields, output objects, task queues or JavaScript policy are added.
Collapsed parents suppress all fallbacks in later composite slots; inner local
frontiers remain active at the outer frontier. Group-local permission does not
make hidden events/effects available or materialize missing ancestor ranges.

Actual source: [NestedReveal.gsx](../../examples/async/NestedReveal.gsx),
`/examples/nested-reveal` and `/docs/concepts/nested-reveal`. New nested-only
ABI: format 12 / async-view-reveal-v3 / ownership 8 / nested-reveal-v1 schema
marker, with explicit parent and tagged member metadata. Flat formats are
preserved. Bounds remain eight total groups, one to eight direct members,
sixteen async signals/Loading boundaries, 63 fields and 64 instances. Errored,
dynamic registration, arbitrary descendant discovery and streaming stay pending.

Focused policy fixtures cover all nine outer/inner combinations, both collapsed
settings, two contrasting completion sequences, explicit valid visibility masks,
retained refresh, cancellation/remount and completed-only resumption. Three-level
and Loading-severance cases exercise scope restoration and minimal/full readiness.
Run `npm test -- --nested-reveal-only` plus affected browser publication checks.

B128 evidence: [selected immutable source/artifact snapshot](../../results/batches/nested-reveal-20261213T064030Z/manifest.json). 246 native/Wasm/sanitized lifecycle checks, 57 Wasm/parity/resumption checks, 30 compiler checks and 22 Chromium/Firefox checks pass. Existing flat policy/comparison, Loading and Errored focused regressions pass. Full suite and performance measurements remain deferred.

### Slower demonstration schedule

At Toby's request both public examples now use 2 s / 4 s / 0.5 s / 1 s.
Their build commands select `--async-timeout-ms 15000`; other async builds keep
the 1000 ms default. Non-default timeout policy contributes to the schema.
The native adapters extend only their own page/input request and backend GET
deadlines to 15 s. Other reactor requests retain the 1500 ms default.

Slower schedule verification: [selected timing evidence](../../results/batches/reveal-timing-20261213T065424Z/manifest.json). Both browsers pass the comparison/nested checks; native/Wasm boundary tests and real HTTP checks confirm longer demo budgets without changing ordinary deadline defaults.

### Public three-mode example composition

The public nested page now uses sequential → sequential, together → sequential
and natural → natural, with 1/2/3/4 input order in every section. With the shared
slow item 2, these show 1 then 2/3/4; all four together; and natural 3/4/1/2.
The earlier sequential → natural behavior (1/3 then 2/4) was intentional nesting
but did not match Toby's requested comparison. General nesting semantics and
policy fixtures remain unchanged. [Current demo evidence](../../results/batches/reveal-demo-order-20261213T071800Z/manifest.json)
contains the actual source and 24 Chromium/Firefox checks.

## B129–B132 composition extension

The restrictions above describe the original increment. Direct Loading/Loading,
Loading/Reveal, Loading/Errored and Errored/Reveal composition now follow
[the checked composition contract](boundary-composition.md). A handled error
counts as output only within its scope; unrelated data still gates readiness.
One Errored per page, static membership, completed-only SSR and existing bounds
remain. Nested errors, Show/For error pages, server-function errors and streaming
are still unsupported. Error composition uses format 13 / ownership 9.
