# Full-stack release plan

Status reviewed December 17, 2026. Tracked by B081.

## Release sequence

| Milestone | Scope |
| --- | --- |
| **0.1 Core Language** | Language, compiler, LSP, values, reactivity, ownership and async semantics. |
| **0.2 Framework and Developer Workflow** | Routing, rendering/SSG, HTTP/deployment, build/install/reload, content and documentation tooling. |
| **0.3 Batteries Included / Extensions** | ORM, authentication, i18n, UI/search, package integration, optional scaffolds and website polish. |
| **0.4 Benchmarks and Optimization** | Browser/backend/full-stack comparisons, build/runtime measurements, Wasm delivery and optimization. |
| **1.0 Stabilizing** | Reliability, security, memory/conformance audits, compatibility, platform support, accessibility and final integration. |

The first Git commit/push is an unversioned source-readiness checkpoint, not a
release milestone. Publish the current working and partial prototype after
checking source hygiene, licenses, setup instructions, formatting and honest
capability claims. [Source provenance](source-provenance.md) and the pre-push
review record those checks; no Git operation is authorized by this plan.

B315/B316 track the source audit and final first-party formatting. B319–B321's
website boundary, named core/extension layout and documentation alignment are
implemented. B324's local Linux one-line installer, side-by-side SDKs, exact
project selection and explicit updates are implemented; public release hosting
and broader platforms remain separate work. Do not expand the initial source
snapshot into completion of every partially implemented feature.

**Proposals** holds unversioned designs such as B261 async-parameter function
specialization, alternative templates/string representations, shared Wasm,
output caching, a browser playground and a fluent builder. These are not release
commitments. **Later / research** retains deferred measurements, upstream work
and post-launch community reviews. Completed records remain in the filesystem
backlog; the public roadmap lists pending features. Material implemented
functionality belongs on Features.

B328's bounded resident page compilation and B333's persistent development host
are implemented. Broader compiler cache/threading/build-cost work is queued in
0.4 under B335–B341; website prerequisite coordination remains a separate B045
increment. The persistent ToDo backend remains
in1.0 by explicit decision; browser persistence suffices for the initial sample.

## Roadmap authority

[The public roadmap](../../website/routes/roadmap.gsx) groups pending work by
milestone, category and stable B ID with short descriptions. Placement lives in
[roadmap_catalog.goose](../../website/roadmap/roadmap_catalog.goose); status and
evidence remain canonical in [burndown.md](burndown.md). All existing pending
items have a home. Future unmapped work remains visible under Not yet scheduled
until grouped. Placement is not implementation authorization or a promise of
dates. Benchmarks still require the agreed quiet-machine and provenance gates.

Pending items have authored proposal files under [docs/roadmap](../roadmap/README.md)
and individual public `/roadmap/Bnnn` pages. They describe remaining work,
proposed syntax and acceptance checks. The retired R01–R24 checklist is retained
only as a [filesystem archive](archive/roadmap-details-retired.gsx);
`/roadmap/details` is no longer a route. Wider framework criteria remain
separate from the initial source snapshot. Bounded increments do not close
broader release criteria.

## Integration and stabilization criteria

1. Supported applications can be installed, created, tested and built through documented commands.
2. Source-level functions/components cover supported shared types, async work, boundaries and server calls without handwritten producer frames.
3. Reference applications validate create/edit, navigation and data workflows against their declared profiles.
4. Rendering and activation consistently reject mismatched or stale artifacts.
5. Lifecycle, cancellation, input validation and server-only boundaries are defined and tested.
6. Platform/API limits, compatibility and upgrade policy are explicit; performance and agent-authoring claims use evidence.

These are wider integration criteria across0.1–1.0. They do not turn partially
complete language or extension work into an initial-publication blocker.

## December25 priority-review direction

Before the next discretionary implementation pickup, return to **B355 —
LLM-first release value and Blood ideas review**. Toby's priority is getting a
release out while maximizing value for LLM development: precise guidance and
diagnostics, fast trustworthy feedback, stronger type/contract safety and fewer
repair cycles. Compare the remaining backlog by benefit, total effort, risk and
release necessity rather than continuing numerical B-order or accumulating
small capability extensions indefinitely.

The [ranked review document](llm-first-release-review.md) parks the Blood ideas
and defines the requested triage. Its rankings are provisional review order,
not adoption or permission to implement. The review must propose a short queue,
a concrete 0.1 finish line and what can wait. Existing milestones and explicit
deferrals remain in force until a review decision changes them; this does not
approve a broad benchmark study or a toolchain/type-system migration.

