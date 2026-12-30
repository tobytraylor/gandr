# 0.1 Core Language release cut-line proposal

**Historical December25 proposal.** Use the
[current 0.1 status](core-0.1-status.md) for the remaining work and build/state
factoring position. The later explicit decision retains full B002 scheduling,
ownership and store integration; its bounded cut proposed below was not chosen.
Subsequent SDK/source increments keep their own evidence identities.

December25, 2026. B355 review-ready proposal, **not an agreed change to release
scope or a release approval**. Toby authorized this review after the B001/B084
feedback and guidance corrections. The final target remains the broader
Solid2-oriented language/framework; this proposal defines a finite candidate
using existing bounded contracts rather than treating every partial parent as
an unfinished release requirement.

## Recommendation

Freeze new discretionary language features for the candidate. Spend the next
work on checking and packaging the current supported surface, making its
limits discoverable, and resolving failures in that surface. A newly reproduced
correctness, memory/lifecycle, validation or source/package mismatch takes
precedence. Interesting additional syntax, broader ownership and another
microbenchmark do not silently extend the release finish line.

The Goose capability generator found **116 pending records** in the current
355-record backlog: 22 core, 21 framework, 16 extensions, 18 performance,
9 stabilizing, 9 proposals and 21 later/research. It retains 238 implemented
records and one cancelled record. These counts describe records, not a release
completion percentage. Completed B305/B306/B307/B308/B345 slices are not
requeued merely because their parents retain broader work.

`docs/design/core-0.1-backlog-triage.json` contains a per-ID inventory derived
from that canonical generator, with source identities, current phase/status,
proposed disposition, remaining gap, dependencies, qualitative cost/risk and
evidence references. Every pending ID is included once. The inventory is a
planning snapshot, not a new status authority. No milestone, completed history
or explicit deferral is changed by its dispositions.

## Proposed supported surface

- **Default synchronous GSX:** the documented bounded values, components, source/memo scheduling, draft updates, keyed rows, effects, controls, callbacks, Children/context and static refs. Preserve each feature's actual limits instead of describing the profile as general dynamic ownership.
- **Standalone async functions:** admitted signatures and owned values, explicit await, dependency-ready calls, finite control flow, mutable locals/declared record paths and cooperative continuation through the matched task/frame runtime. No general iterator, local typed-recovery or fairness guarantee.
- **Static async views and boundaries:** admitted async signals, coherent retained refresh, completed-image resumption and the separately qualified static Loading/Errored/Reveal/effect combinations. A working combination does not imply every combination works.
- **Existing action/server slices:** separate native/browser code, strict bounded codecs, busy/token/cancellation authority and restricted development transport. These are useful existing integrations, not a production auth/database/HTTP claim or concurrent optimistic transaction system.
- **Existing internal libraries:** bounded tasks, owner registries, event streams and output components retain their explicit library contracts. Runtime proofs do not establish automatic runtime-sized GSX child/task/effect/output wiring.

Use the [Reference](../reference/(reference).md),
[compiler profile selection](../reference/compiler.md), current feature design
contracts and actual source examples as the authoring authority. Exact value,
frame, field and ownership bounds belong in those contracts; this review does
not introduce another numeric rule catalog or new authoring API.

## Platform and version decisions still needed

Recommend **the currently qualified Linux x86_64 native host and desktop
Chromium/Firefox** as the initial candidate evidence boundary. Record the actual
OS/libc, native compiler/linker, browser builds and pinned Goose v2026.6 /
Goose-to-Wasm v2026.6-10 used by qualification. This does not establish every
Linux distribution, WebKit/Safari, Windows/macOS or real mobile hardware.
Viewport emulation is not device qualification.

The minimal native app needs the documented C toolchain, pkg-config and libuv
development boundary. SQLite is required by selected extensions/the website,
not imposed on every app. Python/Node remain contributor/test tools; the
installed ordinary app workflow must continue to work without them.

`0.1.0-beta.1` already has a historical changelog/release record. Choose the next
candidate version/channel explicitly; never replace an existing immutable SDK
under the same version. A source checkout, an installed SDK, a private beta and
a public production release are different claims. Existing private access does
not authorize changing repository visibility or publishing assets.

Agreement is still needed on the bounded 0.1 cut line, the next version/channel
and the initial support matrix. The review proceeds with this recommendation;
it does not fabricate those decisions or mark B355 complete.

## Ordered queue and stopping rules

