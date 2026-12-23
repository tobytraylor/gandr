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
