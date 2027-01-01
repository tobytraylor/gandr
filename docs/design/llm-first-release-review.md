# LLM-first release value review and Blood ideas

Recorded December25, 2026, at Toby's request. Review item: [B355](../roadmap/B355.md).

**Original December25 status: parked for a future planning review. Nothing from
Blood is adopted or approved for implementation.** The rankings below are a proposed discussion
order, not a work queue, a new release commitment or permission to change the
toolchain. Research has not established performance or agent-productivity gains.

**December26 update:** Toby subsequently gave a separate implementation request
for compiler-embedded guide cards. That bounded B001/B084 feature is now
implemented, with sources under `docs/guide/`. This is an explicit exception to
the original parked status for the documentation-card idea. The remaining
ranked research and memory-model proposals stay parked for review.

## Direction for the review

The highest discretionary priority is helping LLMs develop correct Gandr code:
understand the supported surface, get fast and precise feedback, use stronger
type/contract checks, and repair failures with fewer attempts. Evaluate all of
that against effort, risk and getting **0.1 Core Language released**. An
interesting language feature is not automatically useful enough to delay release.

Start with existing functionality and evidence. Filling a small diagnostic or
workflow gap may have better return than another broad syntax/type-system
extension. A large partial backlog item is not automatically an unfinished 0.1
release requirement. Release-blocking correctness/safety failures still take
precedence over discretionary improvements.

## Ranked Blood-related review topics

Rank is provisional review order. Existing B-numbers identify ownership and
avoid creating a separate implementation item for every idea. Effort and value
are qualitative hypotheses to validate, not measured scores.

| Rank | Topic to review | LLM, feedback and safety value | Effort/risk to examine; existing scope |
| --- | --- | --- | --- |
| 1 | Version/profile-matched offline guidance, actionable structured diagnostics and compiler-backed introspection | Give an LLM the actual supported syntax, expected types, source locations, repair guidance, definitions/callers and generated-code context without guessing from stale documentation. | Prefer closing gaps in the existing guides, JSON diagnostics and compiler AST/LSP over adding another documentation/parser system. B001/B084/B308/B312; evaluate authoring impact under B033. |
| 2 | Finer-grained incremental checks/builds and affected-test selection | Shorten the edit/check/repair loop and explain what needs to rerun. Distinguish changed bodies from changed interfaces without hiding runtime effects. | High recurring potential value; semantic dependency discovery can be substantial upstream work. Start the review with existing stage/page caches and measured repeated work. B045/B032/B335–B338/B340/B341. |
| 3 | Compiler-checked capability/purity information and typed failures | Help an LLM know which helpers are legal in pure, browser, server and async contexts; catch unsupported operations and unhandled failures earlier. | Review internal summaries and the current boundary checks before considering public `needs`/`fails` syntax or an effect system. Unknown effects must remain conservative. B004/B052/B084/B099/B016/B349. |
| 4 | Deterministic test capabilities, generated properties/models, shrinking and exact replay | Give the LLM a small reproducible failing case instead of a timing-sensitive log; test task cancellation, generations, transactional writes and native/Wasm agreement. | Reuse existing task/clock adapters and assess Goose libraries before inventing another runner/shrinker. Distinguish bounded/sampled coverage from proof. B003/B007/B051/B001/B033. |
| 5 | Validated domain/refinement-like values and shared boundary validation | Make invalid ports, query values, enum tags and bounded text harder to construct; report constant/type mistakes early and retain checked dynamic conversion. | Compare nominal types, structs/enums and generated validators first. General predicates/new type syntax could be costly and must not be assumed necessary for 0.1. B009/B084/B348/B349. |
| 6 | Cache accounting, size budgets, safe pruning and reusable artifacts | Keep agents able to build and run other work without disk exhaustion or repeated expensive rebuilds; make ownership and cleanup understandable. | Review active-runtime/rollback/evidence protection and total retained size, not just a cache-directory move. Existing immutable results remain protected. B045/B339/B082. |
| 7 | Type-driven generation and one canonical schema for codecs, bindings, CLI/help and documentation | Reduce duplicate declarations and manual boilerplate that an LLM can get wrong; keep generated APIs and checks consistent. | Gandr already generates routes/codecs/queries/bindings. Identify actual duplication before proposing a general derive/macro VM. B001/B016/B082/B099/B348/B349. |

