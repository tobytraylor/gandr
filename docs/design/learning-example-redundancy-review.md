# Learning example redundancy review — December27

B045 follow-up to [website build-cost review](website-example-cost-review.md).
This is an editorial/source comparison, not authorization to delete examples.
No examples, tests, routes, download projects or live previews were changed.
No builds, test suites or deployments were run for this review.

## Finding

The main redundancy is the presentation of successive compiler increments as
separate public examples. Most are not byte-identical programs. Their unique
edge cases belong in regression fixtures and repair guides, while learners often
need one clear progression with a few advanced sections.

The current catalog has 244 entries: 241 examples and three application samples.
Their primary source paths are all distinct. Comparing actual primary-file bytes
finds one identical pair: `counter` and `compiler-output`. The latter is the
explicitly retained compilation walkthrough; leave it unchanged. Distinct source
paths alone do not establish distinct teaching value.

The checked-in Learn association inventory maps 131 of these catalog entries
into 73 lesson pages. Eighty-six entries have neither a lesson association nor
a preview, but are still discoverable through the catalog. That is a signal to
review their presentation, not evidence that their source or tests are unused.
There are 119 preview URLs; this does not establish 119 interchangeable builds.

Inventory and structural screening of all entries are saved in
`build/example-content-review/inventory.json`. Detailed source comparison covered
the families below, including their lesson placement and current profile limits.
Screening similarity is not a semantic equivalence test: small build configs and
client/server boundary components can look almost identical while teaching
materially different contracts.

## Ranked consolidation candidates

Targets describe public presentation. They do not mean concatenating files with
conflicting `App` definitions, combining compiler profiles, removing test cases,
or creating a project directory containing several unrelated applications.

| Rank | Current material | Recommendation | Distinctions to retain |
| --- | --- | --- | --- |
| 1 | Full Goose introductions in `docs/learn/index.md` and `docs/learn/goose.md` | Keep the complete foundation lesson in Getting Started with Goose. Let Meet Gandr introduce the language and link there instead of repeating all three programs. By Example can retain a short orientation/link. | Values/functions, compile-time scope rejection and references during array growth are three useful topics. Preserve their canonical sources and verified output/error. Reusing the compact counter where it explains a new topic remains reasonable. |
| 2 | `text-inputs` and `textarea`, both embedded in the same text lesson | Use one controlled-text demonstration with both controls, multiline/Unicode text and reset/clear behavior. Fold the second full textarea block into that explanation. | `TextInputs.gsx` already binds an input and textarea to the same signal. `TextArea.gsx` adds multiline/Unicode initial/reset values, not another authoring model. Preserve those edge cases in its existing test. Two public apps are unnecessary. |
| 3 | `static-loading-fallback`, `static-loading-props`, `static-loading-children` | Present one static-fallback walkthrough: plain markup/component, literal props, then Children. Prefer a small primary example with advanced linked variants over showing the largest fixture first. | The props fixture demonstrates i64/bool/string substitution and ordinary component reuse. The Children fixture adds forwarding, explicit Children and an empty default; it does not replace all scalar-prop proof cases. Retain all three focused fixtures. |
| 4 | `effect-cleanup`, `effect-captured-cleanup`, `effect-bool-cleanup`, `effect-text-cleanup` | One effect-lifecycle lesson with basic handles and captured values; keep owned text capture as an advanced section or second example. Bool handles can be a supported-type variant. | Cleanup order, equal-trigger suppression, captured-value snapshots and owned text lifetimes need explanation. Four nearly identical Increment/Keep-count apps are not necessary to explain them. Keep native/Wasm cleanup checks. |
| 5 | Seven payload/intent callback examples: `callbacks`, `zero-argument-callbacks`, `bool-callbacks`, `string-callbacks`, `record-callback`, `nested-record-callback`, `enum-callback` | Organize as a basic intent callback and a typed-value progression, rather than seven peer-level discoveries. Use a compact forwarding example, with record/enum variants in advanced sections. | The bool example has forwarding and two independent owners; text has live payload reads; records/enums have nominal type rules. Returning callbacks, context inheritance and keyed-row lifetime add separate semantics and remain distinct topics. |
| 6 | Eight helper-repair entries: `module-packages`, `imported-record-diagnostics`, `import-boundaries`, `helper-body-literals`, `direct-helper-imports`, `helper-imports`, `helper-import-graphs`, `sync-helper-diagnostics` | A helper/module repair walkthrough with grouped error/fix cases, plus a clearly labeled async-profile subsection. These should not look like eight small application tutorials. | Keep every diagnostic repair source, source location, offline compiler guide and regression. Portable helper restrictions, import cycles and async local-helper restrictions differ. Agent-facing repair information must remain directly reachable. |
| 7 | Seven async mutation increments: `async-var-initializer`, `async-mutable-assignment`, `async-mutable-text`, `async-mutable-record`, `async-record-compound`, `async-mutable-updates`, `async-mutable-enum-record` | Teach saved locals across awaits first, then owned record/field mutation. Link typed/text/enum variants and bounded-failure evidence as advanced material. | Whole-record replacement differs from COW leaf updates. Preserve immutable snapshots, nominal types, explicit awaits, cancellation and capacity failure tests. Numeric checksum-style proof functions should not be the primary lesson narrative. All are standalone async here, not automatically runnable async UI apps. |
| 8 | `conditional-memo`, `wrapped-conditional-memo`, `logical-conditional-memo`, `untracked-conditional-memo` | One dependency-selection lesson with a simple live example and advanced sections for wrappers, logical operators and conservative tracking. | Keep short-circuit safety and the untrack/live-prop/context caveat explicit. The larger files are valuable compiler regressions; displaying every test expression is not necessary for the first lesson. |
| 9 | `collection-structure`, `collection-insert`, `collection-clear` | Keep a simple structural-draft introduction, then one keyed-list demonstration of insertion, removal, clear and remount. Combine the latter operations where they share the same row model. | The first source allows duplicate records and has no keyed child state. The latter two demonstrate retained row state versus fresh state after removal/reinsertion. Do not silently turn all three into an equivalent CRUD operation. |
| 10 | `logical-refs` and `ref-blur` | One owned-ref focus/blur example with the smallest focus call shown first. | `RefBlur.gsx` already includes focus plus focused state and blur. Ordinary focus events can remain an introductory form-control section; reentry, stale identity and disposal examples remain advanced safety coverage. |

