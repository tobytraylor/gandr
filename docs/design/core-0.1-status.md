# Current 0.1 status and build/state factoring

Updated December31, 2026. Current source capability summary, not a new SDK
qualification or an agreed reduction of release scope.
Canonical statuses remain in [the burndown](burndown.md) and each B-item.

The latest direction is to divide current 0.1 into two releases and renumber the
later pre-1.0 milestones. The [concrete split proposal](core-release-split.md)
separates the bounded supported SDK from general reactive ownership/transactions.
The exact division and pull-ins are still being reviewed; public phase mapping
has not been reassigned by this status update.

## What remains in the language

The foundations work in their documented profiles. The remaining core parents
are integration/generalization work, rather than a list of small missing syntax
cases. The explicit full B002 scope remains selected, including its ownership
and store dependencies.

| Area | Remaining work | Existing items |
| --- | --- | --- |
| Ownership and composition | Broader generated child/task/stream lifetimes, dynamic factories, async callbacks/refs and richer form ownership. The async-row stream provider remains parked at a direct-Wasm activation-stack failure. | B007, B010, B011, B012 |
| Stores and dependency graphs | General projections, computed-index/lazy recovery, writable lenses and precise dependencies across structural edits and async owners. | B006, B013 |
| Scheduling, mutations and effects | Writes held across suspension with coherent commit/discard; wider status/latest/boundary consumers; broader effect captures/async cleanup; optimistic rollback and confirmed-versus-optimistic policy, concurrent settlement and revalidation. Iterators and richer local async recovery remain open too. | B002, B004, B005, B008, B014 |
| Values and modules | Richer collection/value combinations, general server/layout imports and explicit visibility/ownership across native and browser inputs. | B009, B099 |
| Streams, recovery and safety | Rich payload ownership and host wiring; borrowing/transfer/async resource cleanup; cycle/admission handling, richer typed recovery and broader fairness/backpressure qualification. | B047, B050, B051, B052, B026 |
| Authoring and coverage | Remaining diagnostic/recovery/lint coverage, workspace indexing/rename and attributed conformance coverage of advertised profile combinations. | B084, B312, B015 |

The private job-free synchronous owner increment in [B007](../roadmap/B007.md)
now reuses lifetime/publication machinery without an async Program. Its optional
support-only effect slice runs scalar client effects with copied handle cleanup;
native SSR remains inert and broader lifecycle/async/boundary composition stays
open. The existing two-view source passes native and actual Chromium resumption checks.
It does not by itself close the dynamic ownership/store/transaction parents.
General routing, bundling and deployment keep their current later milestones;
they are not silently added to the 0.1 finish line by this review.

## What remains to turn source into a release

Earlier SDK/readiness receipts belong to their frozen candidates; they
do not qualify the later compiler, host or guide changes. After selecting the
source finish line, assemble a fresh matched SDK and run the relevant existing
outside-checkout install/new/check/build/dev/export, runtime/browser/editor and
recovery checks. Bind release notes, examples, guides, bridges, notices and
checksums to that exact candidate. Do not repeat unrelated qualification between
small source changes.

The next public immutable version/channel, supported matrix and publication
approval still need explicit decisions. The selected private vulnerability
reporting channel needs enablement/verification. See the
[release contents](core-0.1-release-contents.md),
[readiness pack](core-0.1-readiness-pack.md) and [B085](../roadmap/B085.md).
The [December25 cut-line proposal](core-0.1-release-review.md) is historical;
its proposed bounded B002 cut was not chosen.

## Three separate factoring tracks

| Track | Current implementation | Next boundary |
| --- | --- | --- |
| Native compilation | Goose emits one C unit per entry. The combined FTLC prototype keeps Goose/C handoffs in memory and has opt-in whole-result/function reuse. Contributor compiler builds also reuse unchanged objects. A normal production site combines compiled routes into one native host; watch mode can use per-route native modules. | Qualify a routed native app and SDK/profile coverage before adoption. FTLC source-unit objects still reparse; parsed dependency reuse is not implemented. Runtime/per-module C splitting remains deferred. |
| Browser code delivery | Interactive filesystem routes still have separate Wasm modules/instances and memories. The shared JS bridge does not deduplicate Wasm runtime code or unify state. | Evaluate static app-wide/route-group generation before dynamic linking; preserve schema, lifetime and cache boundaries. No automatic route grouping or delivery-size win is qualified. |
| Application/view state | Private async and job-free synchronous owner entries now import two views. Its root signal survives switches, child locals reset, stale events reject and SSR owners stay independent. The browser uses one instance without a resume refetch. | Integrate normal profile selection and persistent navigation/route lifetimes. The proof switches conditional views; it is not URL/history navigation or state persistence across full reloads. |

Bundle identity and instance lifetime are separate: downloading one module does
not retain state if navigation creates a new instance. These changes reuse owned
state and generation authority; they do not change Goose's memory model.

[Native compiler findings](ftlc-evaluation.md#incremental-compilation-granularity)
and [browser delivery/state review](browser-wasm-delivery.md) retain the detailed
measurements and scope. FTLC has useful measured native results but remains a
separate prototype, not the production SDK compiler. No Rust comparison or
browser/full-website build-speed claim is established.