## Overlapping foundations and low-priority alternatives

Keep these in the review record without treating them as new release work:

- **Structured concurrency:** compare useful semantics with B003/B007; we
  already have scope ownership and cancellation. A replacement scheduler is not
  justified just because Blood has one.
- **Lifetime-free memory safety:** aligned with the authoring goal, but Blood's
  ownership checker is not a drop-in replacement for Goose's memory model.
  Its own pre-alpha caveats matter. Review concrete unmet needs before upstream
  compiler work; no memory-model migration is proposed.
- **General macro execution, native UI and a replacement standard library:**
  high cost and scope expansion relative to finishing the current release.
  Retain as comparison context, not required adoption or a new implementation.

## Remaining-backlog value review

This is a future review deliverable, not a claim that all pending work has
already been ranked. B355 covers the whole remaining backlog, with the Blood
ideas above serving as inputs rather than automatic winners.

1. **Define the release finish line.** Confirm the supported 0.1 profiles and
   concrete remaining acceptance gates. Separate reproducible correctness or
   safety blockers from optional breadth, broader Solid compatibility,
   optimization/research and additional proof of already-qualified behavior.
2. **Inventory pending work by stable ID.** For each remaining slice, identify
   its current evidence, exact gap, dependencies, overlap and bounded completion
   test. Preserve completed history, explicit deferrals and milestone decisions.
3. **Assess value in this order:** LLM authoring success; time to trustworthy
   feedback; type/contract safety and repair quality; contribution to shipping
   the supported release. Include human-developer benefits and disk/resource
   availability, but do not substitute benchmark novelty for release value.
4. **Assess total cost and confidence.** Include implementation, integration,
   native/Wasm/browser qualification, documentation/packaging and future
   maintenance. Record uncertainty, upstream dependencies and architecture
   risk; prefer bounded high-confidence changes when benefits are comparable.
5. **Give every candidate a disposition:** required for 0.1; optional high-value
   work before 0.1; after release; already covered/duplicate; or needs a decision
   or more evidence. A large parent can have a small necessary slice while the
   broader feature remains later.
6. **Produce a short ordered queue and release cut line for Toby to review.**
   Each selected item needs a concrete user/agent problem, expected benefit,
   bounded scope, acceptance checks, effort/risk estimate and stopping rule.
   Numerical B-order alone must not determine pickup. New attractive ideas must
   not silently move the release finish line.

The review should use a few representative authoring/repair traces and existing
build/test timings where available. A broad B033 framework comparison or new
benchmark campaign is not a prerequisite for every prioritization decision.
Do not invent speedup or productivity percentages. Capability lists, compiler
claims and a long test count are not substitutes for actual release value.

**Completion of B355 means a reviewed plan, not adoption of the listed features.**
Changes to implementation order, milestone placement or language surface need
an explicit decision after the review. Do not automatically resume the former
B-number pickup order or promote the previously suggested B012 task before
this planning review.

## Memory-management comparison: Goose, Blood, Mojo and Rust

Added December25 at Toby's request. This is documentation research for B355,
not an implementation, performance measurement or migration recommendation.
Goose was checked against the installed v2026.6 reference; Blood against the
release material recorded below and current guide; Mojo against the current official
ownership/origin manual; Rust against its official book and reference.