| Order | Existing items | Concrete work | Acceptance and stopping rule | Cost/risk |
| --- | --- | --- | --- | --- |
| 1 | B355, B084/B001/B104, B031/B085 | Freeze the candidate contract, support statement and source identity; close known contradictions in advertised guidance. | A reviewable profile/support/known-limits list and exact source snapshot; no new breadth. User scope decisions stay explicit. | Small review effort; policy decision required. |
| 2 | B002–B015, B026/B047/B050–B052/B099 and supporting B016/B019 | Run the existing combined release-core battery and identify foundational checks needed for each advertised profile. Fix reproduced failures in that surface. | Preserve commands, statuses, failed attempts, source/tool identities and real native/Wasm/browser distinctions. A selected battery passing is not the whole suite or full conformance. Stop extending semantics after selected gates pass. | Medium qualification effort; regression/environment failures may change priority. |
| 3 | B082/B085, with existing B001/B084/B312 artifacts | Assemble one versioned, relocatable SDK candidate from that frozen snapshot and qualify it outside the checkout. | Manifest/license hashes, matched compiler/runtime/bridges, offline repair guides, doctor/new/check/build/dev and applicable filesystem-site export, project pins, update/rollback and consumer Python/Node independence. Use isolated homes/outputs; do not replace installed defaults. | Medium; native prerequisites and package drift are primary risks. |
| 4 | B085/B031/B030/B083/B104 | Publish a local candidate evidence index, known limits, compatibility/migration/rollback instructions and artifact inventory for final review. | All advertised claims point to current candidate evidence; unresolved issues are explicit. Broad security, platform and conformance audits remain separate. Publicly distributed assets need resolved notices/rights. No remote action. | Small/medium documentation and artifact audit; public-distribution decisions may block publication. |
| 5 | B246/B247 | Honor the requested release-stage frame/native review with a bounded review of existing generated-code and recorded problems. | Record concrete issues and their owning layer; do not turn optional measurements/tuning into a new blanket gate or start deferred B248–B251 campaigns. | Bounded review first; optimization cost unknown until a problem exists. |

Orders 1–4 are the proposed finite shipping path. Order 5 records the previously
requested release-stage review without treating performance work as a default
correctness blocker. Hosting, signing, release CI expansion and remote Git/SDK
publication need their own explicit scope/authorization; they are not performed
by this plan.

## Backlog dispositions

The 21 core capability parents beside B355 have working bounded foundations.
Propose **qualify the advertised slice; keep the broader parent partial**.
Dynamic membership/output cleanup (B007/B010/B011), general graphs/stores
(B006/B013), rich/local recovery (B052), resource transfer/async release (B050),
broader streams (B047), concurrent reconciliation (B014) and universal fairness
(B026/B051) require substantial contracts and qualification. They are not
implementation-ready small finishing touches.

Framework/developer items keep their existing 0.2 placement. Selected packaging,
image-validation, docs and server-code boundaries can be prerequisites to a
trustworthy 0.1 candidate without moving their entire parent into 0.1. General
routing/navigation, variable-size state, streaming handoff, dynamic SSG,
colocated CSS and new deployment adapters remain outside the proposed cut.

Extensions, branding, broader integration and benchmark campaigns retain their
existing milestones. In particular, persistent ToDo storage remains explicitly
1.0. Do not pull it forward to obtain a full-stack example or size comparison.
B033 agent-productivity comparisons and B349 broad contract/type redesign are
not needed to claim the existing checked type surface; no productivity or
performance superiority is asserted.

Deferred proposals, representation alternatives, public editor marketplaces,
upstream PRs/toolchain forks and later library reevaluations retain their
existing gates. The [ranked Blood ideas and four-language memory comparison](llm-first-release-review.md)
remain parked; this review does not adopt them.

## What the review found

- **No new reproducible core product defect was established by the read-only audit.** That is limited evidence, not proof of defect absence. The fresh `npm test -- --release-core-only` battery passed with all 1,806 hashed source inputs unchanged during execution. Commands, log and source identities are under `build/dec25-release/B355/`; this selected pass does not replace the foundational/full-suite or candidate SDK gates.
- **The old B007 receipt is not a current blocker:** inspection confirms it is labeled historical and points to the nested-owner superseding qualification. Preserve the old bytes and use the newer/current candidate evidence; do not rewrite history to make hashes look fresh.
- **One README limitation was stale:** two independent server error scopes already have native/Wasm and controlled typed-RPC proof. The README now states that bounded scope while retaining the nested-server-error-tree exclusion. The current server-boundary reference was already correct; no new compiler admission was needed.
- **Package qualification remains candidate-specific:** old SDK tests or current source tests do not establish that a newly assembled SDK contains the same compiler, guides, runtime or host assets. The subsequently authorized [private development candidate](core-0.1-sdk-candidate.md) now passes its exact install/relocation/runtime/browser gates. A final immutable release version/channel, support policy and publication decision remain separate; the candidate is not a claimed public release.
- **Public source/site distribution has a recorded notice question:** the existing pre-push review flags selected graphics effects. Inspect the actual candidate manifest and resolve or explicitly exclude affected assets before public distribution; do not infer a new license grant or block an unrelated artifact without inspecting its contents.

## Evidence and review limits

The canonical inventory comes from `scripts/gscapabilities` and its manifest,
not a new parser for backlog statuses. Two read-only lanes reviewed core
contracts and release/workflow evidence; the integration owner checked their
reported inconsistencies against current files. Effort labels are qualitative
relative estimates including integration/testing, not calendar promises.

Existing Awesome Goose/Goose Index findings are retained in
[the ecosystem review](ecosystem-integration-review.md). This task does not
need a new implementation library: reuse the compiler, documentation generator,
test runner and package manifests. The proposed work changes no dependency,
memory model, language surface or supported wire/state ABI.

The review does not assert full Solid2 conformance, comprehensive safety/security
audits, a full fresh test-suite run, broad OS/browser support, clean-machine
dependency provisioning, a newly packaged SDK or public production readiness.
B355 remains in progress until the proposed cut line and ordering are agreed.