Toby's subsequent December25 request to resume development selected one
bounded B084 feedback repair: existing R001/R002 diagnostics now retain exact
authored CLI/editor locations and executable repairs. This is qualified by
`npm test -- --reactive-diagnostics-only`; it does not change the milestone
scope, adopt any comparison-language feature or complete the wider B355 review.
The review document also retains the requested Goose/Blood/Mojo/Rust memory
comparison. Further discretionary work should use concrete value/cost evidence,
not automatically resume B-number order.

The authorized B001/B084 [authoring-guidance audit](authoring-guidance-audit.md)
then corrected selected stale type/profile/tooling summaries against existing
native/Wasm/editor evidence. Its remaining candidates are ranked rather than
automatically adopted. Next proposed work is the B355 0.1 cut-line review,
so further implementation follows release value rather than optional breadth.

The subsequent [B355 cut-line review](core-0.1-release-review.md) is now ready
for scope/version/support decisions. It inventories all 116 pending records
using the canonical Goose generator and recommends a finite qualification and
relocatable-SDK queue. The fresh release-core battery passed against unchanged
source inputs. No milestone is moved, partial parent closed, platform support
assumed or release authorized by that result. Candidate packaging, the declared
support contract and final publication review remain separate gates.

Toby then authorized B082/B085 candidate qualification. The
[private content-derived SDK candidate](core-0.1-sdk-candidate.md) passes exact
installation and relocation, selected native/Wasm/editor/browser workflows and
artifact-identity guards. It changes no installed default or release channel.
Next proposed work is final local compatibility/known-limits/version metadata;
this does not turn that development candidate into an approved public release.