| Question | Goose | Blood | Modular Mojo | Rust |
| --- | --- | --- | --- | --- |
| Ordinary storage model | Fixed values in registers/call stack; dynamic values in compiler-assigned data stacks. | Individually owned values, including heap buffers, with checked borrowed views. | Owned values and references; types supply allocation and lifecycle behavior. | Owned values, with containers such as `Box`, `Vec` and `String` managing heap allocations. |
| Reclamation | Bulk reset when the owning scope ends; no per-value destructor machinery. | Ordinary owned values are freed after last use; linear resources require explicit consumption/release. | Compiler inserts destruction after last use and extends lifetimes through references. | Owned locals normally drop at their drop scopes, or through explicit `drop`/replacement. Moving transfers the destruction obligation. A borrow ending at last use does not itself drop the owner. |
| Borrow/lifetime rules | Compiler checks roots, stores, writability and invalidation; no data-stack annotation syntax. | Read borrowing by default, explicit `mut`/`move`; inferred origins and optional source bounds on returned views. | Origins are usually inferred; reference APIs and borrowed-view types can expose origin parameters. | `&T`/`&mut T`, inferred nonlexical borrow lifetimes, and explicit lifetime relationships where elision cannot express an API contract. |
| Copying/sharing | Explicit value/bulk copying and owner-controlled pools/handles. | `.clone()` duplicates ordinary owned buffers; explicit shared facilities exist. | Many types require explicit copying; implicitly copyable types exist and current `String` uses copy-on-write. | `Copy` types copy implicitly; other ordinary values move by default or explicitly clone. `Rc`/`Arc` opt into shared reference-counted ownership. |
| Important cost/constraint | Cheap bulk allocation/reclamation and stable grow-only element addresses; storage can remain until the enclosing owner ends. | Flexible owner transfers, with borrow/move constraints and explicit resource protocols. | Flexible type lifecycles, with additional origin/copy/transfer concepts in advanced APIs. | Flexible ownership and mature explicit lifetime/resource patterns; complex borrowing APIs can require substantial type/lifetime reasoning. |

