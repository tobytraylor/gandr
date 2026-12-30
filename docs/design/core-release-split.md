# Proposed Core Language release split

December29, 2026. Toby chose the direction of splitting current 0.1 into two
releases and renumbering later pre-1.0 milestones. This is the concrete proposed
dividing line; phase assignments have not yet been changed. Stable B-numbers,
completed history and existing qualified capabilities are preserved.

## Proposed sequence

| Release | Name | Dividing line |
| --- | --- | --- |
| 0.1 | Core Language and SDK | Ship the currently supported bounded language, useful normal project workflow and LLM guidance/feedback as a fresh qualified SDK. Fix defects in that advertised surface. |
| 0.2 | Reactive Ownership and Transactions | Complete the broader scheduling, dynamic ownership, stores, async mutation/recovery and lifetime composition currently collected in 0.1. |
| 0.3 | Framework and Developer Workflow | Current 0.2: general routing/navigation, rendering/SSG, deployment and broader workflow integration. |
| 0.4 | Batteries Included / Extensions | Current 0.3: deeper auth, database, i18n, UI/search and package integration. |
| 0.5 | Benchmarks and Optimization | Current 0.4: measured browser/backend/build improvements and toolchain/delivery adoption. |
| 1.0 | Stabilizing | Retain the existing reliability, security, platform and compatibility milestone. |

## What 0.1 would include

Keep the working supported profiles: typed GSX/Goose helpers and values;
signals/memos, staged commits and effects; bounded components, callbacks,
Children/context, controls, refs, keyed lists and drafts; standalone async
functions, qualified async views/boundaries and current server/action slices.
The private two-view shared-owner example is included with its actual async-view
limits. Compiler-embedded cards, structured diagnostics, formatting and current
LSP capabilities are part of the useful authoring surface.

Include the already-working project-root CLI, minimal/filesystem-site starters,
check/build/dev/export, local example import and version pins. Their presence
does not require completing every routing/framework parent. Current-directory
JSON checks work for filesystem sites as well as resumable projects; an older
B082 paragraph was stale, not an unimplemented quick win.

The finish line is a frozen advertised profile matrix, a fresh matched SDK with
focused outside-checkout qualification, correct guides/examples/release notes,
and explicit support/version/reporting/publication decisions. Existing SDK
receipts remain tied to their original snapshots. Experimental code remains
labeled by profile; there is no full Solid 2 compatibility claim.

## What moves to the proposed 0.2

Keep the full B002 objective intact: async mutation transactions and their
ownership/store dependencies are scheduled later, not abandoned or marked done.
The main remaining implementation groups are B007/B010/B011 dynamic ownership
and composition, B006/B013 store/dependency generality, B002/B004/B005/B008/B014
scheduling/recovery/optimistic composition, and the related B047/B050–B052
stream/resource/error contracts. Broader B009 value combinations, B099 module
visibility/integration, B084/B312 recovery/workspace tooling and B015 conformance
coverage follow the same rule: ship their working slices in 0.1, retain their
wider pending work for the second core release.

A job-free synchronous owner is a useful first 0.2 increment. Automatic route
bundles and URL/history navigation remain framework integration; a single
conditional two-view proof does not complete them. The FTLC prototype and URL
scanner remain measured research, not new default-toolchain dependencies for
shipping 0.1. C/runtime splitting is still deferred.

## Small candidates to pull forward

| Priority | Existing scope | Proposed first-release work | Assessment |
| --- | --- | --- | --- |
| 1 | B082/B085 selected release gate | Refresh and qualify the SDK containing the current CLI/compiler/guides/bridges; verify the advertised project-root workflows and release metadata. | Required finishing work; reuses existing machinery. This does not pull all future platform/CI policy into 0.1. |
| 2 | B001/B104 selected authoring gate | Finish one finite consistency pass over the advertised profile matrix, offline cards and curated installed examples. Remove stale claims and preserve code-only limits. | High LLM value, small bounded documentation/package work. Do not turn it into a rewrite of all documentation or universal doctest coverage. |
| 3 | B361 preview boundary | Move host headings/badges outside the landing component surface and preserve the lighter component area; check equivalent affected previews. | Small website-only quality improvement. Currently unscheduled; coordinate existing preview work rather than invent another player. |

Several apparent candidates are already completed: B096 Source navigation,
B325 reference links, B352 roadmap articles, B303 native prompt primitives,
B309 UI Button scaffold and B346 optional Pixi setup. Include the applicable
qualified pieces in the release rather than reopen them or count them as new
implementation wins. Wider extension selection and prompt widgets stay later.

Do not pull CSS scoping, typed/code-defined routing, grouped Wasm/navigation,
variable-sized resumption, generic deployment, broad extension integration,
auth/database lifecycle or FTLC default adoption forward as easy checkboxes.
They have unresolved contracts or substantial integration cost. Finishing the
existing core matters more than increasing the feature count.

## Applying the decision

After reviewing this cut, update the canonical milestone mapping and generated
website once as a coherent change. Keep B-items stable and use bounded release
subtasks for first-release packaging/documentation gates; do not mark a broad
parent complete merely because its 0.1 slice ships. The previous bounded-cut
review is historical context; this proposal retains the full goal in 0.2.