The [proposed release contents](core-0.1-release-contents.md) now distinguish
the actual SDK payload, accompanying archive/checksum/installer metadata and
separate website/source work. [CHANGELOG.md — Unreleased](../../CHANGELOG.md#unreleased)
is the consolidated canonical note draft; the published beta.1 entry is
preserved. A generated local copy is bound to the current candidate for review,
with no final version/channel or publication implied.

## Next discussion

Selected December 10: ToDo is the first reference project, with browser persistence initially and a backend extension later. The browser-persisted sample now includes its real project configuration, shared sources, build/run instructions, tests and an executing application tab. Durable ToDo backend integration remains pending for1.0; browser persistence is the initial source-snapshot reference-app scope. The filesystem-site sample also demonstrates GSX/Markdown routes, matching layouts and static export. A small issue tracker and richer full-stack sample workflows remain proposals under B113.

The [typed server-function bridge](server-functions.md) connects async components to direct native calls and generated browser RPC, including bounded owned string and flat-record inputs/results ([result contract](async-values.md)). SQLite reads and trusted request context have bounded integrations. Generic application work expands mutation and type/auth/context contracts; it must not pull persistent ToDo backend work into the initial milestone. Review the existing async decisions in [par-design-discussion.md](par-design-discussion.md), [server-architecture.md](server-architecture.md) and [design-and-plan.md](design-and-plan.md). Record new decisions there as needed; the roadmap does not supersede those contracts.

Open release questions:

- Which OS/CPU/browser combination is supported by the initial milestone? Existing Linux x64 and Chromium/Firefox evidence does not establish broader support.
- How should the optional SQLite ORM and native session foundations connect to durable application storage and the chosen login provider? Existing bounded packages do not establish production persistence or authentication readiness.
- How much progressive streaming must the preview support? Consistent SSR/client activation is required by the proposal; full streaming remains a separate gate until its scope is agreed.
- What minimum installable distribution and developer commands suffice? Rich HMR and a full semantic language server are not automatic initial-milestone prerequisites.

## Scope kept separate

### Release-stage performance review agreed December 15

Schedule B246 (async frame/temporary/copy review) and B247 (focused native
backend audit) while preparing the release version, after representative
functionality exists. B237's right-sized frame layouts are the baseline, not
proof that temporary initialization, payload copying or output assembly is
already optimal. Review actual generated Goose/C and representative application
profiles, preserve ownership/cancellation/stale-result contracts, and measure
execution, memory, build and code-size effects of justified Gandr changes.
These are queued release-stage optimization work, not new blanket performance
gates or authorization to start benchmarking now.

The project explicitly defers the debug/release configuration comparison (B248),
GCC/Clang evaluation (B249), broader bounds-check/loop-optimization investigation
(B250) and profile-guided optimization (B251) to the end of the optimization
queue. The release-stage audit must not pull those experiments forward. For
deferred investigations, first determine whether any change belongs in Gandr,
upstream Goose or the C toolchain; do not assume Gandr should implement compiler
optimization machinery. PGO remains optional long-term release work, with fast
development builds preserved. See [the durable backlog](burndown.md).

Shared retrieval/output caching, shared Wasm modules and island splitting, UTF-16 as the primary string representation, and alternative Svelte-style templates remain deferred investigations. Their backlog items are preserved. They are not automatically preview blockers, nor authorized implementations.

The current [optimization roadmap](../../website/routes/optimizations.gsx) and immutable benchmark evidence remain separate from release readiness. Table performance cannot establish whole-application performance, safety or full framework coverage. Keep build-time and LLM-authoring comparisons on the backlog and publish their limitations when measured.

No release date, completion percentage or blanket performance guarantee is assigned. Close gates using reproducible application evidence and update the canonical public checklist when that evidence changes.

## Requested deployment families, December 10

The project requires Cloudflare Workers, server-side Wasm with a specified host ABI/runtime, and native executable profiles, following the environment-aware architecture used by Solid/Vite. [Deployment design](deployment-environments.md) and B027 record capability boundaries, development/runtime fidelity, per-profile builds and packaging. R21 publishes this planned scope. Actual Vite integration, portable Wasm ABI and rollout order remain open; this records initial target families without treating adapters as working or silently requiring all three for the first preview. Vercel is a reference, not an initial commitment.


December17 pre-push refinement — B329: extract current benchmark execution
mechanics to a separate workspace before initial source publication. Keep results,
provenance and website presentation in Gandr. This is source-layout cleanup, not
permission to run timings, discard historical evidence or create hosted forks.
Local Git clones and branches can hold the adaptations before any hosted fork.

## December26 development batch

The three-hour development window produced additional bounded typing, async
control-flow, diagnostic, static-fallback and SDK/workflow improvements, recorded
under [Unreleased](../../CHANGELOG.md#unreleased). That window ended with candidate
`0.1.0-dev.e7a21edcadb9` at `build/dec26-three-hour/sdk-review`. Exact manifest,
204 matching authored framework files,7 embedded guide cards and the corrected
selected-entry plan pass. The preceding candidate `0.1.0-dev.29436593cce7`
supplies the copied Learn app's actual Chromium/Firefox proof; the final package
changes only plan inspection, with the compiler/host/assets unchanged. The final
archive also passes isolated managed installation, project selection through JSON
flags, nominal feedback, plan and native/O2 build without consumer Python/Node. An earlier local
candidate exposed a real missing ref-asset handoff; the repaired native CLI and
matched binding assets have separate exact HTTP/cache/browser evidence.

`build/dec26-three-hour/qualification.json` indexes focused evidence and its
version boundaries. This development batch did not rerun the complete suite,
replace installed SDK defaults, publish website downloads or refresh main5575.
Two changed source views were refreshed privately; selected Learn batches remain
partial and cannot replace the complete download inventory. Release policy,
version/channel approval and broader readiness remain the existing review work.

Subsequent December26 source-only B084 follow-ups improve direct-member-write
feedback and prop/context value-call locations. Their focused proofs are under
`build/dec26-b084-member-writes/` and `build/dec26-b084-value-call-locations/`.
They do not rewrite the frozen SDK above; subsequent batched delivery is
recorded below.

## December26 feedback SDK batch

Current local feedback candidate: `0.1.0-dev.b0d16c06de37` in
`build/dec26-feedback-batch/sdk`. It packages the completed source repairs plus
record-initializer and typed-expression feedback as one batch. Exact archive/
manifest installation, installed project-root JSON diagnostics and matched
compiler/guide identity pass in an isolated home without consumer Python/Node.
The focused source tests and imported-enum record native/O2 regression pass.
`build/dec26-feedback-batch/qualification.json` is the per-artifact evidence index.

Earlier candidates and their browser/platform/readiness proofs remain separate.
No global SDK/default, website download, listener, release channel or remote
publication is changed. Broader release-policy decisions and full qualification
retain their existing gates.

### December26 authoring/language delivery

The next private packaged candidate is `0.1.0-dev.b42fc1f44a2f`, under
`build/dec26-delivery-and-test-review/`. It includes the source increments after
the prior feedback SDK, including draft/index diagnostics and integer `*=`.
Exact archive/manifest installation and a focused public project-root workflow
pass without consumer Python/Node; native and Wasm build outputs are retained.
The test review removes proven preparation/build duplication while preserving
separate checks; see [test-scope review](test-scope-review.md). This is a private
candidate, with no global default, website publication or new full-suite claim.