Sources: [Goose storage](https://github.com/aardappel/goose/blob/master/docs/reference.md#4-where-values-live)
and [pools](https://github.com/aardappel/goose/blob/master/docs/reference.md#14-reusable-pools);
[Blood ownership](https://github.com/anomalyco/blood/blob/dev/docs/guide/ownership.md)
and [last-use reclamation](https://github.com/anomalyco/blood/blob/dev/docs/guide/bytes.md);
[Mojo ownership](https://mojolang.org/docs/manual/values/) and
[origins](https://mojolang.org/docs/manual/values/lifetimes/);
[Rust ownership](https://doc.rust-lang.org/book/ch04-01-what-is-ownership.html),
[borrowing](https://doc.rust-lang.org/book/ch04-02-references-and-borrowing.html),
[lifetime elision/annotations](https://doc.rust-lang.org/book/ch10-03-lifetime-syntax.html),
[drop scopes](https://doc.rust-lang.org/reference/destructors.html#drop-scopes),
[Rc](https://doc.rust-lang.org/book/ch15-04-rc.html) and
[Arc](https://doc.rust-lang.org/std/sync/struct.Arc.html).

All four can manage ordinary native data without a tracing garbage collector.
That does not mean no allocation, no reference counting in any library, or no
unsafe boundary. Goose's address-space reservation is not equivalent to
physical memory committed. Scope reclamation and pool reuse do not imply
returning pages to the OS; Wasm memory can retain its high-water allocation.
Pool generations remain necessary for logical stale-handle rejection even when
the underlying typed storage is memory-safe. Goose data stacks are also
distinct from Gandr's component/output runtime scopes.

Blood's [security policy](https://github.com/anomalyco/blood/blob/dev/.github/SECURITY.md)
acknowledges ownership-checker gaps in its early pre-alpha implementation.
Mojo and Rust expose unsafe operations/foreign interfaces whose contracts must
be upheld by their implementers; static checking is not a blanket guarantee
about arbitrary native code. No safety audit was performed here.

For LLM authoring, the working hypothesis is that Goose reduces bookkeeping
within its supported storage patterns, Blood offers a compact explicit
ownership vocabulary, Mojo exposes more lifecycle/origin choices in advanced
APIs, and Rust requires visible ownership/borrowing decisions despite extensive
inference. These are qualitative hypotheses, not a productivity ranking.
Compare actual compile/repair traces, documentation, diagnostic quality,
feedback latency and resource behavior before drawing a conclusion. No
memory-model change is proposed for the current release.

## December25 bounded pickup after the review request

Toby subsequently authorized further development. The first selected slice is
**B084: source locations for R001 getter-call and R002 tracked-let repairs**.
Baseline repros produced the correct stable code/help but null locations for
both. The bounded correction now passes
`npm test -- --reactive-diagnostics-only`: included sources, CRLF/non-BMP
coordinates, CLI/editor parity, executable native repairs and preservation of
previous generated output. Neighboring diagnostic and roadmap checks pass too;
compact evidence is under `build/dec25-release/B084-reactive-locations/`.
The implementation reuses AST source snapshots and `error_node`, with no
language, memory-model or ABI extension. Stop at this qualified slice. This
section does not complete B355 or declare all remaining work ranked.

Toby subsequently authorized **B001/B084: version/profile-specific authoring
guidance gap inventory**. The [completed bounded audit](authoring-guidance-audit.md)
repairs misleading mutation/argument-limit and compiler/editor summaries using
existing native/Wasm/editor checks, and ranks remaining documentation/feedback
gaps. B355's concrete 0.1 release cut-line review is now available as a
[review-ready proposal](core-0.1-release-review.md), with a canonical pending-ID
inventory and fresh selected release-core evidence. Scope/version/support
agreement and candidate packaging remain outstanding.
B045 incrementality requires a concrete repeated-work measurement first; memory
models, new syntax and broader capability expansion remain parked. This is a
short provisional queue under the new authorization, with no milestone changes
or added release gate.

## Blood release research


Requested comparison with Anomaly's newly released
[Blood](https://github.com/anomalyco/blood), the OpenCode team's language, rather
than the unrelated jkindrix research compiler with the same name. The latest
release checked was [v0.0.23](https://github.com/anomalyco/blood/releases/tag/v0.0.23),
published December25, at release commit
`f3fc22cb0beab5bef698feaf274a7d472deb61af`. This is a source/documentation review,
not a compiler trial, benchmark or adoption decision. Blood is MIT licensed,
targets native/Wasm, and its own security policy documents ownership-checker
gaps. No compiler, dependency or source implementation was installed/imported.

## Feature evidence and compatibility notes

| Blood idea and evidence | Candidate adaptation to review; no adoption |
| --- | --- |
| [Semantic incremental checks](https://blood-lang.org/#incremental-compilation) distinguish body edits from signature changes; affected tests rerun. Release source has query reuse/coverage checks in [verdict.blood](https://github.com/anomalyco/blood/blob/f3fc22cb0beab5bef698feaf274a7d472deb61af/compiler/query/cache/verdict.blood) and dependency change traversal in [dirty.blood](https://github.com/anomalyco/blood/blob/f3fc22cb0beab5bef698feaf274a7d472deb61af/compiler/query/reach/dirty.blood). | Extend **B045/B032** beyond our existing verified stage/page caches: preserve separate interface/body dependency identities and explain affected work. Unchanged caller type checks may be reused, but body-dependent code generation, inlining, runtime tests and linking still invalidate. Unknown dependencies retain a conservative rebuild. Goose frontend incrementality requires upstream work; GSX dependency manifests and orchestration are first-party opportunities. |
| [Testing and verification](https://github.com/anomalyco/blood/blob/f3fc22cb0beab5bef698feaf274a7d472deb61af/docs/guide/testing.md) offers seeded inputs, replay, shrinking, differential testing and finite models. [The model API](https://github.com/anomalyco/blood/blob/f3fc22cb0beab5bef698feaf274a7d472deb61af/pkg/verify/model.blood) keeps failure identities and distinct proof/evidence outcomes. | Extend **B003/B007/B051** validation with generated task/owner/refresh traces and an independent small reference model. Shrink failing traces and replay them through native and Wasm. Start with completion/cancel/deadline/retire/reuse interleavings. Preserve the distinction between exhaustive finite coverage, bounded exploration, sampled success and inconclusive results; a model is not a universal runtime proof. Keep real browser/HTTP and sanitizer checks. |
| [Offline guide cards](https://github.com/anomalyco/blood/blob/f3fc22cb0beab5bef698feaf274a7d472deb61af/docs/guide/README.md) are embedded in the executable and their examples compile in CI. Compiler workflow documents definition lookup, callers and expanded code inspection. | Extend **B001/B084/B312** from our existing shipped diagnostic guides and compiler-owned editor queries: concise version/profile-specific syntax cards and accessible definitions/callers/generated-code explanations. Reuse compiler AST/metadata and source-backed documentation; do not create another parser or parallel rule catalog. Reduced agent repair cost remains a **B033** hypothesis to measure. |
| [Cache workflow](https://github.com/anomalyco/blood/blob/f3fc22cb0beab5bef698feaf274a7d472deb61af/docs/compiler-workflow.md#the-cache) documents shared compiled objects, a configurable default 10 GiB object-cache limit and explicit prune/dry-run controls. Per-checkout stores are not automatically trimmed in this release. | Add size accounting, deduplication where identity permits, and explicit bounded pruning under **B045**. Pin serving runtimes, rollback snapshots, in-flight builds and required evidence; preserve immutable `results/`. Do not copy Blood's cache-location policy blindly or assume deleting a worktree frees external stores. This is a proposal, not permission to remove current builds. |
| [Service/error declarations](https://github.com/anomalyco/blood/blob/f3fc22cb0beab5bef698feaf274a7d472deb61af/docs/guide/effects.md) use `needs`/`fails` and replaceable `provide` layers; tests can substitute clocks/filesystems/scheduling. | Extend our existing task/host adapters with reusable deterministic capability providers. Consider conservative transitive capability/purity summaries at compiler import/server/browser boundaries under **B004/B084/B099**, and typed recoverable failures under **B052/B016**. Prefer internal metadata before adding public syntax. These capability effects are distinct from Gandr's reactive `effect` blocks, and service wiring is not an OS sandbox. |
| [Checked domain types](https://github.com/anomalyco/blood/blob/f3fc22cb0beab5bef698feaf274a7d472deb61af/docs/guide/language.md) include predicate-constrained aliases and checked conversion. Its security policy explicitly distinguishes runtime contracts from proofs. | Review bounded validated domain values under **B009/B084**: ports, query limits and bounded UTF-8 are concrete examples. Share checks across literals, dynamic construction, RPC decoding and state restoration. Do not add arbitrary predicates, a theorem prover or copied type syntax as part of this review. |

Semantic cache reuse must remain separate from authored-source provenance.
Whitespace/body edits can change diagnostic locations and displayed examples even
when a type interface is unchanged. Test-result reuse needs complete identities
for compiler/toolchain, target/profile, transitive code, providers, fixtures,
host JS/IDL/assets and relevant environment. Opaque I/O or incomplete dependency
knowledge must not turn into a cached pass. Retain fresh integration/release gates.
Blood's reported check latency and comparison numbers were not reproduced here
and are not Gandr performance evidence.

Structured concurrency and compile-time schema generation are useful confirmation
of existing choices, not new foundations to import: Gandr already has B003/B007
ownership and generators for codecs, routes, queries and bindings. Keep those
canonical paths. A new Blood-style general macro VM, replacement borrow checker,
native UI stack or standard-library migration is not recommended for 0.1.
Blood's lifetime-free authoring goal overlaps Goose's goals, but its ownership
implementation is not a compatible replacement for Goose's memory semantics.

## Existing Goose alternatives: research only

Both [Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://safdafang.github.io/goose-index/) were consulted. Promising
projects' source/API/build requirements were inspected rather than treating the
index's platform/build labels as qualification:

- **[goose-fuzz](https://github.com/rekanalar/goose-fuzz)** at
  `21e5b404984d24f276436e3214ec0b8a0b264a2b`: MIT; `fuzz::run`, replay and
  same-site shrinking use a worker entry (`thread_fn`), with C-backed isolation
  and coverage. Its README qualifies Goose v2026.3/v2026.4 on native platforms,
  not Gandr's v2026.6/Wasm pair. **Evaluate adaptation first** for contributor
  fuzzing, then replay saved inputs through our existing native/Wasm harnesses.
  Do not introduce the native worker runtime into browser delivery.
- **[saul.goose](https://github.com/rx-bob/saul.goose)** at
  `5575064a977e1d6bfdea47a9defb13cfc47e4b9a`: actual APIs include generated
  service bindings and `saul::verify_project`, with finite exploration and
  restricted symbolic verification. Its documented qualified environment is
  Goose v2026.6 on macOS arm64 with Zig, CBMC, Z3 and native bridge sources;
  broader qualification also needs Java tooling. No license was identified in
  the inspected root inventory/API metadata. **Research candidate only** pending
  license clarification and Linux/pin qualification, not a new consumer dependency.
- **[Incremental](https://github.com/frontal-labs/incremental)** at
  `5a452fbf8f6d76bec0695c4b19cbb2da01680c6f`: Apache-2.0 license file; its Goose
  core records reads/listings/probes/writes and computes invalidated tasks with
  reasons. The full workspace also uses Node/pnpm, Python and optional Rust;
  compiler-pin/native/Wasm compatibility with Gandr was not tested. **Compare
  the core/protocol as a B045 candidate**, preserving our cache output checks,
  failure retention and generation fences. It does not itself provide a GSX
  symbol/type-interface dependency graph.
- **[goose-check](https://github.com/carabistouflette/goose-check)** is an
  Apache-2.0 command-fixture checker, not a property/model engine. Its actual
  interface checks stdin/stdout/stderr/exit with limits and deadlines; its
  documented host requirements include Linux pidfds/openat2 and its own pinned
  compiler/tool setup. It is a potential contributor CLI-regression utility,
  not a reason to replace the canonical runtime or all existing test orchestration.

All candidates are parked for B355. The ranked review topics above supersede
the original informal recommendation order. No package, language syntax,
implementation, new release gate or migration is approved by this document.

December26 focused follow-up: Toby specifically requested defining a compiler-
embedded documentation card system after inspecting Blood's guide index. The
[B084 proposal](compiler-guide-cards.md) now records the binary-alone/offline
contract, ranked first cards, shared documentation authority, checked examples
and compiler-versus-SDK identity. That definition is authorized; implementation,
the other parked ideas and any additional 0.1 release gate remain unapproved.
Toby subsequently approved this specific card implementation on December26;
the bounded seven-card result and evidence are recorded under B084. The other
research candidates remain parked.

## December26 development observations for the next review

The user subsequently authorized the three-hour development window. Its
bounded changes and candidate-specific evidence are indexed in
`build/dec26-three-hour/qualification.json`; this does not adopt the parked
Blood proposals or complete the remaining-backlog review.

Three observed problems had direct authoring value: source tests missed an
SDK host's missing browser bindings; project JSON checks omitted native
configuration failure details; and aggregate test selection scheduled an
identical check twice. The batch repaired those concrete problems. Optional
annotations now reuse existing nominal types, while callback/prop/context
messages retain expected/received types and trusted locations. No measured
LLM productivity gain, build-speed ranking or general type-system claim is
inferred from these changes.

Proposed next review order, still requiring the normal pickup/scope decision:

| Order | Existing ID | Bounded next work and stopping rule |
| --- | --- | --- |
| 1 | B085/B082 | Review the current local SDK and matching example instructions as a consumer. Fix reproduced failures in advertised commands or delivery; stop when that selected journey passes rather than expanding a platform matrix. |
| 2 | B355/B031 | Agree the supported 0.1 cut line, version/channel, compatibility statement and remaining publication prerequisites using the current evidence. Decisions remain explicit; no release is published by this note. |
| 3 | B084/B312 | Pick the next demonstrated agent repair problem in an existing supported profile. Prefer a source/type/context correction that reuses compiler metadata; do not invent a second parser or blanket effect/type system. |
| 4 | B045/B335 | Inspect a repeatedly observed build/check delay before changing invalidation. Preserve exact cache validation; keep broad affected-test inference and unmeasured optimization out of the candidate by default. |

Local `new --from` works without adopting a Git-hosted scaffold descriptor.
Versioned remote discovery and transport policy remain a separate B085 decision.
Selected Learn preparation is a focused development aid, not permission to
replace the full download inventory. Reopen qualified behavior only for a
relevant change, failure or concrete concern; do not grow test counts or repeat
publication merely because another checklist exists.


## December26 — Swan agent tooling follow-up (review only)

The current Goose directories list [Swan](https://github.com/shetautnetjer/Swan)
and [goose-lsp](https://github.com/shetautnetjer/goose-lsp). Swan documents MCP
symbol/reference, diagnostics, test and guarded editing tools, backed by
SCIP/SQLite and external language servers. Its documented build uses native C
and indexing tools; the stated baseline is Linux x86-64. GitHub labels it MIT.
These are repository/README claims: source, license-file and submodule fetches
were unavailable through the web connector. Pinned Goose v2026.6 compatibility
and Gandr profile support remain unverified; no timing claims were adopted.

Ranked later review:

1. Agent access to Gandr's existing typed diagnostics and symbol/reference data.
2. Explicit freshness/version information after edits, reusing existing guards.
3. Symbol-impact links to focused tests, with honest coverage limits.
4. Guarded rename/rewrite plans after native semantic support exists.
5. An optional thin agent transport over Gandr metadata, if warranted.

**Defer adoption.** First inspect pinned source/APIs and licenses. Do not import
Swan's indexer stack or replace compiler-owned GSX analysis. No dependency,
installation or implementation was added by this review.

## December29 — agent ease-of-use discussion inputs from Blood

Toby requested parking this comparison for a **later agent ease-of-use
conversation**, while current development continues. These are user-supplied
claims and possible influences to verify against Blood's actual versioned source;
this note does not establish that the features, syntax or attributed origins are
implemented as described. The author attribution supplied was Kit Langton,
formerly active in the Scala ecosystem; verify attribution if it matters to a
published comparison. No implementation, language migration or release gate is
authorized by recording these ideas.

Use this provisional discussion order, subordinate to the existing ranked review
above. LLM authoring success, quick trustworthy feedback, type safety and low
implementation/maintenance cost remain the priorities.

| Discussion order | Supplied comparison claim | What to evaluate for Goose/Gandr |
| --- | --- | --- |
| 1 | Scala / Effect-TS / Koka: algebraic capability and failure declarations using `needs { std.sys.Fs }`, `fails`, and replaceable `provide { ... }` boundaries, described as type-checked dependency injection and an alternative to explicit result plumbing or async coloring. | Can existing helper summaries, server/browser capability checks and deterministic host adapters expose dependencies and supported failures clearly to an agent? Compare better diagnostics and internal metadata with a new effect system; do not conflate these effects with reactive `effect` blocks or assume transparent suspension fits Goose. B004/B016/B052/B084/B099/B349. |
| 2 | TLA+ / Lean / Ada: predicate-constrained values such as `Month` restricted to `1..=12` with `where`, shrinking property tests, and built-in state-space model checking. | Start with literal diagnostics, nominal validated values and shared runtime/boundary validators. Then assess a small reproducible counterexample and shrinking/replay. Treat general refinement proofs, theorem proving and state-space exploration as separate, higher-cost research; ask about soundness, bounds, compile/check latency and actionable failure output. B001/B009/B033/B051/B084/B348/B349. |
| 3 | Zig / Hylo: call-site `mut`, `move` and read-only views instead of explicit lifetime annotations; Zig-style compile-time generation through `@derive` invoking ordinary language functions. | Compare which ownership/access conventions make Goose repair loops clearer without changing its storage model. Evaluate compile-time generation separately: one canonical schema and existing generators may provide the value without a new macro/runtime system. Record token/context cost, invalidation, reproducibility and diagnostics rather than assuming fewer annotations improve agent outcomes. B001/B033/B082/B084/B099/B349. |
| 4 | Go-inspired flat package paths with no import statements; non-prelude symbols use full paths such as `std.sys.Fs` to reduce ambiguity for agents. | Verify the actual Blood rule and distinguish the claimed inspiration from Go's own import mechanism. Compare unambiguous names, discoverability and easier edits against token verbosity, refactor support and Goose's existing package/alias rules. A compiler query or clearer import diagnostic may be a smaller repair than changing name resolution. B033/B084/B099/B312. |

For any candidate, bring one real agent authoring mistake or repair trace, the
smallest existing-system alternative, supported native/Wasm constraints, expected
feedback cost and an explicit keep/defer/reject decision. Do not start a broad
language port or benchmark/test campaign merely to prepare this conversation.

## January 1 — narrowing, replay and proofs

Blood's bounded numeric refinements already give `where` constraints a useful
role in ordinary code. A literal or a branch guard can establish the required
range. Unknown inputs can use `T.check(value)` to get an `Option`; `T(value)`
currently traps if the rule fails. A Blood issue documents a real missed proof
when an inferred literal's bounds are lost. That is the kind of failure an
agent needs explained with the required range, the known range and the point
where the fact was lost. [Current and proposed construction syntax](https://github.com/anomalyco/blood/blob/dev/docs/style.md)
· [Compiler narrowing example and limits](https://github.com/anomalyco/blood/issues/6736).

Three distinct mechanisms are worth evaluating. Blood's compiler verifier
proves selected guards such as bounds and overflow. Ordinary `requires` and
`ensures` have runtime enforcement, and general opt-in contract proving is an
open proposal. The `verify` library explores a supplied finite state model
with explicit bounded or inconclusive outcomes. Seeded properties shrink
failures and give an exact replay token; a trace can report the final events.
[Compiler verifier](https://github.com/anomalyco/blood/blob/dev/compiler/prove/README.md)
· [Contract proving proposal](https://github.com/anomalyco/blood/issues/1478)
· [Testing, replay and model checking](https://github.com/anomalyco/blood/blob/dev/docs/guide/testing.md).

Blood also makes dependency substitution ordinary authoring through capability
declarations and provides small offline cards, symbol queries, authored
diagnostic context and machine-readable check output. Gandr already has
code-linked cards, JSON diagnostics, editor symbol navigation and controlled
native/browser host adapters. Improving those paths can deliver much of the
debugging benefit through tools the project already ships.
[Blood guides](https://github.com/anomalyco/blood/blob/dev/docs/guide/README.md)
· [Blood tooling and diagnostic formats](https://github.com/anomalyco/blood/blob/dev/skills/blood/SKILL.md)
· [Diagnostic examples](https://github.com/anomalyco/blood/blob/dev/skills/blood/references/traps.md).

Proposed evaluation order:

1. Start with replayable failure traces from the keyed-row, scheduling or
   application tests. An agent should get the exact input or event sequence,
   a reproducible command and the failing invariant. Add shrinking after
   replay is reliable. Check that simplification preserves the failure.
2. Trial one numeric boundary, for example a request `pageSize` in `1..100`.
   Reuse Goose where its pinned toolchain exposes suitable facts. Focus on
   literals, checked construction and straightforward local guard narrowing.
   For unknown cases, give a source-located explanation and retain validation
   at external inputs. Reassignment, branch joins and suspension need explicit
   rules before facts can eliminate any runtime checks.
3. Check a small finite ownership model separately from ordinary `check`.
   A useful first invariant is that completing an old ticket after remove and
   reinsert can never change the current row. Replay the explored counterexample
   against the real native/Wasm fixtures. Keep the model bound visible so it
   does not become a claim about all application behavior.

Reviewed [Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://github.com/safdafang/goose-index). No listed integration was
identified for GSX flow narrowing or the application's native/Wasm ownership
trace. Prefer existing fixtures and the pinned compiler before adding machinery.
Upstream Goose has [its own proof and diagnostics design review](https://github.com/aardappel/goose/blob/master/docs/design/llm_frontier.md)
and [array-specific index types](https://aardappel.github.io/goose/docs/reference.html#15-index-types-and-checkfree-functions).
The pinned Goose v2026.6 accepted a guarded `u32 in items` conversion and a
`checkfree fn` reading that index. `--bce-lines` reported zero retained checks
at both sites. Removing the guard from a `checkfree` conversion produced an
authored error explaining the missing length fact. The native example also
checked the out-of-range branch. Evidence: `build/b355-narrowing-probe/`.
These are array bounds, a narrower contract than an arbitrary application
range such as `1..100`. Upstream's current docs also describe `--claims`, but
the pinned compiler rejects that option. Keep solver-backed proof syntax and
broad language changes for later discussion.

For an application-range control, a separate local probe used the existing
`query::i64_value` parser followed by `1 <= size && size <= 100`. Native and
executed optimized Wasm agree on the default, both endpoints, invalid syntax,
out-of-range values and duplicates. This already gives an input check in one
place. A refinement would additionally carry the validated range through
calls and explain where that guarantee is missing. Evidence:
`build/b355-narrowing-probe/page-size-native.log` and `page-size-wasm.log`.