## Material that should remain distinct

- **The three counters:** the landing snippet introduces a source and a memo;
  `examples/reactivity/Counter.gsx` adds independent seeded instances, queued
  updates and reset-together; `examples/components/ReactiveCounter.gsx` shows
  live values moving down component boundaries and an operation flowing back.
  The cross-component example was deliberately requested and should stay.
- **Loading, Errored and Reveal:** availability, handled errors/retry and reveal
  ordering are different rules. Their nested forms teach scope/lifetime effects.
  A combined chapter may cross-link them without removing the small base cases.
- **Local async, server functions and streamed output:** nearly identical GSX
  can exercise different transport, privacy, cancellation and output protocols.
  Keep the server/shared/native files visible. Do not merge their binaries or
  imply the stream profile supports ordinary UI composition generally.
- **Default keyed rows and runtime client collections:** their compiler and
  rendering contracts differ, including SSR/resumption and supported ownership.
  The large row-state/async-row proofs should be advanced evidence, not a
  substitute for the small list lesson.
- **Returning versus event callbacks:** a pure projection used during rendering
  has different dependency/read/write rules from an intent that updates an owner.
- **The three complete apps:** the filesystem site teaches routes/layouts/content;
  the dashboard teaches native SSR, typed RPC and independent async panels;
  Todo teaches runtime collections and browser persistence. These are distinct
  applications, not three versions of the same counter.
- **Editable/downloaded projects and source fixtures:** delivery copies and
  different build profiles are not automatically duplicate public content.
  Do not replace independent projects with links requiring a contributor checkout.

## Recommended first edit

Start with the two smallest editorial changes: remove the repeated full Goose
foundation blocks from the overview and consolidate controlled text/textarea
presentation. Then consolidate the three static-fallback entries and effect
cleanup variants. This avoids starting with the more delicate callback/profile
families or manufacturing one enormous demonstration app.

For each accepted consolidation:

1. Choose the owning lesson and one representative runnable project/profile.
2. Keep required advanced source/repair cases accessible without promoting each
   regression increment to a peer-level beginner example.
3. Update catalog, lesson associations, source references, numbered project
   mapping, downloads and preview registration together. Preserve old URLs with
   suitable links/redirects; do not leave broken compiler-guide repair links.
4. Reuse existing proof results where unchanged. Check changed source fidelity,
   links and the representative interaction only; no whole-suite rebuild merely
   because two examples now share a lesson.

Fewer catalog entries reduce build work only when retired wrappers/previews are
also removed from preparation and route discovery. Keeping source fixtures does
not require rebuilding every fixture on every site edit, but regrouping labels
alone does not prove a build speedup. No byte/time savings are claimed here.


## Accepted implementation — December27

Toby approved the seven recommendations summarized in the review response.
The overview and By Example tour now link to the complete Goose foundation
lesson instead of repeating its full programs. The other six families are
coherent public walkthroughs, with 25 former peer entries retained as ordered
source sections. Each walkthrough has at most its primary embedded preview;
advanced cases link to their own direct demos. The source cases, native/Wasm
proofs and offline repair targets are unchanged.

The catalog now distinguishes public walkthroughs from supporting cases using
one authored chapter relation. Navigation lists 219 public examples/samples
rather than 244 peer entries; the metadata still retains all 244 source
identities. Native requests for former URLs resolve to the owner. Small
compatibility pages keep static-export links working without duplicating the
full lesson. Learn associations choose the owner project and do not combine
several App entrypoints or compiler profiles into one fake application.

The edited lessons explain transitions that were previously implicit:

- readonly live props → intent callbacks → typed values → returning projections;
- local async variables/snapshots → whole owned records → COW field updates;
- a reactive content owner → compile-time pure fallback composition;
- acquired handles → registration-time captures → owned text cleanup;
- portable import/package rules → the distinct local async-helper contract.

The separate conditional-memo, collection-structure and ref families in ranks
8–10 were not among the seven items approved in the response; they remain
review candidates rather than being silently added to this change.

Focused evidence: `build/example-consolidation/qualification.json` records six
private source-view renders, 103 exact source blocks, three primary iframes,
50 legacy routing checks, and owner-only Learn associations. Selected
documentation verification passes 41 cases with three explicit skips; the
source include/partition and fence checks also pass. No full website/SDK build,
new browser-runtime claim or deployment. No application fixture was deleted.

The [outside-site inventory](examples-outside-website-review.md) identifies
which unlisted example families are test fixtures, live host support, SDK
references or old prototypes. Those files remain for the requested discussion.
