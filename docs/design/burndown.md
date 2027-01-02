# Feature burndown

Created December 6, 2026. This is the durable project backlog. Add requests here while other work continues; implement queued work when asked to pick it up or explicitly instructed to build it. The response log is [responses.md](responses.md).

Statuses: unchecked = queued or partial; **in progress** = active; checked = completed with evidence; **deferred** = recorded for later evaluation, excluded from normal pickup. IDs remain stable. Order within each section is the suggested pickup order, subject to dependencies. Dated entries retain historical scope and verification results; later qualified increments and the current item summaries supersede earlier limits. There is no blanket claim that historical suite counts describe the current tree.

The target remains full Solid 2.0 functionality/general API design in a signal-native Goose language, with Leptos guiding Wasm decisions. This backlog records discussed scope; it does not claim that all designs or exact APIs are settled. See the [compatibility ledger](solid-compatibility.md).

## Short-term server queue

Short-term community follow-up:
- [ ] **B372 — Submit FTLC-Goose and Gandr to Goose directories.** Prepare factual submissions to Awesome Goose and Goose Index for both public projects, with tested scope, licenses, source pins and author affiliation. Distinguish FTLC-Goose's bundled native compiler from upstream `--cc ftlc`, and Gandr's Goose/Wasm reactive client from JavaScript-generating frameworks. Follow each directory's contribution format; do not claim release readiness or unmeasured superiority. Submission is queued for later, not part of the current development batch. [Requirements](../roadmap/B372.md).
- [ ] **B373 — Organize public architecture documentation — queued for 0.2 Framework and Developer Workflow.** Review the design notes, identify useful current architecture contracts, and plan a small curated website section with a clear information hierarchy. Keep historical research, proposals, private implementation notes, and the raw design directory in the repository. [Scope](../roadmap/B373.md).

January 1 **B332/B335/B059 developer feedback:** an uncached link keeps the
current page and state visible behind a dim build overlay. Cold visits use
a dark loading screen. The request-driven Chromium proof covers both paths.
The formatter inlines short markup returns and passed all 36 formatter checks.

January 1 **B017/B348 typed query records:** an ordinary Goose struct now
selects URL keys, decoders and defaults for whole-record query reads and
writes. Native and optimized Wasm checks cover required fields, malformed
and duplicate values, Unicode, unrelated keys and rejected updates. Goose
diagnoses unknown fields and wrong assignments at compile time. Route
association, generated destinations and URL-backed signals remain open.

January 1 **B104/B350 documentation comparison:** refreshed the
[Learn and Reference coverage review](documentation-coverage.md) against
Solid 2. Routing now leads with checked navigation source and separate live
read and write examples. The edited Learn guides add concise entry points for
reactivity, async behavior, resumption, testing and agent feedback. Keep future
router capability gaps in their existing backlog items.

December30: Toby wants these kept visible for deliberate pickup, rather than
lost among longer-term optimizations. **B366 Goose-owned complete-response gzip
is implemented.** Toby subsequently selected B114's prerendered response cache
and B370's bounded workspace pass in parallel. Their first increments pass focused
checks. Toby then selected B369 in a separate Slipstream lane; its bounded sequential
HTTP/1.1 implementation now passes integration checks. Toby then resumed B362
for the immediate gathered-write/copy-suffix increment, which now passes. Toby then selected B371's current native-app scope with DB/auth rejected; the single-root worker increment now passes focused checks. Recording the queue does not change release gates.

| Order after gzip | Item | Resume scope |
| --- | --- | --- |
| 1 | [B369 — HTTP keep-alive](../roadmap/B369.md) — implemented | Sequential complete HTTP/1.1 reuse, fresh request identities, cleanup and idle limits pass focused integration checks. |
| 2 | [B362 — Reduce output copying](../roadmap/B362.md) — first increment implemented | Immediate gathered writes and an owned unsent suffix pass; compiler fragment arrays and performance measurement remain pending. |
| 3 | [B370 — Reuse and right-size workspaces](../roadmap/B370.md) — first increment implemented | Single-root/site SSR scratch reuse, borrowed state images, quota-sized slots and bounded native request-input reuse; broader frame layout and measurements remain pending. |
| 4 | [B371 — Enable full application workers](../roadmap/B371.md) | Single-root native worker launcher passes; shared DB/auth services, filesystem-site and general async-host integration remain pending. |

Existing B362 remains the canonical output-copy item; no duplicate ID is added.
This is a near-term review queue, not a requirement to ship all four before0.1.

January 1 **B362/B370 filesystem buffers:** public assets pass their loaded
bytes directly to the response call. Live renders reuse document and serialized
state buffers per native worker. The focused HTTP fixtures cover public asset
bytes, inert and interactive page output, compression and worker prerender.

January 1 **B362 routed Wasm buffers:** native serving and export use loaded
Wasm directly. Development replies from a checked read buffer and verifies the
native module once for the head and body of each request. Exact bytes and
cross-request integrity pass the existing native and browser checks.

January 1 **B370 static export bytes:** gzip and Brotli sidecars use the rendered
page bytes directly. The route manifest and file inventory reuse a single hash
per representation. Native prerender and precompressed delivery checks pass.

- [x] **B369 — Bounded sequential HTTP/1.1 keep-alive — implemented.** Actual Slipstream worker proposal captured against an exact frozen transport base, reviewed and integrated. Final write completion retires old request authority/output, preserves per-connection slot identity, resets state and rearms bounded idle/request deadlines. Same-socket/interleaved connections, stale authority, close/error/idle behavior, existing compression/streaming and cached gzip/304 checks pass. HTTP/1.0, rejected requests and streaming remain close-only; concurrent pipelined handlers and throughput claims are excluded. [Scope and evidence](../roadmap/B369.md).
- [ ] **B370 — Reuse and right-size server workspaces — partial; response/image reuse and capacity-sized slots implemented.** Toby selected a bounded parallel pass alongside B114. The single-root application now clears/reuses one program-owned SSR response buffer after the transport has copied it; the integrated root/404/root socket proof passes. See build/b370-workspaces/checks.json. A second increment borrows the existing State[1] image instead of constructing another; old/new native HTML byte parity passes. The third increment sizes native connection tables from owner quotas, with bounds-checked request lookup and restart/worker checks. Further layout/capacity/aggregate-budget work remains pending. This is deliberate code tuning, not a runtime adaptive optimizer. Broader layout/aggregate-budget work remains partial. [Scope](../roadmap/B370.md).
- [ ] **B371 — Enable full application workers — partial; single-root worker launcher implemented December31.** Explicit workers=2..16 uses bounded same-port round robin, independent Goose programs and sticky connections; default1 remains supported. DB/auth packages/providers and watch/site profiles are rejected. Focused normal-app and instrumented native proof passes routing, held sibling progress/cancellation, codecs, shutdown and single-worker HTML parity; see build/b371-workers/checks.json. Shared services/general hosts and scaling measurements remain pending. [Scope](../roadmap/B371.md).

December31 next batch: **B370 capacity-sized native connection slots implemented**
(focused owner/restart checks pass). **B114 stored Brotli increment implemented**
for complete prerendered pages: encoder-independent hits, optional-encoder
export and variant validation pass. Component-level dependency-keyed caching
remains B034's separate proposed scope. Further parallel B370 increments now
reuse bounded native request-input buffers and filesystem-site render scratch;
combined native checks cover exact live/cache responses and owner lifetimes.

January 1 **B371 packaged worker builds:** the SDK now includes the canonical
worker launcher. A freshly packaged CLI builds an external two-worker app,
which passes exact gzip, keep-alive, and clean shutdown checks. Filesystem-site
workers and shared providers remain open. See [B371](../roadmap/B371.md).

January 1 **B371 built-in filesystem-site workers:** the built-in native host
now reuses the same worker broker and launcher as single-root apps. Two-worker
cached and live routes, mixed and whole-site export, and graceful shutdown pass.
Custom hosts and watch reject a multi-worker selection. Shared DB/auth
services and scaling measurements remain open. See [B371](../roadmap/B371.md).

January 1 **B371/B366 live filesystem codecs:** filesystem workers reuse the
single-root owner-local gzip/deflate path. Native HTTP checks compare both live
encodings to the identity bytes with identity excluded in negotiation.

December31 **B335 on-demand website startup repair:** the website shell no
longer requires home-page Source metadata during initialization. Shared
component source loads lazily from captured route data and is invalidated by
the development revision; unavailable Source views return a retryable response.
The local server starts before requesting home, then the requested page and
exact shared-source/graphic assets pass checks. The updated landing cards pass
the existing Chromium/Firefox desktop, mobile, reduced-motion, code-copy and
Counter checks. The normal source producer and native watcher are restored on
5575; no cloud deployment. Evidence: build/landing-source-assets-checks.json,
build/landing-scroll/browser-proof.json, build/landing-local-publication.json.

## Current 0.1 ownership, collections and composition status

**B002 — Independent refresh retention in static async views:** successive
input edits restart dependent work and retain the original independent
refresh. Native and optimized Wasm reject stale tickets and publish a single
coherent frame. Restoring a pending input to its published value still uses
the snapshot restore path. See [B002](../roadmap/B002.md#retain-independent-refreshes-during-input-edits).

January 1 **B022 Dashboard target charts:** Revenue, Orders, Visitors and
Inventory compose the same GSX target bar. Native rendering and browser Wasm
checks cover initial chart values, updates, error removal and recovery.

January 1 **B099 server-function view imports:** the Dashboard now imports its
chart from `Charts.gsx`. Imported view files participate in the application
schema and cannot introduce Goose package imports. Actions and streamed views
remain outside this slice.

January 1 **B089 landing examples:** the coherent-update block illustrates a
held dashboard update alongside an independent activity update. Its exact GSX
source was exercised in native and optimized Wasm. The separate signal morph
now compares highlighted SolidJS 2 and Leptos fragments with the same GSX.
The same landing pass adds a step-by-step keyed ownership example and an
agent repair walkthrough backed by the actual `GANDR-R001` check and card.
The ownership block now uses the saved temporal test's six checkpoints,
including separate acceptance and publication and an optional first-failure
view.
The resumption illustration now steps through HTML and state delivery, Wasm
activation and an interaction on the same visible node.
The feature cards align topic links and attribution at their footers. The
signal comparison can replay both GSX transitions. The async walkthrough
shows a later line finishing before the outer call on line one can start.
The coherent-update browser sits beside the code with a compact network
panel below it.
January 1 **B084** also adds `GANDR-R004`, with an authored call location and an
embedded repair card for direct external async calls from signals.

January 1 **B084 collection expression feedback:** an attempted direct render
of a collection reports the exact authored expression and retains the prior
generated output on rejection. The existing row-state proof passed.

January 1 **B084 boundary feedback:** Reveal and Loading report authored
values, props or children for invalid policies, fallbacks and membership. The
existing CLI fixtures pass 32 Reveal, 19 Loading and 24 Errored checks,
including imported and streamed locations and preservation of prior output.

January 1 **B013 guarded list selections:** direct member reads gated by a
writable boolean in a ternary or short-circuit expression admit inactive
indices and reject invalid activation before staging. Native/executed O2
checks cover direct writes, callbacks, flush results, eager aliases and
frame validation. Active invalid literal initializers report the authored
index. A code-only example joins the existing selection group. Complex lazy
expressions, computed indices and general store ownership remain open.

January 1 **B104 routing Learn pass:** the overview carries the current scope,
the setup gives one checked first page, and the focused guides cover file names,
layouts, anchors and route data without repeating the overview. Both retained
routing snippets pass the documentation checker.

January 1 **B092 styling prototype:** native CSS scope, nested inheritance
and reactive classes pass on a resumed Gandr app in Chromium and Firefox.
An opt-in single-root `check`, `build` and `dev --watch` path extracts one
same-file stylesheet per synchronous GSX file. The linked output follows
`app.css`. Chromium tested root and imported CSS edits, style addition and
removal, invalid edit retention and an ordinary renderer reload. CSS-only
edits reuse Wasm/native and preserve live DOM and state. The formatter
preserves the block and private LSP checks keep completion outside CSS.
Public authoring and filesystem-site delivery remain open.
See [B092](../roadmap/B092.md#colocation-prototype-boundary).

January 1 **B092 CSS linting follow-ups queued:** evaluate optional Stylelint
for standard CSS checks and a separate Gandr warning for likely class-name
typos against the stylesheets available to a component or route.
See [B092 linting follow-ups](../roadmap/B092.md#queued-css-linting-follow-ups).

January 1 **B011 required ancestor in owned views:** `from` resolves
reactive `i64` and `bool` props in job-free conditional and private
non-streaming async views. It rejects missing providers in initially hidden
branches. The shared app-state proof passed native, optimized Wasm and
Chromium resumption, including an async refresh that holds and then publishes
the root and inherited result together. A reactive class uses the inherited
boolean on both native and Wasm targets.
Duplicate prop names fail at their declaration. A closer incompatible
provider fails composition even when a farther compatible provider exists.
Server-function, action, streaming and runtime collection views remain open.
See [B011](../roadmap/B011.md).

January 1 **B007 private consumer build:** the normal CLI checks, builds and
watches synchronous owned views with an internal opt-in. Manifest-owned
runtime dependencies work in an external source-only project. Repeat builds
reuse all four stages. Chromium verifies native SSR, one resumed Wasm
instance, inherited values and independent local seeds on remount. Public
profile selection and route grouping remain open. See [B007](../roadmap/B007.md).

January 1 **B312 inherited-value navigation:** compiler-owned hover and
definition resolve a checked scalar read to the consumer's local `from` name.
The LSP fixture verifies its exact URI and token range. Incomplete expression
completion and provider-instance navigation remain open.

January 1 **B084 ancestor and prop diagnostics:** missing required ancestors
report `GANDR-R005` with an embedded repair card. Duplicate callback and
ordinary prop names fail at the later declaration, including unused
components. Focused diagnostics, the two card examples and offline embedded
card lookup pass.

January 1 **B355 Blood follow-up:** source review separates local refinement
narrowing, runtime contracts, compiler guard proofs and finite model exploration.
The [evaluation order](llm-first-release-review.md#january-1--narrowing-replay-and-proofs)
starts with reproducible counterexamples, then one checked numeric boundary.
The async-row Chromium proof now replays a saved clock and response timeline
and reports the first invariant failure with request and row identities.
It generates three additional delivery schedules across reinsertion,
acceptance and publication. Manual replays write separate reports. A forced
failure and subsequent successful replay preserved the original report and
produced usable commands for paths containing quotes and spaces. The proof is
in `build/jan1-temporal-report-preservation.json`. General test generation and
failure shrinking remain open.

January 1 **B335 prepared-input audit:** the developer source producer holds
all publication after a package edit. Prerequisite receipts already identify
inputs per stage, but their shared scope includes the whole package tree.
Narrow one producer's actual closure before using receipts for more selective
watch invalidation. [Follow-up](../roadmap/B335.md#january-1-prepared-input-audit)

January 1 **B337 catalog Source snapshots:** Features and Roadmap now carry
their catalogs in checked route snapshots. A live Features edit and restore
updated both the page and its exact Source bytes without relinking or replacing
the native host. Broader Source separation remains open.

January 1 **B020 static stream leaves:** the renderer's existing typed leaf
emits a static intrinsic and its escaped literal text in one packet. The
heading fixture dropped from 10 to 9 producer regions. Native and Wasm stream
and Reveal checks pass. Broader static runs and serving measurements remain open.

January 1 **B335 website startup sequencing:** the supervisor waits for the
producer's first export before starting native discovery. This prevents an
initial generated-source update from invalidating the native host link. If a
later export supersedes startup discovery, the coordinator retries against
the completed generation. The controlled native-link and Chromium demand
trace passes. Broader fingerprint work remains open.

January 1 **B335 development demand reads:** HTML navigation resolves the
route once and uses a direct readiness result. Polling retains its JSON
receipt. The request-driven Chromium trace passes.

January 1 **B084 job-free profile feedback:** unsupported lifecycle hooks,
keyed Show, and async boundary tags now carry authored locations through the
shared CLI/editor profile gate. See [scope and checks](../roadmap/B084.md#january-1-job-free-conditional-profile-feedback).

January 1 **B084 imported Show feedback:** invalid selectors, keyed values and
other Show contract errors use their authored source. The conditional CLI
fixture checks two exact JSON locations in a dotted import and preserves the
previous generated tree.

December31 active batch after checkpoint ffbb172:

- **B100/B027 — bounded SSG/export and static deployment increment implemented.**
  `gandr plan` distinguishes native-build rendering from export intent;
  `gandr export` executes configuration once. The host rejects inconsistent
  prerender route modes and exports a file inventory derived from actual writes,
  including browser Wasm/runtime/CSS. The static-only Cloudflare adapter example
  and artifact validator reject server fallbacks and corrupt/missing assets.
  Existing consumer-plan, route-prerender and compressed-response fixtures pass;
  local Workers Static Assets checks route/index behavior, exact Wasm/MIME,
  metadata exclusion and unknown-route404. No cloud upload or whole-site build.
  General server adapters, dynamic SSG/regeneration and partial shells remain
  open/deferred. Evidence: build/ssg-deployment-integrated.log,
  build/ssg-inventory-integrated.log and build/b027-static-assets/checks.json.
- **B084 — callback placement repair implemented.** Ordinary `fn()` component
  parameters now point to the authored type and show copyable supported
  angle-bracket syntax. The existing callback diagnostic table passes exact
  location/excerpt and retained-output checks. Evidence:
  build/callback-placement-integrated.log. Broader B084 remains partial.

December31 **B084 imported-Goose check provenance implemented:** project and
filesystem-site JSON checks preserve the true authored helper file/line/excerpt
from recognized native errors, using the common diagnostic formatter. A hint
distinguishes line-level reports from token precision. Generated/toolchain-only
failures stay unlocated; existing GSX records and published artifacts remain
unchanged, and temporary check output is cleaned. The focused existing
project-json-diagnostics test passes. Evidence:
build/imported-goose-diagnostics-integrated.log.

December31 **B007 job-free synchronous conditional owners implemented:** the
private async-view entry without functions/support emits state, writes and
component scopes without task Programs or task-host APIs. The existing two-view
source supplies native queued-write/owner isolation checks and the unchanged
Chromium trace verifies one resumed Wasm instance, root callbacks, remount reset,
stale rejection and disposal. Both sync and existing async profiles pass.
Broader lifecycle/ref/composition and normal app-profile selection remain open;
explicit handler flush integration is qualified by the follow-up below. Evidence:
build/sync-owned-views-browser.log and
build/shared-app-state-regression-browser.log. B007 stays partial.

December31 **B002/B007 conditional event flush integrated:** synchronous owned
views now admit existing handler flush/scopes and recheck the captured caller's
child authority after publication. Shared conditional client dispatch forwards
the inline publish callback for both sync and async owners; a flush with no
remaining queued writes therefore still updates the DOM immediately. The
canonical two-view source now demonstrates callback flush. Existing native/O2
and Chromium traces pass both profiles, including native retirement/disposal
checks. Evidence: build/sync-owned-flush-final-browser.log and
build/async-owned-flush-final-browser.log. Parent ownership/scheduling remains
partial; no effects/lifecycle/ref or route integration is added.

December31 **B084 action arithmetic source feedback:** action expressions now
share the existing literal-zero division/remainder diagnostic. The seven-case
compiler table checks the authored divisor location and preserved output.
Dynamic division still follows Goose's runtime error behavior; this adds no
new action recovery API. Evidence: build/action-zero-diagnostics-integrated.log.

December31 **B084 job-free field provenance:** unsupported field types now name
the field/authored type and locate its initializer. An existing shared-owner
fixture case verifies JSON source feedback and preservation of every generated
file; native ownership and the O2 client build pass. Offline profile cards now
distinguish the private synchronous owner from its async form. Evidence:
build/sync-owned-type-feedback-attempt3.log and build/guide-profiles-current.json.

December31 **B011/B084 ref profile feedback:** unsupported non-static refs now
point to the authored ref value. The existing blur check verifies exact source
location and retained output, native SSR/O2 compilation and Chromium/Firefox
behavior. Ref admission and runtime semantics remain unchanged. Evidence:
build/ref-profile-feedback.log and build/ref-profile-feedback-browser.log.

December31 **B007/B008 synchronous owned effects integrated:** the private
job-free owner accepts selected Goose helpers through support-only inputs and
keeps cleanup handles/captures client-owned. Retirement records component
instances; cleanup drains before DOM removal and new effects run after
publication. SSR remains inert. The existing two-view fixture proves exact
acquire/release handle/value pairing, remount freshness, stale events and
idempotent disposal in Chromium, alongside native ownership/O2 compilation.
The ordinary async shared-owner path also passes. Evidence:
build/sync-owned-effects-prepare-attempt4.log,
build/sync-owned-effects-browser-final.log and
build/async-owned-effects-regression-browser.log. General lifecycle/async
cleanup and normal profile integration remain open.

December31 **B007/B011 static Children composition integrated:** job-free
conditional owners reuse compile-time Children expansion with caller lexical
reads/callbacks and receiving-child event authority. The existing shared-owner
fixture moves its shared increment buttons into caller-authored slots while
keeping the same instances/events. Native ownership, O2 build and Chromium
checks pass root updates, remount reset, stale events and effect cleanup. No
dynamic factory or new runtime representation is added. Evidence:
build/sync-owned-children-prepare-attempt2.log and
build/sync-owned-children-browser.log.

December31 **B084 action signature feedback:** argument, result-target and
arity errors now identify the authored argument/call and expected/received
contract. Existing type cases were strengthened in place; one missing arity
case brings the compiler table to eight passing checks, without another
runtime/browser campaign. Evidence: build/action-contract-feedback.log.

December31 **B312 scalar binding navigation and profile parity:** native LSP
hover/definition reuse checked component declaration/type identities for scalar
signals and lets, including same-named locals in distinct components and
direct/named-callback assignment targets. The
private job-free async-view accepts no-functions and support-only editor inputs
and shares the compiler's post-lowering gates. Existing LSP conversations pass
exact locations/types, unsupported-field feedback and source preservation;
the canonical 14-check LSP trace and synchronous owner native/O2 preparation
also pass. Evidence: build/lsp-local-binding-navigation.log,
build/lsp-sync-profile-attempt2.log, build/lsp-binding-regression.log and
build/sync-owned-editor-gates.log and build/lsp-event-target-navigation.log.
Same-document scalar Find References now reuses those identities and existing
result bounds; exact ranges, declaration inclusion and same-name scope
separation pass build/lsp-local-references.log. Rename, workspace searches and
broader recovery remain pending.

December31 **B007 independent prop seeds qualified:** the existing
job-free two-view proof now checks `signal seeded = untrack(value)` through
parent updates, sibling first mount and fresh remount. Native ownership and
the O2 Chromium trace pass without changing owner code; local state remains
independent until its lifetime ends. Evidence:
build/sync-owned-prop-seeds-attempt2.log.

December31 **B007 terminal remount failure repair:** job-free owners now
reject further events after generation-exhausted remounts and keep the last
coherent published frame. Browser disposal releases effects and removes the
view for ordinary and inline flush failure, including zero-dependency
selectors. Existing native/O2/Chromium checks pass; no task-owner or wire API
changes. Evidence: build/sync-owned-terminal.log and
build/sync-owned-terminal-browser-final.log.

December31 **B084 checkbox member feedback:** unsupported checkbox event
access now points at the authored member token. The existing compiler table
checks exact JSON message/location/excerpt and retained output; stale
pre-radio/select wording and an obsolete async-checkbox rejection were cleaned
up. Six compile-only checks pass in
build/checkbox-member-feedback-attempt2.log. No event admission changed.

December31 **B084 event parameter provenance:** handler parsing retains the
named parameter token, and shadowing errors identify that name with a direct
rename instruction. Seven existing compile-table checks pass exact feedback
and output preservation in build/event-parameter-feedback.log.

December31 **B312 editor request cancellation:** the thin client now sends
normal cancellation for pending semantic requests before supported GSX
overlay opens, edits and closes. Existing version guards remain; cancellation is conservative across
open docs instead of inventing another import graph. The native-backed client
test verifies the exact request ID/order and later repair in
build/editor-edit-cancellation.log and build/editor-overlay-lifecycle.log.
No server protocol or packaged VSIX changes.

December31 **B007 async remount/retirement repair:** terminal structural
failures now retain the coherent published/latest image and reject new work
while queued cancellation drains. Retired branch fields remain in publication
lanes so zero-dependency selectors remove old DOM. Existing shared-owner
native/O2/Chromium, synchronous projection and Loading/Errored native/executed-O2
checks pass; two independent error scopes pass native/O2 and Chromium/Firefox.
The generation-exhaustion/cancellation assertion is native; broader dynamic
ownership remains partial. Evidence: build/async-owned-structural-final.log,
build/sync-owned-structural-browser-final.log,
build/conditional-loading-regression.log,
build/conditional-errored-regression.log and
build/async-owner-two-errors-browser-final.log.

December31 **B084 included resource diagnostics:** resource-analysis errors
now restore the AST node's original file/source instead of using its byte offset
against the root document. The existing resource fixture verifies exact child
file/line/token, caret and unchanged generated output. Native/Wasm resource
checks pass in build/resource-imported-source-feedback.log; resource semantics
and profile admission are unchanged. The existing LSP provenance conversation
also passes exact related child URI/UTF-16/excerpt and edit-to-repair feedback
in build/resource-lsp-source-feedback.log.

B007, B010, B011 and B013 remain **partial**. Their current completed scope and
remaining work are summarized in the individual [B007](../roadmap/B007.md),
[B010](../roadmap/B010.md), [B011](../roadmap/B011.md) and
[B013](../roadmap/B013.md) entries. Later dated increments supersede earlier
assessments; historical evidence below is retained. In particular, bounded
nested rendering and eager named-index recovery are implemented, while general
runtime ownership and store graphs remain open.

## December26 — example trial cleanup

**December27 B002 runtime-sized row state — qualified increment:** collection
child components now own scalar sources and readonly memos. Committed/queued
reads, keyed retention, prop replacement, fresh-generation reinsertion and
disposal are exercised by `tests/row_state.py` with actual O2 Wasm and decoded
host packets. Unsupported derived writes reject without replacing existing
output. Existing zero-local generated code is unchanged. The same source/test
now verifies generation-owned synchronous scalar effects, exact equality
suppression and complete DOM-before-effect observations. Scalar helper cleanup
now retains copied arguments, releases before rerun/removal, and balances handles
under reentrant disposal during setup. This is client-only O2 Wasm evidence,
without a native renderer or browser-engine claim. Dynamic lifecycle callbacks,
async frames and the remaining full B002 contract are still open.

Named local scalar values also traverse readonly props through two static child
components. The same row trace verifies downstream memo/effect updates and
cleanup retention; attempts to write either the child memo or forwarded prop
reject with source locations and preserve previous generated output.

Component-level row `onSettled` setup is now qualified in that same trace:
effects precede setup, reads stay committed while writes stage, the continuation
publishes before drain return, and retained/fresh generations and disposal obey
their lifetime. The 16-site bound is per template, with dynamic row storage.
Event registrations, setup-returned cleanup and async settlement remain open.

**B002 static lifecycle scheduling — qualified foundation:** implementation and
focused proof use separate Git worktrees. One-shot `onFlush`/`onSettled`
callbacks preserve ordering, held async lanes, settled prewrite reads, disposal
and SSR/client activation in default, private async-view and action profiles.
Native and executed O2 Wasm pass, including atomic registration-capacity
rejection and a source-located flush-in-onSettled diagnostic. Evidence:
`tests/lifecycle_flush_callbacks.py` and `tests/lifecycle_profile_controls.py`.
Toby explicitly selected the full Solid-style completion scope, including the
dependent dynamic-owner/store work. The static lifecycle increment is a
foundation, not a release cut or permission to close B002 early.

**B002 completion audit — planning update:** reviewed current source/proofs and
Solid 2's lifecycle/transaction references. Existing synchronous/static async/RPC
slices are qualified; collection statement flush already exists. Enabling flush
inside actions/onSettled is not a gap—Solid forbids it in those phases. The
[ordered closure plan](../roadmap/B002.md#completion-audit--december26) ranks
lifecycle hooks, broader latest consumers, transaction scheduling and dependent
collection/dynamic ownership work. The full parent remains partial; no new
syntax, runtime behavior or 0.1 cut line was adopted by this audit.

**B002 ordinary action-page event flush — qualified bounded increment:** Toby
prioritizes B002 closure. Separate Git worktrees supplied the compiler change
and one focused native/generated O2 Wasm trace; the integrated
`npm test -- --action-flush-only` passes. Ordinary UI events publish ready local
changes before effects while an action request stays pending. Returned scope
values remain queued, busy submissions cannot apply prefixes, and disposal
during publication aborts the event tail. Action-launch prefixes still reject
flush with a source-located diagnostic and unchanged generated output. The six
existing native/executed-Wasm action checks also pass. Logs are under
`build/dec26-continuous/B002-action-flush/`; the new source is
`examples/actions/ActionFlush.gsx`. Unrelated arithmetic work remains parked.
Lifecycle and broader latest work remain next in the closure plan; B002 stays
partial. No full-suite, browser-engine, website rollout or SDK claim applies.

**B084 Show/Loading/Errored profile provenance — qualified bounded increment:**
the parallel Git lane anchors existing default-profile rejections at their
authored tags without changing accepted profiles or error wording. The Loading
CLI table now prepares its own tiny support fixture, reuses one compiler and
checks exact tag columns without duplicating the existing Loading case. All
17 checks pass after integration in `build/dec26-continuous/profile-provenance/`.

**B045 isolated async-test preparation reuse — qualified bounded increment:**
the Git worktree lane removes seven repeated launcher preparations across the
existing mutable-assignment/record tests. Their standard native/Wasm/JavaScript
and rejection checks pass without removing coverage. Compact lane logs and
source identities are retained in `build/dec26-continuous/worktree-integration/`.

**B084 integer overflow provenance — qualified bounded increment:** rejected
positive oversized integers now point to their authored literal, matching the
existing negative-literal path. Existing boundary cases assert exact locations
and retained output; the editor's separate null-location guard remains covered.
Native/O2 integer/async/Loading controls and editor provenance pass in
`build/dec26-continuous/integer-provenance/`. No accepted numeric range or runtime
arithmetic behavior changes.

**B084/B312 missing required-prop collection — qualified bounded increment:**
the editor preflight collects missing declared values/callbacks using the
lowerer's message and declaration metadata. Nested/named Children and optional
empty defaults retain their rules. The existing conversation checks collection,
repair and unchanged CLI fail-fast/output preservation; repeated receive loops
share one helper. Evidence: `build/dec26-continuous/lsp-required-props/check-final.log`.

**B004/B006/B084 conditional async argument feedback — qualified bounded increment:**
the existing source/constant-only argument gate now identifies the offending
branch function, argument and derived/async dependency at the authored
expression. The selector guard also retains its expression location. Docs now
distinguish supported synchronous memo selectors from unsupported memo/async
branch arguments. Two rejection rows preserve a real generated baseline; the
existing native/O2 selector and compound-selector traces pass. Evidence:
`build/dec26-continuous/conditional-argument-feedback/check.log`. No additional
argument types, dependencies, runtime frames or wire semantics are admitted.

**B084/B312 multiple literal prop-type diagnostics — qualified bounded increment:**
the reachable-component LSP preflight collects definite scalar-literal prop
mismatches through the real expression checker and shared type messages.
One existing editor conversation covers two local errors, an included error,
Unicode ranges, unreachable exclusion and repair. The CLI still emits one error
and preserves valid output. Existing count/byte-budget recovery checks pass.
Evidence: `build/dec26-continuous/lsp-prop-types/check-final.log`. No general
expression recovery, second type analyzer, website or installed-SDK rollout.

**B084/B312/B045 project feedback batch — qualified bounded increment:**
filesystem-site JSON checks retain authored compiler records, native validation,
quiet success and published output. Imported enum type names now complete with
full-token UTF-16 edits and standard Enum kinds; the stale editor fixture no
longer declares `Mode` twice. Six callback test rows reuse one prepared compiler,
retaining all distinct coverage. Existing project, completion and native-backed
editor conversations pass; evidence: `build/dec26-continuous/project-feedback-batch/`.
The diagnostics card/reference reflect site support. Awesome Goose and Goose
Index were reviewed; reuse the existing compiler JSON/LSP/native-check paths,
with no new parser or dependency. No website or installed-SDK rollout.

**B011/B015 reactive counter across components — qualified teaching example:**
`examples/components/ReactiveCounter.gsx` splits parent-owned `x`, live prop
forwarding, child `x * 2` and a forwarded increment callback across four
components. The Components lesson and Learn Code/Preview player use that same
source; the demo is wired into both website build paths. The existing callback
suite checks staged writes, derived values and HTML in native/O2 Wasm; the demo
and generated player compile, with exact displayed source verified. Evidence:
`build/reactive-counter/callback-checks.log`. The live website has not been
refreshed for this increment. Awesome Goose and Goose Index were consulted;
reuse the existing Gandr props/callback implementation, with no library or
runtime changes needed for this composition example.

**B045/B335 contributor plan preparation — qualified bounded increment:**
`gandr plan` no longer prepares GSX/router/site/module-check executables. First-use
configuration build chatter moves to stderr, fixing a reproduced cold-plan
failure; cold and warm stdout now match. The existing plan proof checks actual
shell execution and no generated app/Wasm output. Evidence:
`build/contributor-plan-before.log`, `build/contributor-plan-after.log` and
`build/consumer-plan/report.json`. Actual check/build tool identities remain
conservative; no dependency-manifest narrowing or timing ranking is claimed.

**B005 static fallback Children forwarding — qualified bounded increment:**
Children and literal text/attribute props resolve in the pure caller before
receiving props enter scope. Existing expansion, budgets and escaping are
reused; there is no runtime capture, slot or state. The existing source now
passes through Pending/Middle/Leaf and proves literal shadowing plus normal
reuse. Native/O2 and Chromium/Firefox pass independent inline HTML/State/metadata
parity and guarded rejections. Test mutations now assert a real source change
and tolerate formatting. Evidence: `build/static-loading-children-forwarding.log`
and `build/dec26-three-hour/static-loading-children/qualification.json`.

**B009 explicit string/enum signal types — qualified bounded increment:**
Default owned strings and default/private async-view imported enums now accept
explicit signal annotations. Nominal identity, value ownership and inferred
source/memo behavior are unchanged; mismatch errors use authored types and
initializer locations. `tests/typed_signals.py` passes native SSR/O2-client
updates, equality suppression and output-preserving rejection. The existing
scalar-enum owner/bridge proof passes with an annotated Shell and inferred App.
Evidence: `build/typed-signals.log` and `build/typed-signals-async-regression.log`.
Experimental collection annotation rules remain unchanged.

**B004/B009 annotated async locals — qualified bounded increment:** Standard
Goose `let name: Type = ...` / `var name: Type = ...` now check the existing
async local value types; pure helpers admit annotated let bindings. Scalar,
text, record and nominal-enum errors name expected/received types at the
initializer. Inference, await policy and generated model bytes are unchanged.
Native/O2 parity and seven source-backed rejection cases pass through
`tests/async_typed_locals.py`; evidence: `build/async-typed-locals.log`.
The two new async proofs share one Wasm stdout runner. No new runtime value
class, conversion, owner/frame API or wire format is introduced.

**B082/B084 project-root JSON checking — implemented bounded increment:**
`gandr check [PATH] --diagnostics json|text` reuses compiler format-1 records for
resumable and filesystem-site projects, with quiet JSON success. Native generated-code validation
still runs and reports bounded details without invented source locations.
Project checks and SDK pin/argument routing pass in
`tests/project_json_diagnostics.py` / `tests/native_watch_cli.py`; evidence:
`build/project-json-diagnostics/diagnostics.json`. Filesystem-site checks validate
discovered pages in isolated outputs and retain published artifacts. Installed-bundle
confirmation is batched separately.

**B004 async else-if chains — qualified bounded increment:** Standard Goose
`else if` chains lower through the existing nested branch AST in async functions
and their synchronous helpers. Selected awaits retain mutable results and skip
other branches; cancellation/failure and the depth-16 limit remain unchanged.
`tests/async_else_if.py` passes native/O2 parity and type/depth rejection with
prior-output preservation. Source: `examples/async/ElseIf.gsx`; evidence:
`build/async-else-if.log`. The code-only catalog entry is wired for the next
publication batch. No runtime/frame API or recovery contract was added.

**B085 local prepared-example creation — implemented bounded increment:**
`gandr new DEST --from EXAMPLE_DIR` imports an existing Learn format-2 project
without running it. It validates the working-file inventory before writes,
preserves sources/provenance/SDK pin, distinguishes app/native/source-only
classes, and refuses existing work, symlinks and unsafe/changed inputs.
`tests/new_from_example.py` passes; consumer binary copy needs no Python/Node.
Evidence: `build/new-from-example/report.json`. Installed-bundle confirmation is
batched with the next SDK candidate; remote catalogs/Git descriptors remain
review options, not implemented interfaces.

**B084 callback type feedback — qualified bounded increment:** Callback
argument, assignment, flush-result and returning-result mismatches now show
expected/received authored types at the actual expression or assignment.
The diagnostic remains unclassified where no stable code exists. Focused
CRLF/Unicode/included-source rejection and previous-output checks pass in
`tests/callback_diagnostics.py`; existing bool callback controls also pass.
Evidence: `build/callback-diagnostics.log`. Admission/runtime behavior is unchanged.

**B084 imported-helper argument feedback — qualified bounded increment:**
Ordinary GSX imported-helper errors now use M023/M024 and name the helper,
argument/count and expected/received types, including nominal enums and records.
The existing helper-call test passes native/O2 resume, ten rejection cases and
included CRLF/Unicode provenance with prior-output preservation. The test
prepares its compiler once. Evidence: `build/imported-helper-feedback.log` and
`build/imported-helper-call-locations/diagnostics.json`. No language admission
or runtime change; broader B084 remains partial.

**B084 compiler guidance cards — implementation qualified:** Following Toby's
explicit approval, seven source-backed cards are embedded in the compiler and
served by `gandr guide` / `gsxc --guide`, including JSON discovery. Source:
`docs/guide/`, with shared diagnostic cards. Binary-only filesystem/network
isolation, two-file SDK relocation, nine native/Wasm compile/reject examples,
generation guards and bootstrap/documentation regressions pass. Private SDK
`0.1.0-dev.e04aac51f80e` is installed in the sibling starter; prior versions are
retained and the global default is unchanged. Evidence:
`build/dec26-release/compiler-guides/`. Broader B084 and B033 measurements remain.

**B082/B085 current-directory CLI defaults — qualified bounded usability fix:**
An omitted path now selects `.` for existing check/plan/build/dev/export commands.
The executable `build.goose` remains the normal build definition; no new manifest
or parent-project search was introduced. Native argv guards, installed
metacharacter-path check/native/O2 builds, filesystem-site export and no-write
rejection checks pass. The sibling starter uses private SDK
`0.1.0-dev.1bbc8c5c6016` and passes actual no-path development/watch interaction
and source edit/reload in Chromium/Firefox. The old SDK is retained; global
defaults and the website's previously published SDK artifact are unchanged.
Evidence: `build/dec26-release/project-defaults/`. Broader parents remain partial.

**B084 compiler guidance cards — requested definition, ready for review:** Toby
asked to inspect Blood's embedded cards and define analogous guidance available
from the compiler executable. [The scoped proposal](compiler-guide-cards.md)
prioritizes compact version/profile-correct agent answers, a machine-readable
index, shared authored content and compiler-checked examples, with a real
compiler-alone/offline acceptance test. This extends the existing highest-ranked
B355 feedback topic; no new ID or broad Blood adoption is needed. Implementation
and any 0.1 release gate remain to agree. Existing SDK guides are file-backed;
the proposed binary command is not claimed as working.

Under B001/B085, Toby authorized discarding his edits to the superseded trial
projects. Removed the six redundant copies and their obsolete topic indexes;
the162 numbered Learn projects and their canonical website/test inputs remain.
The root examples index and its generator now distinguish the numbered user
projects from shared source/fixture directories and use repository-root SDK
activation instructions. No canonical paths, source downloads, SDK artifacts or
language profiles changed. Evidence: `build/dec26-release/example-cleanup/`.
This does not claim that the remaining unnumbered canonical inputs were migrated.

Subsequent B001/B085 direction: remove source snapshot folders from every numbered
Learn project and its download. Each package now has only its working `src/tree/`
source tree; source paths/hashes and documented context remain metadata. The
exporter and publication validator use that working tree directly. This is not
the separate migration of original website/test sources into the numbered layout.
The requested sibling installed-SDK starter follows this packaging cleanup.

## December25 — release value review before further pickup

**B001/B015 full Learn/example alignment — qualified bounded local slice:**
The existing Goose parser extracts all six Learn sections and73 lesson links,
including subtopics; the learning-path article is a reading guide within that
hierarchy. Canonical catalog/snippet/inline sources generate162 independent
numbered packages:58 installed-SDK check/build apps, six exact-output native
programs and98 explicitly labeled source bundles. Reused material has one leaf
linked by all applicable lessons. Earlier edited trial copies are preserved.
Source hashes, context/import closure, deterministic ZIPs, outside-checkout
project-root builds and overwrite refusal pass the registered Learn checks.
The native website candidate passes Chromium/Firefox checks for all lesson
associations/download hashes and real preview interactions; optional Firefox
WebGL diagnostics remain explicit and do not claim graphics qualification.
Three colliding ordinary-package demos retain their canonical code through
isolated, checked initial SSR/state/Wasm assets. Evidence/design:
`docs/design/learn-example-alignment.md` and
`build/dec25-release/learn-alignment/`. B001/B015 remain partial for broader
associations/conformance. Installed example listing/creation and the proposed
SDK-pinned Git descriptor are B085 review work, not implemented commands.

**B082/B085 manual-review follow-up — qualified bounded launcher correction:**
Toby requested normal project-root commands and topic/numbered examples directly
under `examples/`. Installed `gandr build .` reproduced a helper-import path
failure; the generated launcher now matches the contributor launcher's existing
directory canonicalization. SDK `0.1.0-dev.fe676fa1dd61` passes actual
check/plan/build from `.` and parent-relative paths with spaces/metacharacters,
safe missing-path rejection and real Chromium `gandr dev --watch .` source
edit/reload/click. The prior candidate is retained, not rewritten. Six editable
leaves are grouped by topic, three ordinary apps and three labelled native
references; source bytes/edits were preserved and stale generated builds archived.
See [workflow and evidence](sdk-project-root-workflow.md) and
`build/dec25-release/project-root-fix/`. Only the private example SDK selection
changed; the user's global default/main5575 and remote releases are unchanged.
Next proposed B085 step remains final public version/channel and publication
review after Toby's hands-on testing; broader parents remain partial.

**B001/B082/B084/B085 release-readiness pack — qualified bounded gate:** Toby approved
all six proposed finishing pieces: version-matched offline authoring guidance,
checked reference projects, a supported-profile matrix, qualified editor assets,
compatibility/recovery/reporting instructions and exact-artifact qualification
including clean-environment installation. Reuse the existing compiler, guides,
examples, SDK manifest and editor adapters; do not widen language semantics or
adopt parked Blood proposals. This batch prepares local artifacts; final public
version/channel, GitHub private-reporting enablement and remote publication remain
explicit decisions. Broader parent items retain their existing status.

Expanded SDK `0.1.0-dev.678d9aecaa02` now includes six offline guidance pages,
an agent entry/security policy and four executable references. The exact SDK
passes shipped native/O2 Wasm assertions, real guide compilation/offline links,
digest-pinned clean Ubuntu install/build/export/HTTP, relocated consumer/browser
and installed LSP checks. VSIX0.0.12 is separately qualified. Evidence and retained
attempts: `build/dec25-release/readiness/qualification.json` and
[the readiness record](core-0.1-readiness-pack.md). GitHub private vulnerability
reporting is selected, pending enablement/verification before publication.
Main5575 and installed defaults are unchanged. Next proposed step: B085 final
public version/channel, compatibility-note approval and publication review;
do not start new language breadth or publish automatically.

**B082/B085 frozen SDK candidate qualification — qualified bounded gate:** Toby
authorized an isolated content-derived candidate, now
`0.1.0-dev.70e09f1d7a6b`. Exact manifest/archive installation, project
pin/update/rollback, relocated minimal/filesystem-site check/build/export,
native LSP, four native/O2 Wasm runtime profiles and six Chromium/Firefox
consumer observations pass without consumer Python/Node on PATH. Candidate
state-frame corruption/rejection and strengthened manifest guards pass too.
The [candidate record](core-0.1-sdk-candidate.md) links exact identities,
observed host versions and retained failed attempts; compact evidence is in
`build/dec25-release/B082/qualification.json`. Installed defaults, old release
assets and main5575 remain unchanged; proof listeners stopped. No new language
breadth, public version/support policy or remote publication is implied.
B082 remains partial; the subsequently authorized B085 readiness work is recorded above. Remaining: final public metadata,
compatibility/known-limits and version/channel review; B355 stays review-ready.

**B001/B084 authoring-guidance audit — qualified bounded correction:** Toby
authorized the inventory. Corrected misleading async-mutation/argument-limit
and compiler/editor summaries against current source and focused evidence;
added profile-selection guidance using existing commands. Native/O2 Wasm
mutable/compound/enum/many-argument checks, editor analysis/references,
API-link and documentation navigation checks pass. No displayed source fence,
compiler semantics or package layout changed. Remaining offline-documentation,
feedback and association gaps are ranked in [the audit](authoring-guidance-audit.md).
Evidence: `build/dec25-release/authoring-guidance-audit/qualification.json`.
No parked Blood idea or new release gate is adopted; parent items remain
partial. Next proposed task: B355's concrete 0.1 release cut-line review,
distinguishing blockers from optional breadth and already-qualified behavior.

- [ ] **B355 — LLM-first release value and Blood ideas review — in progress planning review.** At Toby's request, park all Blood ideas for a later review; none is adopted or authorized for immediate implementation. Review the remaining backlog by value toward shipping 0.1, with LLM authoring success, faster trustworthy feedback and stronger type/contract safety as the highest discretionary priorities. December29's [parked agent ease-of-use inputs](llm-first-release-review.md#december29--agent-ease-of-use-discussion-inputs-from-blood) add the supplied capability/failure, ownership/comptime, refinement/model-checking and qualified-path comparisons for later discussion, with claim verification and no adoption authorization. The [ranked research](llm-first-release-review.md) and [review-ready 0.1 cut-line proposal](core-0.1-release-review.md) now record a canonical inventory of all 116 pending IDs, bounded scope, qualitative value/cost/risk, dependencies and an ordered qualification/package queue. Existing milestones, completed history, partial parents and explicit deferrals remain unchanged. Fresh `npm test -- --release-core-only` passed with 1,806 hashed source files unchanged; evidence is in `build/dec25-release/B355/`. This is not a full-suite, new SDK or publication pass. Agreement on the cut line, version/channel and initial support policy remains outstanding, so B355 is not marked complete. Next proposed work is frozen-candidate SDK/relocation qualification under B082/B085; do not automatically resume numerical B-order or implement parked Blood ideas. See [review scope and completion checks](../roadmap/B355.md).

**Subsequent December25 authorization — B084 qualified bounded repair:** Toby asked to
resume development after saving the language comparison, now including Rust.
Select source locations for existing R001/R002 reactive repair diagnostics:
baseline getter-call and tracked-let failures returned null locations. The
existing AST provenance and guide registry now provide exact CLI/editor
positions for called names and tracked initializer expressions. Registered
checks pass included Unicode/CRLF source, text/JSON and UTF-16 parity, native
guide repairs, and unchanged prior outputs. Neighboring diagnostic and roadmap
checks pass; evidence: `build/dec25-release/B084-reactive-locations/` and
`npm test -- --reactive-diagnostics-only`. No new syntax or memory model is
adopted; B084 remains partial. B355 stays queued for the broader review; this
selection does not silently rank or authorize the rest of the backlog. The
subsequent B001/B084 authoring-guidance inventory and bounded corrections are
recorded above.

## December24 release continuation

**B009/B011 — qualified bounded release follow-up.** Existing nominal enum
record-leaf replacement now has native/O2 Wasm evidence for flat/nested awaited
and loop writes, retained snapshots, invalid ordinal/nominal rejection, stale
completion and partial nested COW capacity rollback. Static default-profile ref
handlers admit one leading checked focus followed by pure i64/bool signal writes.
Real Chromium/Firefox focus events defer until the outer export returns and join
one microtask publication; focus failure preserves an existing queued write,
and disposal cancels deferred events and unpublished writes. Unsupported action
refs now reject at their source attachment rather than generating inert clients.
Evidence: `tests/async_mutable_enum_record.py`, `tests/ref_focus_writes.py` and
companions; `build/dec25-release/`. Both parent items remain partial. Broader
values/codecs, Show/keyed/async/action refs, callback/helper/text/record mixed
operations and dynamic ownership remain gated. Reuse the existing payload COW,
binding preflight, model queue and focus FIFO after the Goose directory reviews;
no new runtime ABI, dependency migration or performance claim.


**B005/B006/B008 — bounded release follow-up.** Pure Loading fallback components
can project static `Children` markup or an explicit markup-valued prop, with
empty optional defaults and exactly-one required placement. Expansion creates
no runtime owner/state/binding metadata; caller interpolation/forwarding,
controls and impure behavior still reject. Native/O2 Wasm and both browsers
check inline metadata/HTML/state parity and source-located transactional guards.
Safe synchronous `&&`/`||` memos now retain the left dependency and select RHS
masks lazily; ten exact native/O2 Wasm observations cover nested expressions,
protected division, conservative untrack/prop/context/helper paths, queued
publication and disposal. Private one-static-owner async views also reuse
synchronous scalar-handle cleanup: pending/failure retention, equal suppression,
reverse replacement and exactly-once closed-owner disposal pass in O2 Wasm in
Chromium/Firefox. String-trigger/text cleanup and asynchronous release remain
excluded. Evidence: `tests/static_loading_children.py`,
`tests/logical_conditional_memo.py`, `tests/async_view_cleanup.py` and their
companions; `build/dec24-batch/`. Each parent item remains partial. Reuse existing
AST/COW/mask/effect/task machinery after both Goose directory reviews; no new
API, ABI, runtime graph, dependency migration or performance claim.



**B008 — private async-view string helper effects — qualified bounded increment.**
One static private owner supports bounded string triggers and synchronous
borrowed-string helper arguments, retaining the scalar/helper path. Generated
text temporaries live through each call and canonical owned-text comparison
suppresses equal Unicode/empty strings. Native SSR is effect-inert; actual O2
Wasm in Chromium/Firefox proves DOM-before-helper snapshots, retained pending
and failed views, retry, 256-byte text and disposal/late suppression. Invalid
length/UTF-8/tail images reject before effects/fetches. Existing scalar browser,
owned-string and cleanup regressions pass. Runtime comparison forwards the
existing owned-text routine; no text/wire/state layout or new authoring API.
Cleanup captures, richer values, actions/server, streaming and dynamic ownership
remain open; B008 stays partial. Evidence: `tests/async_view_string_effects.py`
and `build/dec24-three-hour/B008/qualification.json`. Libraries were rechecked;
reuse the canonical task/text/emitter foundation, no external package migration.
Source-view publication is batched.


**B005 — full signed integer literal boundary — qualified correction.** The
unary-minus path now parses its complete signed literal before rejecting the
positive magnitude, admitting `-9223372036854775808` in ordinary GSX,
standalone async functions and literal Loading fallback props. Existing ordinary
negative expression emission remains unchanged. Native and executed O2 Wasm
prove all three paths, maximum/zero arithmetic and the actual pending fallback;
below-minimum, above-maximum and oversized inputs preserve existing valid output.
Negative source locations improve where signed parsing owns the failure;
existing positive-overflow fallback locations remain honest. Reuse pinned Goose
`parse_int`, whose implementation already checks signed overflow; no new parser,
integer type, API, ABI or library migration. Evidence:
`tests/signed_i64_literals.py` and `build/dec24-three-hour/B005/qualification.json`.
B005 remains partial; source-view publication is batched.


**B004 — compound async record-field updates — qualified bounded increment.**
The existing parsed `+=` statement now accepts integer leaves of mutable flat
and nested record locals. Frame readiness, immutable snapshots and transactional
copy-on-write preserve existing `=` behavior; noninteger compound leaves reject.
Native/executed O2 Wasm and ASan/UBSan pass immediate/awaited updates, repeated
loops, distinct immutable snapshots, cancellation/stale completion, exact typed
guards and failed nested allocation preserving the mutable root, live objects
and text bytes. Prior output trees survive rejected compiles. Existing record,
whole-record and scalar mutation regressions pass. No new syntax, owner API,
runtime package, wire/state format or overflow guarantee; B004 remains partial.
Evidence: `tests/async_record_compound.py` and
`build/dec24-three-hour/B004/qualification.json`. Source-view publication is
batched with the next completed increments.

**B004 — integer `/=` and `%=` updates — qualified bounded increment.** Mutable
i64 locals and integer leaves of mutable records reuse the existing async
readiness and copy-on-write paths for division and remainder assignment. Zero
and `i64::MIN / -1` are guarded as existing `INVALID` failures before mutation;
non-i64, immutable and mismatched targets remain rejected. Record-field async
right-hand sides require `await`, while scalar readiness follows the existing
compound-assignment policy. Focused
native and executed O2 Wasm parity, including a nested invalid case, passes in
`tests/async_mutable_updates.py` using
`examples/async_records/MutableUpdates.gsx`. No general overflow, recovery, owner API
or general mutable-store contract is claimed; B004 remains partial.

**B002 — scalar RPC flush over real HTTP — qualified bounded evidence.** The
existing `FlushComponent.gsx`, generated native SSR/RPC and browser Wasm pass
through the unchanged libuv transport. Actual Chromium/Firefox verify SSR without
refetch, synchronous DOM-before-effects, retained pending views, typed POST bodies
and supersession/disposal cancellation reaching unreplied native backend requests.
The original direct-event/callback native and mocked-fetch Wasm regression also
passes. No authoring API, compiler profile or broader ownership change; B002
remains partial. Proof: `python3 tests/server_function_flush_http.py`, registered
as `npm test -- --server-function-flush-http-only`. Evidence stays in
`build/server-function-flush-http`; no production deployment, full-site rebuild,
SDK replacement or manual live-site rollout. Awesome Goose and Goose Index were
rechecked: reuse the existing typed-task, generated RPC and libuv foundations;
no dependency migration is selected. The synchronous libcurl-based goose-http
API does not supply this existing owner-aware cancellation contract.

## December23 core release order

**B002 — cancellation draining and generated-client latest qualified:** resumed
core work in website 0.1 order. Fixed single-owner refresh overwriting a retired
program before its cancellation queue drained when an event staged a changed
preview. Native and executed Wasm assert cancellation before job reuse; actual
generated client Wasm verifies ready/retained latest, two queued source writes,
supersession, disposal and an unchanged independent static sibling. Existing
source `examples/async_latest/Component.gsx` is reused. Focused proof:
`python3 tests/async_latest.py`; logs under `build/dec23-release/B002/`. B002
remains partial: dynamic ownership, general suspension, action/onSettled,
collections and broader RPC integration retain their separate gates. Source-view
publication is qualified in the B002/B004/B005 batch; no full-suite, real-browser,
SDK or remote-release claim applies to this B002 proof.

**B002 — bounded scalar RPC flush qualified:** existing direct event and static
void callback flushes now have native/generated-client Wasm evidence with real
native server bodies, strict typed POST requests, inline DOM-before-effect
publication, held input/result frames, newer input, supersession and disposal.
The fetch is controlled by the harness; no real HTTP/browser transport claim.
Source `examples/server_functions/FlushComponent.gsx`; focused proof
`python3 tests/server_function_flush.py`; log
`build/dec23-release/B002/rpc-flush-final.log`. Public/private browser module
separation remains checked. No new API or RPC codec; source publication is
qualified with the B004/B005 source-view batch.

**B004 — async loop bounds qualified:** next in the requested 0.1 order.
Qualify existing count/range syntax whose bounds resolve asynchronously,
one-time bound evaluation, retained locals, empty ranges and cancellation
before/during iteration. Pinned Goose exposes a mutable-limit mismatch: writing
zero to a three-iteration limit in the body incorrectly stops Gandr after one
iteration. A private frame cell now snapshots mutable scalar limits only;
stable bounds retain their existing cells to avoid unnecessary Wasm frame
growth. Native/executed Wasm bound proofs and saved-loop, loop-return, while
and compiler CLI regressions pass. Final source-view publication passes in
the B002/B005 batch. Logs: `build/dec23-release/B004/`. Reuse the existing frame/task runtime; do not widen
iterators, continuation owner profiles or recovery syntax.

**B005 — pure static Loading fallback components qualified December23:** in the
requested 0.1 order, no-prop components and nested static markup now expand at compile time without adding runtime
instances, fields, events, effects, bindings or owner membership. Keep stateful,
reactive, context, callback and async fallbacks rejected. The stream-output and
Errored fallback contracts stay unchanged. Equivalent inline metadata and HTML,
source-located rejection with byte-identical output preservation, native
fallback/ready HTML and actual Wasm in Chromium/Firefox all pass. Browser proof
covers held refresh, hide/reopen cancellation, disposal and completed-image
resumption without refetch or DOM writes. Loading/Show/nested Loading native
and Wasm regressions plus 15 CLI checks pass. No pending
SSR handoff, dynamic membership or fallback-error escalation claim. Source-only
staging and bounded temporary outputs replace whole-checkout workspaces.
Evidence: `build/dec23-release/B005/`; the broad B005 item remains partial.

**B005 — literal Loading fallback props qualified December23:** pure fallback
components now accept compile-time i64, bool and at most 256-byte UTF-8 string
props, including nested forwarding and string attributes. Substitution creates
static markup, preserving the same runtime metadata and state as an inline
control. Native lifecycle and actual Chromium/Firefox generated Wasm checks
cover escaping, ordinary reuse of the same component definitions, partial
completion, cancellation/disposal and completed SSR resumption without refetch.
Fifteen source-located rejection cases preserve prior outputs, including unused
oversized props and integer range failures. Existing Loading/Show/nested
regressions pass. This adds no dynamic ownership, reactive/async fallback or
fallback escalation. Evidence: `tests/static_loading_props.py`,
`tests/static_loading_props.mjs`, and
`build/dec23-release/B005-literal-props/`. The broad B005 item stays partial.

**B006 — wrapped selected-dependency masks qualified:** next in 0.1 order.
Selected masks now survive scalar unary and eager binary operators in the
default synchronous profile. Keep logical short-circuit operators, opaque
helper calls and async owners conservative; imported helper calls must not be
executed again merely to compute an active dependency mask. Reused the existing
AST call/resource guard and static masks without adding a runtime graph or
subscription API. Nine observations check exact values, eight memo evaluation
counters and opaque selector calls on native Goose, executed Wasm and the
generated client, including checked-frame resume, queued branch switches and
disposal. Conditional, owned-string-mask, async memo selector, returning-callback
and untrack native/Wasm regressions pass. The broad B006 item remains partial.
Evidence: `build/dec23-release/B006/`.

**B006 — untracked selector correctness qualified December23:** active masks
could reevaluate an untracked selector after it changed without a subscription,
skipping an update from the previously selected input and leaving a stale memo.
The mask-specific guard now preserves the conservative dependency union for
untracked expressions and live prop/context reads, including opaque calls hidden
behind props. Ordinary source/memo conditional masks remain selective. Eight
native and O2 Wasm observations assert exact values, eight memo evaluation
counters and eight DOM text bindings; two pure forwarding levels, inherited
context, helper-call counts, queued publication, SSR resume and disposal are
covered. Six existing dependency/callback/untrack regression groups pass.
No runtime graph, Value layout, wire ABI or authoring API is added. Evidence:
`tests/untracked_conditional_memo.py`, `tests/untracked_conditional_memo.mjs`,
and `build/dec23-release/B006-untracked-selector/`. B006 remains partial.

**B007 — December23 assessment, still partial:** independent implementation and
evidence reviews found no new admitted static-lifetime bug. Runtime-sized
membership must settle task/output ownership, cleanup, admission and slot reuse
together. The existing `For`/conditional guards remain; no dynamic mounting API
was introduced. See [the remaining contract](../roadmap/B007.md).

**B007 — bounded child task registry qualified:** continued with an internal
runtime seam that binds existing component handles to canonical B003 task
tokens. Reserve bounded flat child slots, retire before exclusive cancellation,
drain host commands before reuse and respect join pins. Reuse the existing
component tree and one external task scope; no second scheduler or new GSX
syntax. Native/Wasm application proof, 32-task capacity/authority rejection,
join-pinned reclamation and 80 extra memory-stable reuse cycles pass. Focused
ASan/UBSan output matches native; leak sanitizer is disabled. The canonical
26-check task conformance has native/Wasm parity and stable warm memory. The
code-only example has exact displayed-source publication. Evidence is under
`build/dec23-release/B007/`. General dynamic `For`, output replacement and effect
cleanup remain gated. [Contract](dynamic-child-tasks.md).

**B008 — scalar helper effects in a private static async view qualified:**
reuse the existing effect body emitter and async capability support namespace
for i64/bool helper arguments and triggers. Preserve DOM-before-effect ordering,
retained pending views, equality suppression and disposal. Cleanup locals,
dynamic/UI/keyed ownership and action/server/stream composition stay rejected.
Native SSR is helper-inert; actual generated Wasm in Chromium and Firefox
checks initial apply, DOM-before-helper order, held/equal refresh, failure/retry
and disposal. Source-located rejection preserves prior output bytes; the
action/server/stream negative cases first prove their helper-free controls
compile. Existing cleanup and callback-flush regressions pass. The three-file
code-only example has exact displayed-source publication. No new authoring
syntax or host effect API was introduced. Evidence:
`build/dec23-release/B008/`. Broader cleanup/ownership work remains partial.

**B009 — private async-view imported enum records qualified:** reuse the existing
nominal converters for bounded flat/nested Goose record arguments and results.
Native and executed Wasm reject malformed child handles and enum tags before
publication, and preserve prior payload objects/text on capacity failure. The
generated client restores a native SSR frame without refetch, retains pending
views, publishes cold/warm enum changes and suppresses disposed work. The
minimal DOM host is not a full-browser claim. Action/collection exclusion and
public RPC/private-code boundary regressions pass. The broad B009 item remains
partial; source publication is tracked under `build/dec23-release/B009/` and
runtime/guard logs under `build/dec23-release/B009-foreign-enum-view/`.

**B010 — computed integer keys qualified:** preserve the existing named key
function syntax and bounded row lifetimes while allowing a pure expression of
direct i64 fields, integer literals, unary minus and eager addition, subtraction
or multiplication. Calls, captures, logical/conditional expressions and richer
key operations remain outside this increment. Native/generated-client Wasm proves same-key local-state retention, reorder,
changed-key generations, distinct-record collision rollback and typed forged
frame rejection. Exact source-located rejections preserve prior outputs;
direct integer/text-key regressions pass. Evidence: `build/dec23-release/B010/`.
The broader nested/runtime-sized collection work remains partial.

**B011 — December23 assessment, still partial:** a controlled generated-Wasm
ref/focus probe observed nested event staging during the focus host call, then
publication after the outer event returned. No corruption was reproduced;
the browser attempt was inconclusive. Mixed ref/write handlers retain their
existing guard pending an explicit operation-order/reentry contract. Evidence:
`build/dec23-release/B011/assessment.json`.

**B012 — controlled number inputs qualified:** extend the existing string
value/currentTarget.value path to static `type="number"` controls in default
and private async-view profiles. The browser retains native sanitization and
min/max/step/required behavior; this adds no floating-point state type, numeric
coercion, domain validation or second binding syntax. Native SSR images and actual generated Wasm pass in Chromium/Firefox for
default and private async-view controls: string ownership, native constraint
blocking, focused property updates, keyboard input, no-refetch resume, captured
submission and disposal. Source-located JSON guards preserve prior output
bytes. Code-only source publication is tracked under
`build/dec23-release/B012/`; broader B012 remains partial.

**B013 — selected-record application evidence qualified:** existing
`signal selectedUser = users[selectedIndex]` follows the valid selected index
through reorder, owner-controlled nested drafts and replacement. Native
checkpoints and an unmodified generated Wasm client restore the same checked
frame and produce the same selected city/boolean trace. List/index invalidation
remains conservative; writes through the derived record are rejected and keep
prior generated output bytes. No compiler or store API was added. General
graphs, mutable aliases, stable-key lenses and invalid-index recovery remain
open. Evidence: `build/dec23-release/B013/` and
[the bounded contract](selected-record-projection.md).

## December22 continuous core release work

**B343 — upstream contribution tracking requested December22:** add an upstream
section to the website roadmap, initially the Goose-to-Wasm unused constant-data
fix marked **Pre PR**. The user confirms there are no other PRs to list. Keep
the actual affected backend clear, link the project and contribution background,
and do not invent a PR number or imply that the installed SDK includes the fix.
The section is live on local5575. Chromium/Firefox verify the exact Pre PR
label, project link, navigation and responsive/no-JavaScript roadmap. All eight
editor teaching files match their canonical sources after normal source-fence
synchronization. Prior website retained, staging5590 stopped; no external PR,
installed SDK or remote release was changed. Evidence:
`build/dec22-upstream-site/qualification.json`.

**B001/B055/B082/B084 — local website and isolated SDK checkpoint qualified:**
the missing/direct helper increments are live on local5575:491 routes,
201 source groups and391 verified project-file hashes. Chromium/Firefox verify
both nine-file teaching groups and routing configuration/query boundaries;
roadmap checks pass. The prior build is retained and staging5590 is stopped.
The relocated307-file SDK candidate passes27 rejection cases across20 module
codes plus native/actual Wasm checks; installed SDK is unchanged. Evidence:
`build/dec22-import-path-site/qualification.json`. No monolithic-site,
full-suite, remote-release or timing claim.

**B004/B009 — bounded helper increment qualified:** defined synchronous helper parameters and results
retain nominal fieldless enum types, including nested/zero-argument calls,
boolean/integer/text helper results and values held across two waits. Isolated
and canonical native and actual Wasm frame/owner proofs pass; invalid tags and
nominal mismatches fail without replacing valid output. Empty enum parameters
and results reject with source-located M004 while unused empty declarations
remain valid. Helper CLI, imported scalar calls and record-helper diagnostics
regressions pass. Source group `sync-enum-helpers` has private native source-fidelity
qualification for all four files; the live/installed checkpoints remain earlier.
This does not widen imported helper, external capability or RPC codecs.
Evidence: `build/dec22-release-continuous/B004-sync-enum-helpers/qualification/`.

**B004/B099 — bounded imported-enum helper increment qualified:** local
synchronous helpers call ordinary Goose helpers with nominal enum parameters
and results, including nested calls. The existing typed emitter and frame
adapter are reused; text/record gates, visibility and empty-enum diagnostics
remain. Canonical native/Wasm frame/owner execution, nominal rejection, scalar
regressions and exact four-file private publication pass. Live/SDK publication
remains separate. Evidence: `build/dec22-release-continuous/B004-imported-enum-helpers/`.

**B004/B084 — inline helper source increment qualified:** local synchronous
helpers use the existing inline enum ordinal representation while preserving
nominal source checks and bridge validation. Imported Goose enums retain
native nominal helper types. Canonical-source native/Wasm checks cover two
waits, mixed inline/imported parameters, empty-signature and distinct-type
rejection; five-file private publication passes. Root compiler refresh is
held for the parallel build qualification; live/SDK checkpoints remain earlier.
Evidence: `build/dec22-release-continuous/B004-inline-enum-helpers/`.
Duplicate inline names/members and record/enum collisions are separate B084
diagnostic work now in progress in an isolated lane.

**B338/B326 — in progress, authorized December22:** implement bounded native
route workers and compatible multi-route native build units in isolated lanes.
Start with at most four static synchronous documentation routes per unit,
retain singleton fallback for incompatible package/profile combinations, and
preserve per-route identity, source maps, schema and browser artifacts. Require
single/parallel and single/grouped parity, deterministic membership, cache
invalidation, failed-build retention and cancellation/drain checks. Reuse
existing process APIs and page-job ownership semantics. B340 frontend-prefix
reuse remains separate; no speedup has been measured for these changes.

**B312 — bounded tooling batch qualified:** paired closing component names now
participate in references and resolve queries from their closing spans, including
spaced syntax. Imported constructor field keys complete with nominal types,
UTF-16 suffix edits and Field kind in the thin editor. Default/async/async-view,
server privacy, string/comment/RHS/scope negatives, canonical teaching sources
and existing reference budgets pass combined focused checks. Rename, field-read
completion and workspace indexing remain outside this slice. Evidence:
`build/dec22-release-continuous/B312-tooling-batch/qualification.json`.
Website publication is batched with subsequent completed slices.

Implementation lanes continue in isolated source/output trees; one integration
owner brokers shared files, source freeze and publication. The workflow is
recorded in AGENTS.md under Parallel release execution. The current timing
follow-up separates a current full edit cycle from the historical7.095s total;
one current documentation route compiles GSX in51ms, native Goose/C in707ms and
validates in2ms (single warm-filesystem diagnostic, concurrent work, no speedup
claim). Evidence: `build/dec22-route-timing/report.json`.

**B084/B099 — direct helper path provenance qualified:** component, standalone
async and shared async-view imports retain their quoted path offset; missing
and absolute helper targets reuse M018 in the original importing source after
earlier imports. Error-only context restoration includes an unsaved editor
buffer; the shared path joiner and successful lookup behavior remain unchanged.
Three-profile CLI/output-preservation checks, native/Wasm correction, unsaved
LSP repair/no-write proof and module/async/editor regressions pass. Successful
emission is byte-identical across three profiles; nine displayed sources match
privately. Live/SDK refresh remains batched. Evidence:
`build/dec22-release-continuous/B084-direct-import-paths/qualification.json`.

**B084/B099 — unresolved relative helper diagnostics qualified:** missing
portable and native-header helper targets now reuse M018 at the authored path
token with offline dependency-repair guidance. Lookup order and admission are
unchanged. CRLF/Unicode provenance, retained output, successful dependency
restoration, native/Wasm canonical closure, real guide contexts and module
regressions pass. Captured successful emission is byte-identical; all9 displayed
sources match privately. Live/SDK refresh remains batched. Evidence:
`build/dec22-release-continuous/B084-missing-helper/qualification.json`.

**B082/B085/B324 — isolated installer checkpoint qualified:**23 steps pass
for local installation, two-project version pins, explicit update/rollback,
build/export, missing-version rejection and failed-download/checksum retention.
Consumer PATH has no Python/Node. The managed home and HTTP5589 are test-owned;
the server is stopped and real installed SDK unchanged. Both fixture versions
share one compiler, so historical compatibility and broader platforms remain
unqualified. Evidence:
`build/dec22-release-continuous/B324-installer-checkpoint/qualification.json`.

**B082/B085 — current scaffold and packaged consumer checkpoint qualified:**
new/check/build, no-op reuse, source/import/CSS invalidation, retained output,
symlink rejection and legacy-manifest fallback pass through checkout and the
relocated307-file SDK candidate. A restricted consumer PATH excludes Python and
Node (the test orchestrator still uses Python). Fresh native SSR and both
browsers verify count2→3, derived4→6 and imported helper8→12 with retained DOM.
The starter page now shows the actual three scaffold files, all exact in both
browsers;200 groups/380 project-file hashes match. Installed SDK and framework
behavior are unchanged. Evidence:
`build/dec22-release-continuous/B082-packaged-starter/qualification.json`.

**B084 — diagnostic contract documentation synchronized:** all27 explicitly
classified source-code strings have existing guide paths. The JSON example now
comes from an actual unknown-component rejection, including matching code/help
and source caret. Historical five-code and no-LSP wording is distinguished from
current CLI/editor behavior. This inventory does not classify every error or
qualify every branch. API links and diff checks pass; compiler behavior is
unchanged. Evidence: `build/dec22-release-continuous/B084-diagnostic-contract/`.

**B001/B055/B084 — local import-diagnostic website batch qualified:**490
routes and200 examples/377 project-file hashes are now served on localhost5575.
Chromium/Firefox verify all21 source files across the three new groups and the
routing/query guides; ten staged roadmap observations, live HTTP checks and
the normal launcher smoke pass. The prior build is retained and5590 stopped.
This uses isolated development modules; the known B099 monolithic package-alias
collision is preserved in the failed build log. No installed SDK or remote
publication changed. Evidence: `build/dec22-module-help-site/qualification.json`.

**B084/B099 — frozen module-help checkpoint qualified:** all eight focused
groups pass together. A new relocated 307-file SDK candidate verifies every
manifest hash, all20 emitted module-scanner codes across21 rejection cases,
exact offline guide bytes, preserved output, and corrected native/actual-Wasm
text execution. Compiler diagnostics run with an empty executable PATH.
Checkpoint7 retains source hashes. The installed SDK is unchanged; three source
groups await the next local website batch. Evidence:
`build/dec22-release-continuous/B084-module-help-checkpoint/summary.json`.

**B084/B099 — M020/M022 package-identity guidance qualified:** alias conflicts
and both mixed native/portable import orders retain rejection and honest null
locations while gaining offline repair links. Separate portable native/Wasm
and controlled native resource rendering return42; actual source-backed guide
contexts, output preservation, resource-contract regressions and six displayed
sources pass. Captured successful emission is byte-identical. All20 currently
emitted module-scanner code strings now have source help paths; this is not
complete compiler/type/runtime diagnostic coverage. Evidence:
`build/dec22-release-continuous/B084-package-identity/`. Local website publication
and isolated SDK candidate qualification are recorded in the latest checkpoints above.


**B084 — M015/M019 declaration/graph guidance qualified:** unsupported global
and cycle repairs pass actual guide contexts, exact helper/global/back-edge
locations and preserved-output checks. Known recursive import-token positions
now reach M019; unknown edges retain null fallback. Native/Wasm acyclic closure,
existing transitive/diagnostic regressions and eight exact displayed sources
pass. Captured successful emission is byte-identical; graph admission and
runtime ownership are unchanged. Evidence:
`build/dec22-release-continuous/B084-import-graphs/`. Local website publication
and isolated SDK candidate qualification are recorded in the latest checkpoints above.


**B084 — M007/M018 helper import guidance qualified:** portable import and
relative-path repairs pass actual guide contexts, exact helper token positions
and output-preservation checks. M018 now forwards its known path token instead
of returning a null location for non-relative imports. The canonical relative
closure executes in native/Wasm; seven displayed code-only sources match.
Captured successful application emission is byte-identical. Native-adapter
runtime and package/alias semantics are unchanged. Evidence:
`build/dec22-release-continuous/B084-helper-import-guides/`. This source group is included
in the latest local website and isolated SDK checkpoints above.

**B084/B099 — frozen combined qualification passed:** all five new diagnostic
groups pass together. The current 301-file packaged compiler also passes from a
relocated bundle, including eleven source-located rejection cases, exact offline
guide bytes, preserved output and corrected native/actual-Wasm text. Checkpoint6
retains the source inventory. Evidence:
`build/dec22-release-continuous/B084-final-checkpoint/summary.json`.

**B017/B350/B351 — requested routing documentation follow-up qualified:**
current Solid2 topic coverage now includes executable code configuration versus
filesystem discovery and the planned B351 manual route tree. Navigation,
location/history, query synchronization/validation, missing pages, guards,
preloading, data/forms/revalidation and server rendering distinguish working
Gandr behavior from remaining integration. Native/Wasm query checks, API links,
sidebar/heading checks and actual Chromium/Firefox navigation pass. The new
configuration guide is live on localhost5575. No router API was implemented.
Evidence: `build/dec22-release-site-batch/routing-documentation.json`.

**B001/B055/B084 — local website batch qualified:** 487 routes now serve the
five new diagnostic source groups and updated routing/contract documentation on
localhost5575. All 197 source groups/356 project hashes match; Chromium/Firefox
verify file switching and exact source for the five new groups, plus routing
navigation. Ten staged roadmap observations and live HTTP/browser checks pass.
The prior build is preserved and owned staging listeners are stopped. This is
local publication; the installed SDK and saved benchmark results are unchanged.
Evidence: `build/dec22-release-site-batch/`.

**B009/B099 — contract documentation synchronized:** current module/enum prose
now distinguishes default and standalone foreign enum-record adapters from the
separate authored private async-view path. December16 flat-only notes are
historical, and the four-job rich-result fixture is no longer presented as the
overall signal limit. Local website and installed SDK provenance are separate.
Compiler gates, existing native/Wasm evidence, API links and diff checks were
reviewed; no implementation change or new runtime qualification is claimed.
Evidence: `build/dec22-release-continuous/contract-docs-consistency.json`.

**B084/B099 — imported body block comments qualified:** ordinary/nested Goose
comments no longer trigger capability or brace checks. Native/Wasm fixtures
retain quoted delimiters, Unicode labels, division and two-await results; real
capabilities after comments retain M006. Unfinished comments report M005 at the
opening delimiter and preserve output. Module/diagnostic regressions and exact
nine-file code-only publication pass. The scan is in-place and limited to
imported function bodies; captured successful emission is byte-identical.
Evidence: `build/dec22-release-continuous/B084-helper-block-comments/`.

**B084/B099 — repeated imported namespace guard qualified:** M016 now rejects
at the second namespace name instead of emitting a module that Native Goose
rejects later. Same/mismatched orders, Unicode/CRLF locations and prior-output
preservation pass, together with the corrected native/Wasm package. The nine
code-only package sources are displayed exactly. Captured successful emission
is byte-identical; no scan/table, overload policy or runtime ABI is added.
Evidence: `build/dec22-release-continuous/B084-import-admission-review/`.

**B084/B308 — isolated offline package qualified:** relocated local candidate
`0.1.0-dev.f80d41494264` verifies all 301 manifest file hashes and the ten new
M001/M002/M005/M006/M009/M010/M011/M013/M016/M017 guide links. Its packaged native
compiler runs with an empty executable search path; corrected native and actual
Wasm text output pass with the bundled toolchains/runtime. Rejections preserve
prior output and report imported helper provenance. The global SDK and live
website remain unchanged. Evidence:
`build/dec22-release-continuous/B084-offline-package/`.

**B084 — M001/M002 text signature guides qualified:** portable helper input
borrowing and owned text return repairs pass native/Wasm Unicode/escaping checks,
exact helper-file token locations and byte-preserved rejection checks. Native
Goose controls distinguish valid language signatures from Gandr's narrower
bridge rules. The four actual guide fences and six code-only displayed sources
are checked. Captured successful application emission is byte-identical.
Evidence: `build/dec22-release-continuous/B084-text-signature-guides/`.

**B084/B099 — quoted helper-body data qualified:** quoted capability words,
braces and EOF markers now retain string-token semantics in the imported body
scanner. Default and standalone async native/Wasm checks cover Unicode labels,
nested blocks and two awaits; actual capability identifiers and truncated bodies
retain M006/M005 failures and prior output bytes. The four guide fences and all
seven code-only displayed sources are checked. Successful captured application
emission is byte-identical; no performance claim is made. Evidence:
`build/dec22-release-continuous/B084-helper-body-literals/`.

**B084 — M016/M017 package guides qualified:** helper namespace identity and
portable-package native metadata failures now link to checked repair guidance.
Native/Wasm corrected output and retained-output checks pass. An absent helper
namespace now anchors the helper file start rather than inheriting a caller
offset; namespace-present token locations remain unchanged. Evidence:
`build/dec22-release-continuous/B084-package-guides/`.

**B084 — M011/M013 boundary repair guides qualified:** imported record width
and portable-helper extern failures now have executable offline guidance.
Native/Wasm checks preserve nine values through a default-profile nested
record repair, verify source tokens and retain prior outputs on rejection.
The four actual guide fences pass with matched helper contexts. Existing
per-record and async shape limits remain unchanged; no native host binding is
added. Evidence: `build/dec22-release-continuous/B084-boundary-guides/`.

**B084 — M009/M010 imported-record repair guides qualified:** existing field
and empty-record diagnostics now link to offline guidance. Native/Wasm Unicode
correction, exact helper-file token locations, malformed-field rejection and
byte-identical last-valid-output checks pass. The four actual guide fences are
checked in matched imported-helper contexts. Successful model/client/manifest
output is unchanged by the help mapping for the captured input. Evidence:
`build/dec22-release-continuous/B084-record-guides/`. Source examples are
code-only; live publication is batched with subsequent source changes.

**Local website checkpoint — December22:** a cached 481-route native/Wasm
website build now serves the updated roadmap, benchmark history/plans and
source examples on localhost5575. Candidate HTTP checks and focused
Chromium/Firefox source-viewer and roadmap checks pass; the earlier SDK15 site
build remains available for rollback. This local publication does not replace
the SDK, rerun benchmarks or publish the repository externally. Evidence:
`build/dec22-website-update/`.

**B009 — scalar enum async-view signal repair:** awaited and immediately ready
fieldless enum results now validate ordinal cells before mapping them to nominal
state values. App and Shell checks execute native owners, portable Wasm owners
and the actual browser bridge, including forged tag rejection, retained prior
views, held refresh and disposal. No State/wire ABI or storage is added. Evidence:
`build/dec22-release-continuous/B009-scalar-enum-signals/`. Broader enum-record
foreign adapters and public RPC combinations keep their separate profile gates.

**B084 — imported helper parameter diagnostics:** repeated parameter names,
including repeated `_`, now report M008 at the earliest repeated source token.
Native/Wasm checks preserve the original parameter order; malformed declarations
preserve prior output bytes. The scanner sorts temporary indices rather than
changing stored signatures. Evidence: `tests/imported_parameter_names.py` and
`build/dec22-release-continuous/B084-enum-declarations/qualification/parameters-regressions/`.

**B026 — bounded mixed-load progress qualified:** the real native chunked
transport serves eight short requests while a busy producer makes progress and
a second reader remains parked. Output stays bounded, disconnects release
operations/bytes, and subsequent admission succeeds. Evidence:
`build/dec22-release-continuous/B026-scheduler-fairness.json`. This does not
close broader fairness/tail-latency measurement or establish CPU preemption.

**B312 — constructor field navigation qualified:** compact per-field origins
and existing AST slots provide hover/definition for imported constructor field
names in default, standalone async and shared async-view inputs. Exact UTF-16
ranges, reordered initializers, empty-result negatives and the canonical tooling
source pass. Origin capture advances linearly across fields; no AST layout or
application emission changes are introduced. Evidence:
`build/dec22-release-continuous/B312-field-navigation/qualification/` and
`B009-foreign-enum-records/emission-stability.json`.

**B084/B308 — imported-type repair guides:** M004 and M026 point to offline,
version-matched guidance using the existing package documentation directory.
Unknown constructor/empty enum diagnostics and profile-boundary rejection
checks retain source provenance and previous outputs. This source increment
awaits the next SDK publication; SDK15 remains unchanged.

**B009 — source-qualified foreign enum-record adapters:** standalone imported
Goose helper calls map nominal enum members to checked ordinal cells in flat
and nested records. Native/executed-Wasm checks cover two awaits, cold/warm
conversion, exact Unicode result, independent invalid tags, complete prior
payload preservation on capacity failure and collision-free indexed text
names. Five affected import/enum-record regressions and exact three-file
code-only native publication pass under
`build/dec22-release-continuous/B009-foreign-enum-records/`. The private static
async-view extension is integrated with focused owner proof in progress; actions,
collections and public RPC remain excluded. No runtime storage or State/wire ABI
is added; no throughput claim is made.

**B009 — authored async-view enum fields and B010 enum row-data publication:**
the private async-view authored record path is qualified by direct App and
Shell native/Wasm checks, including invalid root and nested payload rejection.
The four-file code-only source group is published with exact first-source and
project-file hashes under
`build/dec22-release-continuous/B009-enum-fields-view/publication/`; this does
not claim a live preview or broader multi-owner async-view support. B010's
existing keyed enum-row data proof and code-only publication are recorded as a
documentation/publication update, not a new keyed implementation; integer keys,
row identity and the bounded list contract remain unchanged.

**B084 — M008/M012 imported declaration guards and repair guides:** duplicate
imported record fields and enum members report M008, while duplicate qualified
enum/record declarations and generated imported/authored record-name collisions
report M012. The focused checks
`tests/imported_enum_members.py` and
`tests/imported_type_redeclarations.py` pass with native/Wasm enum ordinal
preservation and source/output-preserving diagnostics. The guides are
`docs/diagnostics/GANDR-M008.md` and `docs/diagnostics/GANDR-M012.md`; enum
declaration order remains an explicit ordinal/ABI constraint, not a repair by
reordering. This is bounded diagnostic guidance, not a function-overload or
workspace-index feature.

**B084 — source-qualified empty enum diagnostics:** unrepresentable imported
frame signatures now report M004 at their declared helper type instead of an
internal index error. Unused empty enum declarations remain valid metadata,
and generated empty membership checks are explicit false predicates. Exact
JSON positions, independent direct/nested signatures, unchanged prior outputs
and a generated native smoke pass in `tests/empty_imported_enum.py`. Evidence:
`build/dec22-release-continuous/B084-empty-enum-repro/qualification/`.

**B084 — source-qualified diagnostic repair:** unsupported synchronous local
record helpers now reject at the authored operation instead of reaching an
internal expression-index error. Exact source locations, Unicode columns,
last-valid output preservation and the supported async repair pass in
`tests/sync_record_helper_rejection.py`.

**B009 — source-qualified nested imported results:** default synchronous,
standalone async and private async-view helpers copy nominal nested records and
bounded UTF-8 into owned storage. Native/executed-Wasm checks cover retention
across suspension, exact default HTML, malformed UTF-8 and transactional payload
rollback. Public nested RPC signatures remain rejected. Evidence:
`tests/async_nested_imported_results.py` and
`tests/async_nested_imported_view.py`.

**B004/B099 — source-qualified scalar imported calls in local helpers:** local
synchronous helpers in async functions may call all-i64/bool Goose signatures,
including nested calls and branches. Native/executed-Wasm execution across two
awaits returns55; arity/type and richer imported-signature rejection pass in
`tests/async_sync_imported_scalar.py`.

**B009 — source-qualified imported record enum fields:** the default profile
combines nominal fieldless enums with ordinary Goose record helper arguments
and results. Existing typed field conversion needs no emitter/runtime change.
Native and executed-Wasm exact updates, malformed enum frames with zero host
publication, nominal mismatch and async-profile rejection pass in
`tests/imported_enum_record.py`; the prior local enum-record regression also
passes with its nominal imports resolved. Evidence:
`build/dec22-release-continuous/B009-enum-record/qualification/`.
Async, actions, collections and public RPC admission remain outside this slice.

**B312 — source-qualified imported record navigation/completion:** exact member
spans and declaration metadata provide hover/definition on record constructors,
without growing AST nodes. Constructor completion uses Struct items, nominal
fields and full-token UTF-16 edits. Default and supported async-input proofs,
private-alias exclusion with a public positive control, existing function/ref
regressions and the thin VS Code provider pass. The six-file code-only editor
group has exact native-rendered source/hash verification. Evidence:
`build/dec22-release-continuous/B312-record-navigation/`. No workspace-wide
index/rename, record references or Goose overlay indexing is implied.

**B084 — source-qualified unknown record diagnostics:** an unknown qualified
record literal now reports M004 at its final type token, with the defining-module
and declared-name repair. CRLF/Unicode locations, canonical bad/correct sources
and byte-identical last-valid outputs pass in
`tests/unknown_imported_record_diagnostic.py`.

**B099 — source-qualified private type-value guard:** component/shared record
constructors and enum member reads cannot use server-private imported types.
The retained before-repro accepted the component record and generated browser
enum code referring to an omitted private import. Independent source-located
rejection/output-preservation checks, a valid public browser-root check and
server-private acceptance now pass. Existing record RPC, enum native/Wasm and
helper privacy regressions pass. Evidence:
`build/dec22-release-continuous/newguards/qualification/`. General type export
and annotations remain outside this narrow guard.

**B009 — source-qualified standalone async enum-record fields:** canonical
ordinal cells and generated membership checks preserve nominal field types
across arguments/results, two awaits and copy-on-write updates. Native/executed
Wasm verifies Unicode/ordinal JSON, direct codec roundtrip, invalid tags and
malformed host arguments. Nominal mismatch and excluded profile/foreign-adapter
gates reject. Existing nested-codec/record-parameter regressions and the exact
three-file code-only publication pass. Evidence:
`build/dec22-release-continuous/B009-async-enum-fields/`. Foreign enum-record
adapters, async-view/actions/collections and public RPC remain excluded in this
checkpoint; no new State ABI or JSON representation is introduced.

The eight affected compiler/runtime regressions pass on one frozen source batch
under `build/dec22-release-continuous/qualification/`. Three source-backed
code-only example groups pass generator, private native rendering, exact displayed
first-source and all12 project-file hash checks under
`build/dec22-release-continuous/publication/`. Parent items remain
partial; this source session does not replace SDK15, run benchmarks or claim a
full website/full-suite qualification. Work continues until interrupted with
three agents. B017 was reviewed at pickup but remains in0.2; this run retains
0.1 Core Language scope.

## December22 current-release source session

**December22 diagnostic follow-up under B084:** the B016 signature-guard proof
also encountered an internal expression-index error when a synchronous private
helper constructs a nested record literal. That helper subset is unqualified;
it should produce a source-located unsupported-use diagnostic. The passing
positive instead uses a private async nested-record helper. The observation is
retained in `build/dec22-core-session/B016-signature-guard/qualification/rejection.json`.
This newly observed diagnostic repair is deferred beyond the timed session;
it is not an implemented capability or a reason to admit another wire shape.

**December22 current-release session — source qualified.** Three parallel workers progressed in backlog order from B002, with dependent lanes on separate items. B002 now has owner-aware async-view event/return scopes and static void callback flushes; B004 has signature-derived argument storage and transactional nested record field assignment; B005 composes direct Show membership with Loading/Errored/Reveal and coherent same-owner error retirement; B006 accepts static synchronous memo selectors without restarting unchanged selected work. Combined native/Wasm, relevant sanitizer, real-browser and exact-source publication checks pass in `build/dec22-core-session/qualification/` and `B005-boundaries/qualification/`. B009 nested imported arguments pass native/Wasm in default and standalone async code, including owned Unicode text, collision-name paths and malformed payload rejection without payload-budget growth. B010 direct UTF-8 keys pass native/Wasm, integer compatibility and Chromium/Firefox checks for retained DOM/local state, renamed generations, duplicate rejection and malformed-frame rejection. Browser-fixture Unicode serving and row-order assumptions were corrected; failed attempts remain alongside the final pass. The ten new code-only source groups pass exact displayed-source/project-file hashes; the final two-group aggregate uses13 instances. B009/B010 evidence is under `build/dec22-core-session/B009-B010/`. B011–B016 remaining acceptance/contract gates are documented; broad parents stay partial. The final B016 correctness fix rejects nested public signatures before emission and directly binds decoded argument arrays; four rejection/preservation checks plus flat-record, enum and context native/Wasm checks pass in `B016-signature-guard/qualification/`. Broad parent acceptance remains open: dynamic collections/ownership, richer recovery and general dependency graphs still need their own contracts. The session stopped admitting new items at07:56:35 UTC and continued to finish the already-open B016 fix. The benchmarks history/planned-work request is tracked separately as B354 below. No clean website rebuild, benchmark rerun or SDK replacement is part of this source session.

## December21 source increment

**B312 Find References — bounded source slice qualified.** Standard native LSP and the thin VS Code client now return component opening-tag and imported helper-call locations within the analyzed source/import closure, with exact UTF-16 ranges, physical deduplication and optional declarations. Default GSX, standalone async and shared async-view inputs pass focused protocol checks;512 locations succeed,513 and a separate oversized byte result return an explicit request failure. Active/queued cancellation, stale editor versions, shifted imported GSX overlays and unchanged fixture inventories are verified. The four-file code-only example, catalog association and editor guide use actual authored sources. Existing14 LSP checks pass; a small positive example generates byte-identical application output. Evidence: `build/dec21-lsp-references/`; [contract](lsp-references.md). SDK15 remains live unchanged; no full site/SDK build, listener or Git write was needed. Paired closing tags, unrelated workspace consumers, ordinary Goose overlays and rename remain outside this slice; broader B312 stays partial.

**SDK15 local publication checkpoint.** The batched compiler/runtime changes now ship in immutable private SDK `0.1.0-dev.0666ae567536`; the local site on5575 serves462 routes, including the async helper and async-view while source groups. Installed consumer new/check/build/export, standalone and async-view native/Wasm execution, completion and incremental edits pass outside the checkout. Chromium/Firefox verify the changed source groups, framed activation and refs; all four SDK download assets match their hashes. The development build reused all462 GSX outputs and257 Wasm artifacts from the preceding build attempt; the new state protocol required new native page modules. SDK14 remains recoverable;5590 is stopped. Evidence: `build/dec21-core-publish/`. The initial whole-site static host attempt failed on conflicting `messages`/`people` aliases across independent examples; isolated development modules are qualified, and broader static package composition remains B099 work. No clean build, full test suite, public deployment, Git mutation or global SDK installation was performed. Earlier source-only checkpoints below describe their status before this publication batch; broad parent items remain partial.

**B004 async-view cooperative continuations — bounded source slice qualified.** Both owner emitters route claimed job identities through existing browser later-turn timers and one aggregate native timer. Native/Wasm and Chromium/Firefox checks cover no-refetch activation, coherent refresh, replacement/disposal and stale work; real HTTP checks exercise two pending owners, unrelated timer progress, disconnect cleanup, timer deduplication and a single503 after immediate/later timer refusal, with the old deadline canceled before reply. Standalone, action and typed-RPC regressions pass; actions/server-function yielding remains gated. The source-backed three-file example and code-only catalog/reference group are ready for the next publication batch. Evidence: `build/dec21-async-view-yield/`, `build/while-view-http/report.json` and `build/dec21-async-view-publication/`. No full website build, SDK package or public release was performed. Broader B004 remains partial.

**B312 imported-helper completion qualified.** Existing imported signatures supply bounded member suggestions for `helpers::ad` and `helpers::`, with full-token UTF-16 edits, nominal type labels and private server-import filtering. Default GSX incomplete bodies and async-view incomplete component tags are covered; actual async function inputs retain valid-profile analysis requirements. Three focused canonical commands pass in `build/dec21-helper-completion/`, including nested attribute expressions and fragment/void/plain-text boundaries. Broader expression completion, unsaved Goose helper overlays and incomplete-import recovery remain open. [Contract](lsp-imported-completion.md). No application, website or SDK build was needed for this editor increment.

**B004 standalone pause guard qualified.** Once generated CPU work yields, ordinary service, clock updates and valid external completions cannot restart it before the host drains and resumes its continuation. The native/Wasm probe observes paused CPU values both before and after queue drain, then completes concurrent fetch/CPU work; cancellation, the existing while/capacity checks and affected async-view/action regressions pass. Evidence: `build/dec21-async-yield-guard/`. The subsequent async-view increment above reuses this guard; actions/RPC remain gated. No SDK or website rebuild was performed.

**B084/B312 diagnostics and imported-helper navigation — bounded source slice qualified.** Async argument-type and arity failures now name the function, argument/count and nominal expected/received types, with M023/M024 repair guides checked in the actual async profile. Imported Goose helper calls expose compiler-owned hover signatures and exact definition ranges in default GSX, standalone async and shared async-view inputs, including whitespace/line comments and non-BMP UTF-16 positions. Five minimal canonical commands pass in `build/dec21-core-next/root-checks/report.json`; all generated application files remain byte-identical across four positive profiles. No application, website or SDK rebuild was needed. Broader diagnostics and semantic editing remain open. [Navigation contract](lsp-imported-functions.md).

**B051 existing task bounds verified; release scope pending.** The same native/Wasm proof exercises full-capacity joins in both slot orders, rejected admission without corrupting existing tasks, failed-admission propagation, cancellation and stale/foreign identities. Supported joins only reference existing tokens and cannot construct a wait cycle. Whether a new dynamic wait-edge API belongs in0.1 is awaiting the project's decision; this evidence does not close B051 or claim host liveness. [Proof and limits](task-admission-bounds.md).

**B099 component privacy follow-up qualified.** Direct component references to a server-only imported helper now reject before emission; CLI and editor profile preparation share the same private-import boundary. The actual regression previously generated an unresolved private call in the browser model. Focused CLI/native privacy and async-profile LSP checks pass in `build/dec21-component-import-privacy/`; public server-function indirection remains accepted. No website or SDK rebuild was needed.

**B004/B099 portable Goose helper imports — bounded source slice qualified.** Existing import syntax now works inside standalone async functions and shared async-view functions, preserving nominal scalar/enum/text/flat-record types and owned values across waits. Native/Wasm execution, actual async-view no-refetch resume/refresh/disposal, exact raw dependency fingerprints and helper-only schema invalidation pass. Private server helpers stay behind public server functions and are excluded from browser model/task/client output; explicit and implicit shared access rejects. Local synchronous GSX calls, actions, shared RPC helper calls and general layout/import visibility remain open. All four minimal canonical commands pass in about nine seconds, including existing enum RPC, action and async-editor regressions: `build/dec20-async-imports/root-checks/report.json`. The source examples, Reference entry and code-only catalog group are ready for the next publication batch; SDK14 and the running preview remain unchanged. [Contract](async-module-imports.md). B004/B099 remain partial; no full-site build, SDK package or public release was performed.

## December 20 verified increments

These are bounded additions; their broad parent items remain pending.

The SDK14 batch is live locally on5575:460 routes and115 pending roadmap articles. Chromium and Firefox pass the roadmap, exact-source and interactive-demo checks, including the new code-only while viewer and two-file resource example. Twenty-five combined compiler/runtime/resource/editor commands pass against unchanged source. The immutable 285-file SDK passes new/check/build/export, native/Wasm while execution, existing async-view resumption, completion, formatting and twenty-one cancellation cases outside the checkout. Evidence: `build/dec20-controls/verification-final.json`, `checks/report.json`, `sdk14-consumer/proof.json`, `sdk14-proof.json` and `sdk14-legacy-async/report.json` in that batch. Private VSIX0.0.12 download integrity passes. No Git push, public deployment or global SDK installation was performed. SDK12b/13 evidence remains retained in its original batches.

**Qualified — bounded B004/B050/B312 increment.** The project accepted cooperative scheduler yielding and bounded resource inspection on December20. Standalone `--async` lowers ordinary while loops, yields long while/count loops through bounded owner-checked continuation work, and resumes on a later browser/native event-loop turn. Native/Wasm proofs cover control flow, awaited locals and predicates, capacity failure and stale work; a real native HTTP fixture exercises two pending CPU programs, an unrelated timer and disconnect cleanup. Async-view/actions while loops remain explicitly rejected, and arbitrary synchronous helpers/native calls are not preempted. The `inspect` role reads a live nominal handle into an integer or boolean without consuming it, preserving aliases and cleanup; proofs include repeated reads, abandonment/failure, shared nominal operations and invalid uses. General borrowing, transfer and async cleanup remain open. Cross-review corrected alias-inflated cleanup metrics and stale fetch dispatch before clock advancement. Native LSP cancellation covers active and queued typed request IDs. These are bounded increments; their parent items remain open.

**B312 source increment integrated:** ordered incremental UTF-16 document edits preserve CRLF/non-BMP boundaries, atomic rejection, client versions and imported-root rechecks; full replacements remain accepted. The compiler-only rebuild and focused native incremental/basic-LSP checks pass in `build/dec20-lsp-incremental/checks/report.json`. No new SDK or website build was made for this edit; SDK14 retains its previously qualified full-document sync behavior. Broader B312 semantic recovery/navigation remains open.

**B009/B084 typed activation safety integrated in source:** native fixed-State producers emit Goose-framed images, and all three generated GSX client profiles verify bounds, framing, cardinality and model validity before assigning state or activating behavior. Invalid enum tags now return a checked failure instead of trapping; owned UTF-8 and schema rejection, actual bridge events, refs and nested async resumption pass the five minimal canonical checks in `build/dec20-state-frames/root-checks/report.json` (about seven seconds). Worker proofs retain native/Wasm byte parity, keyed generations, stores, async publication, actions and native route handoff. The small stock project reused all seven GSX route compilations and both Wasm artifacts (2.62s); `stock-probe/report.json` in the same batch records native SSG to actual Wasm/bridge activation. No SDK packaging or website rebuild was performed for this source increment; SDK14 still uses its separately qualified raw GSX protocol. Separate handwritten legacy interop profiles remain matched and unchanged. This fixed-image safety foundation supports B019, but general variable-size/framework resumption stays in0.2; broad parent items remain open.

**Build and validation cadence — December20, explicit project direction:** make small changes and try the minimal incremental build first. Keep the existing preview project and its page/module caches. Fall back to a full rebuild if the minimal build fails or produces evidence of stale results. Use the changed capability's focused checks and affected regressions during implementation; batch SDK packaging and website publication across completed increments. Broader browser/article sweeps belong at explicit publication/release checkpoints, rather than every small edit. Reuse passing evidence only when its exact inputs remain unchanged.

- **B011 — inherited returning projections:** the default synchronous profile now accepts a pure returning callback through `from (...)`, checks its input and result signatures, and preserves its declaring owner's dependencies. Native and executed Wasm checks verify nearest-provider shadowing, no initial text writes on resume, captured updates, disposal and same-shaped nominal enum result rejection. Keyed and asynchronous returning context remain rejected. [Contract](returning-context-callbacks.md); `python3 tests/returning_context_callbacks.py`. Source integration, installed SDK12b qualification and Chromium/Firefox live previews pass; published locally on5575 with the December20 batch.
- **B002 — keyed callback flush scopes:** verified generation ownership before and after synchronous drains, including return-valued/nested scopes, row retirement during publication and a caller-tail write rejected after retirement. Native and executed Wasm check row identity, DOM-before-effects and stale-event rejection; the public example disables unsafe list-index controls. [Contract](keyed-callback-flush.md); `python3 tests/keyed_callback_flush.py`. This remains bounded synchronous ownership; installed SDK12b and Chromium/Firefox previews pass and are live locally on5575.
- **B312 — explicit completion replacement edits:** verified compiler-owned LSP `textEdit` ranges use original-source UTF-16 coordinates and replace the full current tag/attribute token, including its suffix after the cursor. Twenty native completion checks, fourteen LSP checks, query-failure checks and the full private editor suite pass (thirteen highlighting, sixteen formatter and seven LSP checks). The thin client maps ranges without introducing another parser or relaxing diagnostics; ranges are computed once per request. Private VSIX 0.0.11 and download assets are packaged and checked. [Contract](editor-completion.md); `build/dec20-completion-edits/checks/report.json`. The installed SDK passes the same twenty completion checks; private VSIX downloads and the verified website batch are live locally on5575.
- **B011/B002 — callback entry-value snapshots:** confirmed and fixed generated-expression replay across an internal flush: the retained SDK11 reproduction changes count to1 and incorrectly captures1; the fixed compiler captures the invocation-entry0. Native and executed Wasm verify scalar, owned/literal multibyte text, records, two calls in one event, returned flush values and disposal. A pre-write invalid-preview guard is emitted, but no separate reachable invalid-`latest` argument fixture is claimed. [Contract](callback-argument-snapshots.md); `python3 tests/callback_argument_snapshot.py`; `build/dec20-callback-snapshots/baseline-comparison.json`. Thirteen combined callback/context/completion checks now pass in `build/dec20-finalize/checks-fixed/report.json`, including boolean callback coverage. The full website prerequisite pass caught an integer-cell/boolean-expression regression; SDK12 was retained as rejected. Corrected SDK12b passes installed new/check/build/export, typed-checkbox builds, full website prerequisites and Chromium/Firefox interactions; the batch is live locally on5575. Combined evidence: `build/dec20-finalize/verification-final.json`.

- **B011 — imported-enum projection results:** pure returning callbacks may return a nominal imported fieldless enum. Native SSR, executed Wasm resumption with no initial DOM writes, captured parent dependencies, equality suppression, disposal, manifest/LSP signatures and nominal result mismatch are verified. [Contract](returning-enum-results.md); `python3 tests/returning_enum_result.py`.
- **B050 — shared adapter operation dispatch:** consuming and cleanup operations select the actual nominal resource argument, independently of declaration order; zero-argument issuers and one-argument consumers may use Goose arity overloads. Ambiguous consume/cleanup roles reject. Analysis retains the sixteen-binding allowance per contract without counting foreign-contract cleanup. Native and executed Wasm proofs cover both orders, overloads, cleanup and rejection. [Contract](resource-contracts.md); `python3 tests/resource_shared_dispatch.py` and `python3 tests/resource_contracts.py`. Borrowing, transfer and asynchronous cleanup remain open.
- **B084/B312 — oversized editor diagnostic records:** collect full excerpts while they fit the bounded response; otherwise retain a compact diagnostic with trusted UTF-16 location and repair guidance. A 600 KiB included source line and malformed UTF-8 prefix are covered without fabricating related-file ranges. CLI format-1 retains its full excerpt and fail-fast behavior. [Contract](lsp-multiple-diagnostics.md); `python3 tests/lsp_diagnostic_budget.py`. The thirteen combined compiler checks pass in `build/dec20-post-ui-core/checks/report.json`; the verified SDK11 batch was published locally and is now superseded by qualified SDK12b.

- **B011 — imported-enum returning projections:** pure synchronous projection inputs now include nominal imported fieldless enums. Native and executed Wasm checks cover captured scalar updates, same-shape nominal mismatch, no-refetch image resumption, equal suppression and disposal. Uses the canonical server-enum helper. [Contract](returning-enum-projections.md); `python3 tests/returning_enum_projection.py`.
- **B050/B084 — duplicate issuer diagnostics:** reject a zero-argument adapter issuer declared for two nominal resources, naming the operation, both resources and the supported distinct-issuer fix. Existing native/Wasm resource regressions pass. This does not add borrowing, transfer or async cleanup. [Contract](resource-contracts.md); `python3 tests/resource_contracts.py`.
- **B084/B312 — multiple unknown prop names:** reachable declared components reuse their normal prop metadata for bounded GSX002 collection, including callbacks and named Children. Included-file provenance and a repaired source's ordinary CLI compilation are verified. General parser/type-error recovery remains pending. [Contract](lsp-multiple-diagnostics.md); `python3 tests/lsp_multiple_props.py`.

- **B009/B011 — record-input returning projections:** synchronous pure callbacks can accept a declared nominal record and return integer, boolean or owned text. Native and executed Wasm checks cover captured parent dependencies and nominal mismatch rejection. [Contract](returning-record-projections.md); `python3 tests/returning_record_projection.py`.
- **B008/B009 — imported enum effect triggers:** native SSR remains inert; executed Wasm checks changed/equal triggers, DOM-before-effect ordering and disposal. The checked framed restore path rejects malformed enum tags before DOM/effect publication and returns a typed resume failure. [Contract](enum-effects.md); `python3 tests/enum_effect.py`. The older raw-image trap is retained there as historical evidence, not a current behavior claim.
- **B084/B312 — multiple definite unknown-component diagnostics:** parsed reachable markup can yield up to 64 source-aware diagnostics within a response budget, including included files and markup-valued props. General parser/type-error recovery remains open; CLI format-1 behavior stays fail-fast. [Contract](lsp-multiple-diagnostics.md); `python3 tests/lsp_multiple_diagnostics.py`.
- **B009 — direct nested async codec qualification:** generated codec helpers round-trip owned UTF-8 in native and executed Wasm and reject malformed shapes. Low-level helpers retain intermediate allocation on a later decode failure; transactional rich extern-result decoding is not demonstrated by the scalar-extern fixture. [Evidence boundary](nested-async-record-codec.md); `python3 tests/nested_async_codec.py`.

## Next work: executable documentation and core semantics

- [x] **B061 — Browser preconnection timeout handling.** Fixed December 8 after an intermittent preview “request deadline” report. Reproduced an unsolicited HTTP 504 after 1.5 seconds on a TCP connection with no request bytes. The native transport now silently expires unused admission after 10 seconds, starts the absolute request deadline on the first received byte and never extends it for later partial headers. Added a separate `idle_timeouts` metric. [30 reactor checks](../../results/reactor-checks.json), [30 ASan/UBSan checks](../../results/reactor-sanitizer-checks.json) and [29 browser/site checks](../../results/site-checks.json) pass, including delayed browser-style preconnections and silent bounded idle cleanup. Preview restarted on 5575; live idle reproduction no longer receives unsolicited HTTP, and the landing page returns HTTP 200. [Deadline contract](server-architecture.md).
- [x] **B060 — Component-authored document metadata — static first slice.** Implemented December 8: removed all three route `.meta.json` sidecars and authored `Title`/`Meta` in the GSX pages. [Goose compiler collection](../../src/compiler/head.goose) emits a separate escaped head fragment and manifest metadata, supporting static title overrides and Meta name/property identity deduplication across components without body nodes/bindings. The route generator reads compiled metadata, supplies absent-title fallbacks and rejects obsolete sidecars. [Contract/limits](document-head.md), [17 compiler/native checks](../../results/head-checks.json), [23 route/build checks](../../results/route-checks.json), [29 HTTP/browser site checks](../../results/site-checks.json); full regression suite and 12 editor checks pass. Metadata edits now rebuild the containing GSX page. Reactive metadata, lifecycle restoration, grouped/richer head components and streaming publication remain follow-ups with B004/B007/B017/B020. Existing sidecars contained no routing behavior; typed route configuration/preloads remain B017 work.
- [x] **B059 — Reusable GSX formatter and VS Code Format Document support. Completed December 10.** [Goose layout engine](../../src/lib/formatter.goose) and [CLI](../../tools/format.goose), launched by `scripts/gsxfmt`, format named files or stdin and support check mode, indentation settings and atomic source writes. Preserve lexical tokens, comment/literal bytes and compiler-normalized template text; verify stable output before any write, with conservative spacing fallback. [Contract](formatting.md), [source-backed tooling example](../../website/routes/examples/formatting.gsx), [22 formatter checks](../../results/formatter-checks.json), [same suite under native ASan/UBSan](../../results/formatter-sanitizer-checks.json), 49-source idempotence corpus and five compiler-profile equivalence cases pass. VS Code extension 0.0.2 is packaged and installed in the existing Remote profile; its thin GSX provider uses stdin without a shell, honors workspace trust, cancellation/timeout and stale edit guards. [14 adapter checks](../../results/editor-formatting-checks.json) use the real tool with a mocked VS Code API; [13 real TextMate checks](../../results/editor-highlighting-checks.json) and all [48 site checks](../../results/site-checks.json) pass. This is structural formatting, not a language server/full syntax or type validation; native Goose formatting remains upstream. No declaration-column alignment, range or Markdown-fence formatter is claimed. The normal prototype workflow includes formatter checks; the public explorer now has fourteen sources/twelve previews. Historical December 8 work manually formatted the four site components; [that evidence](../../results/site-formatting-checks.json) is retained. [Installation verification](../../results/editor-formatting-installation.json).

December 11 B059 follow-up implemented: multiline mixed-content closing tags now align with their opening tags (landing Counter). `--print-width 40..240` defaults to 80, counts indentation and wraps attributes, argument lists, statement blocks and binary continuations at safe breaks. VS Code 0.0.5 exposes `gsx.format.printWidth`. Literal/comment/prose bytes may exceed the target; significant text spaces are preserved. Canonical example/snippet sources were formatted without display-only copies. Twenty-eight native formatter checks and the same suite under ASan/UBSan pass over 90 authored GSX sources; 17 editor-adapter and 13 TextMate checks pass. Focused site publication checks verify exact source, resumed Counter behavior and mobile fit. Full suite remains deferred.

December 19 B059 layout follow-up: keep a single attribute beside its tag name,
independent of child prose width; retain nested layout inside structured values.
Reindent existing multiline paragraph text and include opening-tag line breaks
when aligning closing tags. Preserve significant inline text spacing and the
formatter's token/text-equivalence and idempotence guards. Evidence is recorded
under `build/formatter-review`; historical results remain unchanged.
- [x] **B058 — VS Code TextMate support.** Implemented December 7 in [editors/vscode](../../editors/vscode/README.md): theme-compatible GSX/Goose grammars, file associations, comments/brackets, basic indentation and fenced Markdown highlighting. A private, declarative VSIX was originally packaged and installed in the existing VS Code Remote profile; installed contributions/grammars were verified against the tested sources. The current renamed package uses `gandr.gsx`. [12 real TextMate/Oniguruma checks](../../results/editor-highlighting-checks.json), including 29 actual GSX/Goose corpus files, pass. [Installation evidence](../../results/editor-installation.json). This is lexical editor support; language-server diagnostics/completion/semantic signal classification remain later work.
- [x] **B057 — Goose/GSX syntax highlighting.** Implemented December 7 in [syntax.goose](../../src/lib/syntax.goose): escaped lexical tokens for Goose/GSX, plain GSX child text, expression/tag distinctions and Goose/GSX fences in raw Markdown views. Literal `<code class="language-gsx">` examples are highlighted at GSX compile time; native source views use the same lexer. No browser highlighting dependency or lexer in Wasm. Example selection switches static highlighted blocks using existing signals. [Usage/limits](../../src/lib/README.md), [11 lexer checks](../../results/highlight-checks.json), [23 site checks](../../results/site-checks.json) across Chromium/Firefox with no-JS colors, exact source preservation and unchanged activation behavior; 41 compiler checks and eight CLI checks also pass. Preview rebuilt/restarted on 5575 and highlighted landing/docs/source responses verified. This is a presentation lexer, not syntax validation, a Markdown document renderer or editor grammar.
- [x] **B056 — Coordinated local port block.** Implemented December 7: `config/ports.json` configures reactor/site 5575, original prototype 5576, fixed tests 5577–5589 and alternate 5590 within reserved 5575–5599. Native constants are generated, servers reject out-of-block listeners, test suites read the JSON and native load tests no longer bind arbitrary ephemeral ports. All 493 regression checks passed on assigned ports, including four registry/configuration safety checks. After approval settings were corrected, the shared local port-inventory reservation was applied and verified; the collision-checked updater now reports an exact match. Persistent preview started on 5575 and `/`, `/docs` and `/site.wasm` each returned HTTP 200. [Port guide](ports.md), [updater](../../scripts/register-local-ports.py).
- [x] **B055 — Landing site built in GSX.** Implemented December 7: the original `website/Site.gsx` compiled with `App` and `Docs` roots (subsequently split into [route files](../../website/routes/index.gsx) and [shared definitions](../../website/components.gsx) by B017); native Goose serves `/`, `/docs` and escaped `/source` views, generated Wasm runs the live counter/derived value and example selector. Added semantic content/navigation tags, selected ARIA attributes and validated literal href support, with four rejection checks for unsafe/unsupported links. Working behavior and async design sketches are labeled separately. [21 site checks](../../results/site-checks.json) verify Chromium/Firefox, no-JS SSR, zero initial activation writes, keyboard skip navigation, internal links, source escaping and 320–1440px layouts; all 489 regressions pass. [Site guide](../../website/README.md), [desktop preview](../../results/site-chromium-desktop.png), [mobile preview](../../results/site-chromium-mobile.png). Final site Wasm: 30,305 bytes raw / 16,563 gzip, excluding host/CSS/HTML. No publishing performed. Initial persistent startup was blocked by sandbox permissions; B056 subsequently migrated the preview to 5575 and verified successful approved startup.
- [x] **B054 — Scoped region streams and bounded producer prototype.** Implemented December 7 in [regions.goose](../../src/runtime/output/regions.goose), [renderer.goose](../../src/runtime/output/renderer.goose) and the explicit [producer example](../../src/runtime/output/demo.goose): immediate identity, eager producer registration, typed nested child streams, single-reader/attachment guards, round-robin wakeups, lifecycle/error/disposal, per-region/global output credits with reserved progress capacity, separate generation-safe I/O permits, shared render deadline and nested deferred HTML patches. `/regions` browser demo uses B003 for real HTTP tasks, with one-permit, slow-consumer, failure and disposal cases. [Contract/limits](region-runtime.md), [81 checks](../../results/regions-checks.json), [31 ASan/UBSan cases](../../results/regions-sanitizer-checks.json); all 464 regression checks pass. Explicit producer frames remain handwritten: general GSX async lowering (B004), reactive region updates and native incremental HTTP SSR (B020) are not completed by this runtime slice.
- [ ] **B001 — Executable examples in documentation, source comments and the website — partial: selected receipts implemented; broader example associations in progress.** Expanded December 9 at an explicit project request: extract marked/fenced code examples from Goose/GSX documentation comments as well as Markdown and authored website code blocks. Compile ordinary Goose through its toolchain and GSX through our Goose-written compiler; support execution with optional expected-output assertions, compile-only cases, expected failures and explicit design-only/skipped fragments with reasons. Report original file/comment/block line locations and required setup/import context. Run in the normal test workflow and prove invalid syntax, changed expected output and missing test coverage fail checks. Reuse actual source-backed website examples and their native/Wasm/UI assertions rather than copying snippets into separate tests; give each example an explicit verification association so inline website snippets are not silently covered only by highlighting. B087 now tests eighteen source-backed entries and twelve live previews; the new selected documentation checker supplies separate extraction/verification. Use shared example IDs, explicit compile/run/reject/skip modes, source hashes and declared target coverage. The first slice covers selected Markdown/comment sources and static inline website literals with explicit setup and optional exact stdout; broader explorer/UI result associations remain a follow-up. Goose's upstream documentation checker is a reference. Implement extraction and verdicts in Goose; Python may supply process orchestration. Implemented: [Goose tool](../../tools/doctest.goose), process-only Python host, [contract](documentation-testing.md) and build-gated single-source code views. The same authored Counter is checked, displayed and compiled as the live landing component. Fifteen documentation cases yield thirteen verified/two explicit design skips; three adapted Goose programs show exact verified output in /docs#goose-start with upstream credit. All 27 mutation/process/provenance checks, the same 27 under ASan/UBSan, 48 site checks and the complete normal regression suite pass. [Evidence](../../results/gandr-documentation-regression.json). Selected coverage is not all historical documentation. The project authorizes the next bounded batch: explicit source/profile/artifact/test associations for explorer examples and the new external starter, with stale/missing/failed evidence rejection and an explicit distinction between build checks and post-build browser receipts. Broader reference/tutorial adoption remains pending. Selected callback (native/Wasm host) and external starter (Chromium/Firefox) receipts now use one Goose validator for source, artifact, profile, harness and required-test identity/status. Publication rehashes actual evidence before replacing outputs; isolated mutations reject changed/deleted artifacts, failed tests and wrong targets while preserving prior display/manifest files. Unlinked previews remain explicitly unverified by this receipt system. Native terminal outputs additionally validate the exact documentation plan/report/artifacts. Tests are in tests/example_verification_validator.mjs and tests/example_publication.py; broader coverage remains pending. December 11 adds canonical keyed browser and store native/Wasm receipts, checked against actual source/model/served artifacts; no custom fixture alone may establish canonical source coverage. Final post-build receipt refresh remains part of batch integration. December 11 source-plan slice: canonical Goose input plans now drive BoolCallbacks and async-refresh builds, with unchanged pre/post-build markers and version 2 receipts tied to actual public Wasm and native/Wasm/host or browser assertions. The shared validator checks the declared source footprint independently of the harness, exact required tests and required artifacts; stale helpers or missing associations fail publication. Legacy receipts retain explicit limited coverage. Native plan and composed receipt checks pass ASan/UBSan; the full parent remains partial. [Input-verification contract](example-input-verification.md).
- [ ] **B002 — Full Solid-style scheduling — partial: synchronous trailing flush scopes implemented December 11.** Committed versus staged reads, compound/updater target behavior, automatic browser microtask commits, explicit source/host `flush`, event-expression `latest` and `untrack` visibility are now specified and tested. The immediate-write mismatch is closed for scalar components. [Contract](reactive-scheduling.md). December 9: the separate [async-view profile](async-signals.md) adds held whole-owner scalar frames and retained staged writes. Bounded event-only async-dependent latest projections are implemented. Remaining: general native loop integration, boundary-scoped async frames, reusable callback/action flush integration and broader dynamic-owner latest semantics; do not claim full parity. Canonical `flush() { ... }` uses Goose trailing blocks; nested returns drain independently, ordinary inner reads stay committed and latest previews staged values. Existing flush() stays available, JS callback alias rejects. Actual canonical native/Wasm execution checks intermediate values, DOM-before-effects and no redundant scheduled turn; Collections, broader callback return integration and onFlush remain unsupported; subsequent bounded async-view flush support is documented in the current scheduling contract. December20 adds return-valued scopes for direct scalar/owned-text event assignments, with native-image Wasm resumption and per-publication DOM/effect ordering; see tests/flush_value.py. Source examples/reactivity/FlushScopes.gsx and results/flush-scope-checks.json.
- [x] **B003 — General cross-target task API.** Implemented in [async_tasks.goose](../../src/runtime/tasks/async_tasks.goose): generic typed stores/handles/outcomes, structured errors, independently started parallel work, heterogeneous pair and homogeneous batch joins, fail-fast/collect-all, explicit sibling cancellation, task/group deadlines, owned results, pinning/release and stale-generation protection. Native libuv and browser fetch adapters drive the same Goose model with actual HTTP requests; scope replacement supplies supersession. [Contract](task-api.md), [74 checks](../../results/tasks-checks.json), [ASan/UBSan](../../results/tasks-sanitizer-checks.json). Full suite passes 383 checks. Current limits include bounded stores/queues, fixed owned payloads, single-loop scopes and the restricted native HTTP adapter. This is runtime infrastructure; B004 now generates bounded scalar frames and a separate single-owner GSX async signal bridge.
- [ ] **B004 — Compiler-generated async computations — partial: scalar functions and async signal/component bridge implemented December 9.** **Zero-argument extension implemented December 10:** defined functions/helpers and typed server calls use existing owned frames/parallel dispatch without dummy inputs. A zero-argument async signal runs once per owner, waits for its work, publishes coherently and resumes without refetch; ready results survive unrelated source changes. External adapters and the standalone diagnostic entry still require one i64 parameter; nonempty constant-only async signal initializers were added December18; same-input refresh/retry was added in the December 11 extension below. [Source-backed example](../../examples/async/ZeroArguments.gsx), `/examples/zero-arguments`, the live `/examples/server-functions` preview and [extension evidence](../../results/zero-arguments-regression.json). [Function contract](async-compiler.md), [component contract](async-signals.md), sources [Parallel.gsx](../../examples/async/Parallel.gsx) and [Signals.gsx](../../examples/async/Signals.gsx), with `/examples/async-functions` and `/examples/async-signals`. The Goose compiler generates owned frames over canonical B003 tasks: zero to four i64/bool parameters and an i64/bool, bounded string or flat-record result (external adapters remain i64-to-i64 and the standalone browser entry takes one i64 parameter), independent/dependent calls, pure helpers, explicit await, if/short-circuit barriers, owned-work joins, cancellation/deadlines and stale-result rejection. The separate `--async-view` profile connects up to four async signals in one static scalar component, propagates readiness through memos, retains coherent views/staged writes during refresh, drains cancellation before frame reuse and protects newer unflushed writes. Completed nonblocking native SSR resumes without refetch or initial DOM writes. Failure/deadline retains the prior view; a new input can recover. The provisional external-capability declaration maps to an ordinary Goose adapter, not a new resource API. [66 function runtime checks](../../results/async-compiler-checks.json), [31 function CLI checks](../../results/async-compiler-cli-checks.json), [46 component runtime/parity/HTTP/Chromium/Firefox checks](../../results/async-signals-checks.json), [14 component CLI checks](../../results/async-signals-cli-checks.json), [41 combined async sanitizer cases](../../results/async-compiler-sanitizer-checks.json) and the complete normal regression suite pass; all ten explorer previews execute. Remaining: nested/collection values and richer function types, iterators, dynamic child/output ownership, boundary-scoped publication, async latest/flush scopes, shared work, local recovery and reducing fixed frame/arena overhead. Current dependency masks and owner-wide restarts are conservative, not B006. Initial async output-stream/handle lowering is still separate from this completed-response SSR slice. Preserve the accepted async/let/await, control-flow barriers and immediate component output-handle direction in [the design discussion](par-design-discussion.md); B005/B007/B020/B052 remain open. The multi-parameter extension owns all argument values across suspension, starts independent argument expressions before waiting, validates signature arity, and exercises four-parameter native/Wasm functions in [MultiArguments.gsx](../../examples/async/MultiArguments.gsx). Target-specific helper bindings cover async arguments, memos and inline markup without linking private server modules into Wasm. [Current multi-parameter verification](../../results/multi-arguments-regression.json). December 10 typed-boolean extension: mixed i64/bool parameters/results, inferred or explicitly typed async signals, boolean helpers and strict scalar type diagnostics now pass native/Wasm/HTTP/browser checks. Canonical boolean frame cells and dispatched-only wire completion guards are covered by the [boolean regression summary](../../results/boolean-functions-regression.json). Richer payloads and general ownership remain pending. December 10 owned-result extension: bounded UTF-8 strings and shared flat records now use the same generated frames/owner/RPC foundations; see [B009 contract/evidence](async-values.md). Scalar parameters and current ownership/boundary limits remain; the broader item stays partial. December 11 static-composition extension: several statically expanded components can contain async signals under one page-wide owner (four total async signals,63 total fields). Native/Wasm parity verifies parent-prop refresh, independent sibling values, coherent failure/recovery, no-refetch resumption, stale/disposed completion rejection and DOM-before-effects. Source examples/async/StaticComponents.gsx, tests/static_async_components.py/.mjs, results/static-async-components-checks.json. This is not independently owned/dynamic children, per-child boundaries or B054 output-stream lowering; general eager child fan-out/streaming remainspending. December 11 explicit async-signal refresh/retry is implemented in the bounded profile: staged event intent, same-input/zero-argument retries, transitive dependent cancellation/draining, retained coherent views and unrelated jobs, and strict stale/invalid completion rejection. Returned refresh promises and general UI boundaries remain separate. See [contract](async-signals.md#same-input-refresh-and-retry--december-11), [source](../../examples/async/Refresh.gsx) and [native/Wasm host checks](../../results/refresh-async-checks.json). December 11 requirement expansion: generate component output identities and resumable producer frames from real GSX, reuse B003/B054 and preserve inline ready-child work, eager eligible sibling starts and coherent boundary publication. Static async composition is not the general output compiler. Proposed gates and native/Wasm/browser acceptance are in [async component roadmap](async-component-roadmap.md#4-compiler-generated-output-and-streaming-rendering--b004b020); this detail does not start implementation. December 11 independent static child extension: separate static lifetimes and dependency-coherent publication groups now replace the multi-instance page-wide cancellation boundary; see [current contract](independent-async-children.md). Dynamic mounting/output and boundaries remain open.
- [ ] **B005 — Async UI boundaries — partial: nested Loading, bounded Errored and Reveal.** Add `Loading`, `Errored`, `Reveal`, nested boundaries, coherent publication, retained data during refresh, retry/recovery and reveal ordering. Integrate with B004 rather than handwritten terminal graph nodes. December 11 detail: Loading handles first readiness and normally retains ready content during refresh, with pending indication/reset semantics still to specify. Errored needs owned typed failure storage, local retry, cancellation distinction and fallback escalation; event-handler failures are not automatically subtree-render failures. Reveal coordinates visible release while sibling execution stays concurrent; adapt Solid 2 sequential/together/natural policies, nested membership and removal/error handling without selecting a new Gandr syntax here. Verify fallback/coherent updates, failed/retried/stale work and native/browser parity. See [boundary requirements and open APIs](async-component-roadmap.md#3-loading-errored-and-reveal--b005b052). December 11 first Loading slice is implemented; B122 records the completed bounded capability separately so Features can list it while this broader boundary target remains partial. Synchronous static fallback, first-readiness publication, retained ready content and conditional remount reset use existing B003/B004 owners. Source `/examples/loading`, Learn `/docs/concepts/loading` and Reference `/docs/reference/loading` accompany 23 native/Wasm/ASan/UBSan lifecycle cases, 15 compiler checks, nine Wasm/resumption checks and 18 browser publication checks. Nested nearest-boundary readiness is now implemented under B123; richer fallbacks, external async props, pending/reset APIs, Errored/Reveal and streaming remain pending. See [contract](loading-boundaries.md).

## Reactivity, types and composition

- [ ] **B047 — Broader time-based reactivity and stream composition — partial.** The project authorized the first runtime slice, now completed as B048: interval, debounce, sample, trigger-with-latest, combine-latest, bounded zip and latest-only work routing, owned in ordinary Goose and tested native/Wasm plus browser clocks. [Implemented contract](stream-runtime.md). Bounded delay and leading-edge throttle are implemented. Remaining: map/filter/scan transforms, count/time batches, merge/concat/exhaust async policies, generic payloads, independent sink subscriptions and configurable backpressure. Connect native libuv timer/I/O adapters, GSX automatic wiring/ownership and signal/stream conversion through B002/B003/B004/B007/B008 rather than inventing special-case component machinery. Specify SSR/resumption of external subscriptions before claiming it works. Preserve equal events, bounded queues, explicit overflow, deterministic clock tests and cancellation. Consult Solid 2.0 `from`/async iterables and Leptos lifetime guidance. A full Rx operator suite is not the immediate scope. December 11 bounded delay is implemented in ordinary Goose: delay(owner,input,milliseconds,capacity=8), FIFO per-event due times, equal occurrence preservation, capacity1..8, branch-local overflow, deadline-respecting completion drain, immediate errors and disposal.38 native and38 executed Wasm conformance cases,88 stream checks including direct browser delay demos, and38 native sanitizer cases pass. The real stream demo now exercises delay versus debounce in Chromium and Firefox. See results/streams-delay-checks.json. No generic payloads or GSX lowering are claimed.
  Expanded operator scope: clock/event sampling (`sample` versus `withLatestFrom`), latest-value joins (`combineLatest`), positional queued pairing (`zip`), running accumulation (`scan`), bounded timed/count batches, and async mapping policies (switch/latest-only, bounded merge/concurrent, concat/ordered, exhaust/ignore while busy). Start with owned typed stream nodes plus a shared completion/timer queue, readiness bits and per-input caches/queues; host adapters supply timer/I/O capabilities. Specify sharing/multicast and cancellation propagation. Zip requires bounded per-input FIFOs and an explicit overflow/backpressure policy; never silently drop values and claim positional pairing. Do not confuse stream latest-value joins with coherent same-generation async UI commits. Validate operator composition and completion/error/disposal interleavings with a virtual clock before widening the API.

- [x] **B046 — Unified signal/derived declarations.** Implemented December 6: `signal count = 0` creates writable source state; `signal doubled = count * 2` creates a read-only derivation; `signal count = untrack(start)` explicitly seeds independent state. Canonical examples migrated from `createMemo`; compatibility spelling remains accepted. Mixed tracked/untracked formulas, ordinary scalar constants, live props versus snapshots and rejection of derived writes are tested in native Goose and Wasm. Manifest/schema format advanced to v3. Existing static inference limits remain; helper/import analysis and async derivations belong to B009/B004, dynamic dependencies to B006, scheduling to B002. [Language documentation](solid-language-prototype.md), [compiler evidence](../../results/solid-compiler-checks.json), [signal/effect evidence](../../results/signal-effects-checks.json).

- [ ] **B006 — Dynamic reactive dependency tracking — partial: independently selected async signals implemented December17; broader graphs remain.** **Bounded December22 increment qualified: source-derived synchronous boolean memo selectors use the existing conditional async-signal protocol, preserve inactive-branch work suppression and reject unsupported dependency closures.** Handle conditional dependencies, selective invalidation, shared subgraphs and unchanged memo results. December 8 agreed contract: reactive branches track their condition and selected inputs, adjust active dependencies on selection changes and do not wait for inactive async inputs or speculatively start unselected fetches. Independently started work remains distinct from branch activation. One-shot async results retain single-assignment `let`; pending readiness is not reassignment. See [design decisions](par-design-discussion.md). Evaluate compiler-known plus runtime dependencies; remove the fixed page-wide 63-field constraint as generality requires.
- [ ] **B007 — Reactive ownership and lifecycle — partial: static/conditional lifetimes, parent-scoped keys and nested task/output membership implemented.** Dynamic scope allocation, parent/child ownership, cleanup, subscriptions and safe disposal/cancellation. Replace fixture-assigned scope IDs and evaluate bounded identity/epoch exhaustion. December 9: the [async-view profile](async-signals.md) now generates a bounded scalar root owner with exclusive task cancellation, retirement draining and no-refetch restoration. Automatic nested/dynamic owner allocation and B054 output-handle lowering remain pending. December 11 detail: separate initial producer EOF from mounted owner lifetime, introduce generation-safe nested owner allocation and independent publication scopes, and define cleanup/retirement before storage reuse. Child removal cancels exclusive work without disrupting valid siblings or shared consumers; async captures/tracking/handlers live in owned frames. Unattached handles, multiple mounts, async cleanup and concrete ABI remain open. Require sibling isolation, parent/child disposal, stale event/result rejection and repeated native/Wasm/browser reuse tests. See [ownership requirements](async-component-roadmap.md#1-general-async-component-ownership--b007b004). December 11 static slice implemented for review: compiler-assigned instance parentage/lifetimes, opaque cross-owner handles, exclusive child cancellation and retired-event/computation/effect guards. Disjoint update groups can publish independently, shared-input or same-flush changes remain coherent, cancellation drains before function storage reuse. Static child retirement is renderer/test interop; no dynamic mounting, DOM removal, generation recycling, shared-task caches, general cleanup or B054 output integration. [Contract and actual example](independent-async-children.md), `/examples/independent-children`, Learn `/docs/concepts/ownership`, Reference `/docs/reference/ownership`. Focused native/Wasm/ASan/UBSan and host evidence precedes full-suite review. December 11 conditional slice adds Show-driven mount/removal, renewed lifetime generations and fresh local state while preserving sibling work and coherent updates. [Contract](conditional-children.md), source `/examples/conditional-children`, Learn `/docs/concepts/conditional-children`, Reference `/docs/reference/show`. Nested Show/fallback/async selectors/keyed combinations are rejected. Fourteen focused Chromium/Firefox publication checks pass; the broader item remains partial.
- [ ] **B050 — Selective exclusive resource checking — partial: native typed adapter contracts implemented.** Accepted December 7 in the Par design discussion: prevent reuse after consuming an exclusive resource handle (including aliases/transfers), with scope-owned cleanup for abandoned resources rather than mandatory explicit consumption on every path. Keep ordinary values/shared signals unrestricted by this rule. Specify resource contracts, borrowing/transfer, asynchronous cleanup/failure and transaction rollback semantics; integrate B007 ownership and B004 lowering. The bounded synchronous native contract and generated cleanup are implemented; borrowing, cross-owner transfer and async cleanup/failure/rollback remain open. See [resource contract](resource-contracts.md) and [discussion](par-design-discussion.md).
- [ ] **B051 — Dependency-cycle diagnostics and bounded scheduling safety — partial: async call-cycle paths implemented.** Accepted December 7: reject provable dependency/wait cycles at compile time, detect cycles in runtime-managed dependencies where practical, and avoid capacity deadlocks when bounded parent tasks await nested work. Coordinate B004/B006/B007/B026; define which dependencies are modeled and preserve intentional delayed feedback. External locks/foreign operations are not covered by a universal deadlock guarantee. Dynamic wait-graph cycle diagnostics and broader scheduling/admission proofs remain to implement. See [Par discussion](par-design-discussion.md). December 11 async compilation now reports deterministic named direct/mutual/helper cycle paths and source locations across shared/server files, retaining separate capacity/depth diagnostics. Six focused diagnostics tests and34 existing CLI checks pass (tests/async_cycles.py). This is static call-graph validation, not dynamic reactive/wait-graph cycle detection, runtime deadlock freedom or scheduling proof.
- [ ] **B052 — Typed async failure propagation and recovery — partial: owned failure/retry foundation.** Accepted December 7: propagate typed failures through async dependencies without running downstream stages on failed inputs; support local recovery and explicit per-item outcome collection for partial success. Default pipeline failure stops admission and requests cancellation of exclusively owned unfinished work, preserving shared operations still needed elsewhere. Keep cancellation distinct from failure and explicit nonlocal return distinct from a reusable operation reporting failure. December 8 synchronous native/Wasm probes verified Goose exception::try<E>(body) with a trailing catch and exception::throw(error), plus native rejection of an unhandled throw. After clarifying it is an optional Goose library idiom rather than built-in exceptions, the project agreed to reuse that vocabulary as the starting point for synchronous draft/callback recovery. GSX integration is not implemented; framework error types, callback error contracts, async handler lifetime and richer error storage remain open. Specify concurrent error selection, cleanup/settling, failure contracts and syntax. Integrate B003/B004/B005/B007; high-level cancellation policy is not B003's existing fail-fast join default. Queued, not implemented; see [Par discussion](par-design-discussion.md). December 11 boundary integration detail: define owned failure/handler state across suspension, typed public/server-safe error representation, retry generation, fallback escalation and cancelled-versus-failed outcomes before implementing Errored. Test failures before/after shell flush, failed retries, disposed handlers and unaffected siblings. No C-stack unwind across returned frames and no silent refetch of a completed SSR error state. See [Errored requirements](async-component-roadmap.md#errored).
- [ ] **B008 — General effects — partial implementation.** Accepted syntax: `effect(count) { value => print(value); }`, following Goose trailing blocks. Implemented tracked integer/boolean trigger, untracked print-only body, per-instance output cache/equality suppression, initial execution on valid client resumption, post-DOM execution after microtask commits or explicit flush, and disposal guards. Native SSR does not run apply bodies. [Example](../../examples/reactivity/SignalEffects.gsx), [effect checks](../../results/signal-effects-checks.json), [scheduling checks](../../results/reactive-scheduling-checks.json). The later B194/B294 slices add selected ordinary Goose helpers and explicit scalar cleanup registrations in reverse registration order, including equal-trigger retention and disposal. Remaining: general calls/captures, previous-value/defer/error options, async computations and dynamic ownership; coordinate with B002/B007. Returned cleanup blocks remain excluded; use explicit `cleanup(...)` registrations. No legacy `on` or one-argument `createEffect` API was introduced.
- [ ] **B009 — Richer typed reactive values — partial: scalar records/collections implemented for B010.** December 8: integer/boolean record literals/field reads, whole-value record/collection assignments, bounded record arrays with len/index reads, live typed read-only record props and direct named key selectors now compile to native/Wasm. [Contract/evidence](keyed-rendering.md). The B062 experimental client collection profile adds bounded UTF-8 string fields, ordinary Goose support helpers and runtime-sized row templates; it has no SSR/resumption or general ownership analysis. Reference/nested types, general imports and full stores/ownership remain work. See [client collections](client-collections.md). Inline conditional text is already supported. December 8 diagnostic proposal from the project: allow captured ordinary `var` reads in reactive computations but warn that writes do not invalidate the computation; prefer `signal` or an explicit stable snapshot. Exclude evaluation-local temporaries; consider helper-hidden captures and mutable contents behind `let` bindings. That warning proposal is not implemented and does not change `var` into reactive state. [Discussion](par-design-discussion.md). December 10: **first owned async result slice complete**. Shared flat records and bounded UTF-8 strings now return through async functions, wrappers, generated server RPC, scalar-owned GSX signals/memos and completed SSR/no-refetch resumption. Up to eight i64/bool/string fields, 256 UTF-8 bytes per string; scalar parameters remain. Program-local checked payload handles feed pointer-free owned state; schema-ordered v4 codecs reject malformed values before allocation/publication. [Contract](async-values.md), [source/preview](../../website/routes/examples/async-records.gsx), 48 native/Wasm/HTTP/Chromium/Firefox checks, 16 compiler checks, 53 combined native async ASan/UBSan cases and the complete normal suite pass. Both rich and scalar HTTP/browser harnesses pass against the instrumented reactor. Explorer now has thirteen sources/twelve previews. Whole-record tracking remains conservative; general strings/parameters, nested/collection results, field tracking and variable-size resumption remain pending. [Regression summary](../../results/record-functions-regression.json). In progress in the current timed session: nested nominal record arguments across portable imported-Goose helper calls; preserve owned text and strict conversion failures, without general dynamic state.
- [ ] **B010 — Dynamic UI and keyed collections — partial: flat and bounded two-level keyed rendering, computed keys and static empty views implemented.** Implemented `For each={users} keyed={userKey}` with a bare live child binding, scalar records/collections, selective whole-item updates, retained child state/DOM across edits/reorder, removal/reinsertion generations, duplicate diagnostics and staged commits. [Source](../../examples/reactivity/examples/KeyedUsers.gsx), [contract](keyed-rendering.md), [33 native/Wasm/src/compiler/browser checks](../../results/keyed-checks.json), [seven native ASan/UBSan cases](../../results/keyed-sanitizer-checks.json); full regression suite passes. B009/B007 prerequisites are included only for this bounded synchronous slice: eight item slots within the 63-field page bound. Nested lists, async producer ownership, cleanup/task cancellation, unrestricted mounting, fine-grained stores, `Show`, `Switch`/`Match` and `Repeat` remain follow-ups. B062 now adds a separate experimental client-only profile with one reusable template, runtime admission up to 20,000 rows, hash matching and minimal keyed moves; it does not supply resumable row-local state. [Contract](client-collections.md). Unifying these capabilities remains work; no general async or store implementation is claimed. [Discussion](par-design-discussion.md). December 11 dynamic-child detail: active branches and keyed async children need B007 owners, stable parent-local keys, retained state/work across compatible moves, cancellation on removal and fresh generations on reinsertion. Extend nested lists and typed child forwarding without a permanent eight-slot/page-field representation; keep explicit admission bounds. Specify replacement/move operations beyond B054 initial append output. Public branch/slot spellings and type-change preservation remain open. See [dynamic children](async-component-roadmap.md#2-dynamic-children--b010b011b006b007). In progress in the current timed session: bounded owned UTF-8 keys through the existing named For key function, preserving integer-page storage and generation-safe reconciliation.
- [ ] **B011 — Composition APIs — partial: typed callbacks, Children/context, static ref/list forwarding and keyed focus events implemented.** B098 substitutes one required children AST slot and typed static frontmatter through nested templates. B199 now supports one required ordinary GSX Children parameter, exact-once placement/forwarding and existing synchronous/async component ownership. Dynamic first-class output values and automatic runtime route-layout composition remain unsupported. Children/render props, callback props, context and refs. December 10 layout-slot direction accepted: use a typed children parameter shared by route layouts and ordinary nested GSX. Single attachment/forwarding without reinvoking children or awaiting full output remains the detailed proposal. The project also requires typed Markdown frontmatter available to layouts, with required fields validated at build time (B098). Preserve early eligible fan-out, scope/backpressure limits and typed inherited requirements. Children and exact-once ordinary placement are implemented by B199; runtime Layout entry spelling, named slots and dynamic placement/lifetime rules remain proposals; see [current slot discussion](content-and-rendering.md#layout-content-slots--b011b017-current-discussion). B199 now adds one required GSX Children slot, exact-once placement/forwarding and existing runtime ownership; see children-slots.md. Named/optional slots, render factories and runtime router layout application remain separate. December 8 agreed synchronous callback direction: `fn UserRow<onBirthday: fn(i64)>(user: User)` receives the owner's operation through `onBirthday={birthday}`. Keep data props read-only; the owner performs draft updates. Bind known handlers to the correct owner instance, preserve row/owner generation guards and support typed forwarding; capture storage/ABI, async callbacks and detailed error types remain open. The project now authorizes a bounded default-profile typed callback slice: child requests route to the owning instance with staged writes, read-only data props, type checks and stale-generation guards. Static Markdown and required GSX children slots are implemented; named/optional slots, render factories, context and async callbacks remain pending. December 7 inherited-input syntax direction: `component Price(amount: Money) from (pricing: MoneyFormatter) { ... }`; ordinary parameters are explicit props and the separate `from (...)` clause declares typed ancestor/provider inputs. Reject compositions missing a required provider at compile time. Propagate requirements through intermediate components, helpers, child slots and dynamic component contracts; define provider declaration, shadowing/instance selection and whether matching names a capability or literal ancestor component type. Include inherited values/versions in cache dependency analysis with B034. Preserve live prop semantics across boundaries and document deliberate Goose adaptations. [Discussion](par-design-discussion.md). App-state clarification December 10: typed callback props convey owner-controlled operation authority; shared app state also needs explicit provider ownership/lifetimes and must integrate with the graph rather than require a separate Redux-like layer. See [application-state requirements](application-state.md). Implemented first callback slice: static fn(i64) owner handlers with synchronous staged source assignments, declaration-order captures, multiple-owner isolation and typed forwarding. Pure returning callback props support bounded render projections; other ordinary expression uses and async/experimental collection callbacks reject. Synchronous keyed callback props retain their row ownership. Native/Wasm state parity and disposal checks pass; examples/reactivity/examples/Callbacks.gsx is published at /examples/callbacks. This does not implement row callback ownership, general children/context or async handlers. See component-callbacks.md. December 11 adds boolean read-only props and compiler-specialized `fn(bool)` owner callbacks in the existing generic callback syntax, with exact local/forwarded signature checks and two repeated owner instances. Native/Wasm state parity and Chromium/Firefox controls are checked by tests/bool_callbacks.py and tests/bool_callbacks.mjs; there is no new runtime function-value ABI. December 11 runtime-child detail: preserve the immediate output identity and transfer/forward the existing child lifetime through a typed slot, without duplicate invocation or requiring full readiness. Static Markdown child substitution remains separate evidence. General children type, multiple attachment, callbacks/refs across mount changes and async slot lifecycle need agreement and compiler tests; see [dynamic composition requirements](async-component-roadmap.md#2-dynamic-children--b010b011b006b007). December 11 first conditional child form: Show when={synchronousBoolean} accepts one component child, with actual cancellation/DOM removal and fresh remount state. General children/render functions, fallback and nested branches remain open; see [contract](conditional-children.md).
- [ ] **B012 — DOM and forms — partial: typed checkbox slice implemented.** More events than clicks, typed event data, input/form bindings, validation and submission. Preserve user input/focus and avoid exposing implementation machinery in app code. December 11 adds static checkbox checked properties and typed `(event) => ...currentTarget.checked` changes, strict0/1/missing-payload checks, native/Wasm parity, true/falseSSR and disposal/queue guards. Real Chromium/Firefox checks cover keyboard input, preactivation DOM preservation on unrelated publication and subsequent authoritative signal writes. Root removed a host-side suppression bug; Goose dependency routing decides which property is updated. Actual source examples/reactivity/examples/Checkbox.gsx; tests/checkbox_events.py/.mjs and build/checkbox-events/evidence.json. Keyed, async-view and collection checkbox events reject. B137/B138 now supply bounded text/search inputs and textarea; B151–B153 now add static single selects, string radio groups, local form submission and native required validation. Broader ownership, FormData/domain validation and backend mutation submission remain pending. See dom-forms.md.
- [ ] **B013 — Stores — partial: bounded drafts, readonly selections/forwarding and named-index eager bounds recovery implemented.** The default resumable backend supports owned scalar/nested record drafts, indexed paths and bounded list structure operations, queued seeds, committed ordinary reads, staged publication and explicit rejection of unsupported draft operations. Direct scalar record reads skip unrelated DOM publications, and supported default synchronous leaf-only memos skip recalculation on sibling edits. Indexed, opaque, keyed row and effect dependencies keep their existing checks. Native/Wasm byte parity, no-op publication and disposal checks pass; /examples/stores exposes the real source/live preview. [Contract](store-updates.md). General collection drafts, projections and derived stores with precise dependency and ownership behavior remain open. December 8 agreed progression after reviewing Leptos: whole-object tracking first, independently reactive keyed items for collections, finer field tracking later. B010 implements the first bounded per-item subset. B062 adds a client-only synchronous collection draft subset, including queued seeds, final key/capacity validation and preservation of prior valid drafts. It exposes a prototype diagnostic rather than typed recovery and does not prove helper ownership, support nonlocal returns or implement general stores; see [limits](client-collections.md). Agreed: `update(source) { draft => ... }` for owner-controlled record/collection edits, seeded from queued state with scoped synchronous mutation, no suspension/escaping references and publication at flush. Validation failure discards only that draft, preserves earlier queued work and propagates through recovery; validate final state rather than every intermediate edit. Initially forbid nested reactive updates and mutations/flushes of other sources inside the body; synchronous helpers may work on the supplied draft. Reconcile whole-value replacement errors with this operation-level policy when implementing. Early return from the update block exits the enclosing named function and discards its unfinished draft while preserving earlier queued updates. Exact error/recovery syntax, detailed alias/helper rules and nonlocal-target/event-entry lowering remain open. Isolate item updates from collection structure, preserve keyed identity and notify real aggregates as required; selective publication does not eliminate refresh scans. [Discussion](par-design-discussion.md).
- [ ] **B014 — Actions and optimistic state — partial: explicit server-action slice.** Mutation lifecycle, pending/error state, optimistic updates and reconciliation/rollback consistent with the Solid 2.0 reference. December 10 app-wide requirement: integrate actions/optimistic rollback and authoritative list/detail reconciliation with shared reads, router preloads and ordinary reactive boundaries, using current Solid 2.0 behavior rather than restoring resource tuples/manual loading flags. See [application-state requirements](application-state.md).

  December23 bounded increment qualified: local i64/bool preparation before one final server action uses committed entry arguments and leaves prefix writes queued until ordinary flush. Busy lanes reject the complete handler. An app-owned pending proposal falls back to confirmed state on failure without erasing newer draft edits; explicit retry accepts the authoritative result. Native backend execution, unmodified generated Wasm, stale-token/disposal guards and source-located rejection with prior-output preservation pass. Existing action generation remains byte-identical across eleven files. [Source](../../examples/actions/Optimistic.gsx), [focused runtime proof](../../tests/optimistic_action_reconciliation.py), [prefix guards](../../tests/optimistic_action_prefix_rejection.py). This does not implement concurrent optimistic transactions, automatic retry/read revalidation, backend rollback or browser-engine qualification.

- [ ] **B015 — Broader Solid example/conformance catalog.** Add official examples as capabilities land; link the source example, describe adaptations and test native/Wasm parity. Current catalog has four documented adaptations (shipping estimate, derived cart, reactive props and conditional classes) plus Gandr-owned teaching examples. B087 adds the public `/examples` explorer, with actual source, a topic tree and executing previews where applicable; update its catalog as capabilities land. That publication does not establish full Solid conformance or automatic documentation extraction. Use B001 to keep documentation executable.

  December23 coverage increment qualified: the existing shipping, derived-cart and reactive-prop adaptations now verify independent state/text expectations at 14 events, native model validity and HTML/state checkpoints, exact resumed Wasm text publication, no-op suppression and disposal. The conditional-class token proof remains. One private aggregate render verifies all five displayed project sources, including CSS. [Catalog proof](../../tests/solid_example_catalog.py), [Wasm trace](../../tests/solid_example_catalog.mjs), [scope](solid-example-catalog.md). No runtime API, upstream JavaScript execution, browser-engine/full-site/SDK qualification or full conformance claim is added.

## Full-stack application and delivery

- [ ] **B016 — Typed server functions and transport — partial: scalar native/browser bridge implemented December 9.** December 9 the project accepted following Solid 2 server functions: one server-only implementation, native/SSR direct invocation, compiler-generated typed browser RPC reference/endpoints/codecs and completion through ordinary async signals. Server-only helpers/drivers/secrets must be excluded from Wasm; validate and authorize on the server. Explicit mutation/retry semantics remain separate from rerunnable reactive reads. Provisional `server async fn` spelling, stable identities/schema agreement, explicit argument passing and owned cancellation are recorded in [server-functions.md](server-functions.md). Implemented first slice: one i64 argument/result, generated POST references/registry/codecs, separate native/browser modules, private-helper/capability exclusion, stable IDs/schema versioning and bounded loopback HTTP framing/origin checks. Native SSR calls in process; browser results use the existing owned async/coherent signal machinery. [Source/preview](../../website/routes/examples/server-functions.gsx), [38 native/build/HTTP/Chromium/Firefox checks](../../results/server-functions-checks.json), [12 compiler checks](../../results/server-functions-cli-checks.json) and the [same transport/browser harness against an ASan/UBSan reactor](../../results/server-functions-sanitizer-checks.json) pass. The complete normal suite, all 48 site checks (eleven live previews), and 13 TextMate checks pass. A controlled async backend capability proves transport before selecting a real database (B025); richer types/errors, general auth/authorization, mutations and production HTTP remain B009/B052/B083/B014/B023. Do not claim this whole item complete from the scalar slice. December 9 multi-parameter extension: defined async functions/helpers and RPC accept one to four positional i64 arguments; manifest format 2 / scalar-server-functions-v2 uses a versioned, strict canonical-line codec with arity checks. The example now has independently reactive ID/multiplier signals and shared helpers in arguments/memos/markup. [42 server-function checks](../../results/server-functions-checks.json), [13 compiler checks](../../results/server-functions-cli-checks.json), the instrumented-reactor harness and the complete normal suite pass. Initial one-argument evidence above is retained as the earlier milestone; rich payload/results, auth, database adapters and mutations remain open. December 10 typed-boolean extension complete: mixed i64/bool parameters/results, strict true/false wire values and typed response decoding use manifest format 3 / scalar-server-functions-v3. The public matching example exercises a boolean source, async predicate and pure helper without implying an authorization system. All 50 native/build/HTTP/browser checks, 16 compiler checks, the instrumented-reactor harness and the complete normal suite pass. Completed resumption is 104 bytes; no refetch or initial DOM writes. Malformed boolean responses retain the old view, false completes normally and boolean-only changes do not refetch unchanged integer calls. [Verification](../../results/boolean-functions-regression.json). The broader item remains partial. December 10 owned-result extension: bounded UTF-8 strings and shared flat records now use the same generated frames/owner/RPC foundations; see [B009 contract/evidence](async-values.md). Scalar parameters and current ownership/boundary limits remain; the broader item stays partial.

  December23 bounded proof increment qualified: one v5 endpoint accepts and returns a flat Profile record. Native codec execution and an O0 portable unit probe verify request/result coexistence and exact live-payload-prefix rollback; the normal O2 delivery client passes native SSR resumption, pending retention, malformed bool/UTF-8/trailing rejection, explicit retry and disposal. The isolated O2 unit-probe activation-stack failure is preserved as a separate limitation. [Source](../../examples/server_records/RoundTrip.gsx), [proof](../../tests/server_record_round_trip.py), [scope](server-record-round-trip.md). No codec/wire change, real HTTP/browser-engine, general typed error, auth or production transport claim is added.
- [ ] **B017 — Routing and application tooling — partial: filesystem-routing slice implemented.** December 10 adds named GSX/Markdown indexes and nested static Markdown layout discovery/build invalidation; see [static content contract](markdown-content.md). B200 adds matched reactive GSX Children layouts and mixed Markdown wrappers; dynamic routes, persistent layout lifetimes and public client navigation remain open. December 7: Goose-written static nested/index/group discovery, collision/unsupported-pattern diagnostics, title metadata and generated native dispatch now drive three authored site pages. Shared GSX definitions use compiler `--include`; validated page caches rebuild changed inputs/outputs and preserve unaffected pages. [Contract](routing.md), [23 route checks](../../results/route-checks.json), [29 HTTP/browser site checks](../../results/site-checks.json), [11 compiler CLI checks](../../results/goose-compiler-checks.json). December 8 B060 replaces title sidecars with static GSX head components. Typed route configuration/preloads, dynamic params, reactive head ownership, nested layout lifetimes, route errors/endpoints, client navigation, watch/rebuild and hot reload remain follow-ups; no full SolidStart compatibility is claimed. December 10 the project requires **compile-time type-safe filesystem routing**: derive the route API from discovered files and check internal link/navigation destinations, required path parameters and declared search/query schemas against that generated route tree. Diagnose unknown destinations, missing/wrong parameters and stale references after route moves/removal; regenerate route types as part of normal incremental builds. Validate external URL input at runtime as well. Prefer Solid routing conventions and consult TanStack for stronger typed-routing/navigation designs, then Leptos; avoid Svelte-specific conventions unless those references leave a concrete gap; no exact API or compatibility claim is selected. Coordinate B004/B009 types, B018 delivery and B045 invalidation. B098/B100 add Markdown template routes and per-route SSR/SSG; B099 supplies general shared application imports. December 10 revised folder-template selection: use Solid-style matching layout files/directories (docs.gsx wraps docs/), superseding the earlier +layout.gsx selection. Compose ancestor layouts outer-to-inner and track transitive dependencies. A matching file supplies the branch layout and a named index child supplies landing content; this pair is valid composition rather than duplicate pages. Root-shell/pathless-layout declarations remain to specify. Preserve descriptive page filenames (for example about.gsx and docs/signals.md), with accepted Solid-style named indexes such as blog/(blog).gsx for /blog and docs/(documentation).md for /docs; existing index support remains, and duplicate resolved URLs must fail. Named indexes are implemented for discovered static GSX/Markdown pages; general dynamic routing and runtime layout ownership remain open. The project explicitly prefers this over repeated +page filenames. Keep one layout convention. The project accepted typed server functions for ordinary UI backend calls, raw HTTP endpoints for external/custom HTTP contracts and no mandatory page-loader sidecars; exact endpoint syntax/module filenames remain proposals. Content-slot syntax and runtime layout ownership remain B011/B007 work; see [layout design](content-and-rendering.md#folder-layouts--b017b098). December 10 app-state requirement: typed validated search parameters are first-class URL-owned state for filters/sorting/pagination, with links/history and shared-data preloading integrated into coherent navigation; avoid independently mirrored writable copies. Consult TanStack Router for these capabilities, retaining Solid 2.0 async semantics. See [application-state requirements](application-state.md). The project further requests URL-backed reactive values: reads follow typed router state and writes update the URL and observers without synchronization effects. Include atomic multi-parameter navigation, explicit push/replace, debounce policy, back/forward/shared links, validation/defaults and SSR parity; distinguish writable search values from typed path navigation. Exact syntax remains open; see the accepted URL direction in application-state.md.
- [ ] **B018 — Automated page/route code splitting — partial.** December 7 B017 now generates one Wasm module/state handoff per interactive file route, with static pages delivering no Wasm and generated manifests/asset allowlists. Two interactive fixture pages validate separate modules; the real site loads only the landing module. Remaining: client-router lazy navigation, generalized async/rich page state, deployment asset versioning/loading and packaging. Per-page remains the boundary; islands/shared Wasm libraries stay deferred. [Contract](routing.md). Here “static” describes noninteractive pages served by the native reactor, not exported SSG files. Build-time HTML/direct hosting is B100; Markdown/template routes are B098.
- [ ] **B019 — Generalize binary resumption — in progress: fixed-image verification.** Versioned bounded variable-size state with validated offsets, generated layout/schema metadata and dependency restoration. Test Unicode, capacity, corrupted images and native/browser round trips. Fixed integer/array and generated scalar snapshots already work; arbitrary pointers/reference graphs do not.
- [ ] **B020 — Streaming SSR and async handoff.** Stream completed boundaries with backpressure; explicitly define pending-work continuation/RPC/restart rather than copying live sockets/tasks into Wasm. Validate DOM/server agreement and scope ownership. December 7 accepted direction: one shared initial-render wait deadline, not a fresh timeout per component/list item. At expiry emit stable slots/fallbacks for pending boundaries, continue the shell, and later stream framed HTML patches. Boundaries control reveal behavior; operational query/task deadlines remain separate. Define clock origin, nested boundaries, generation/stale-result guards, error/disconnect/finalization behavior and inherited deadline caps. Connect B005 reveal semantics and B026 resource/backpressure policies to the common scoped task/stream foundation; see [Par discussion](par-design-discussion.md). Queued, not implemented. December 11 detail: lower authored GSX into the common typed output runtime, stream static shell/slots and generation-checked later patches through actual native incremental HTTP, connect drain/disconnect cancellation and define versioned page-Wasm activation. Keep reveal policy, shared initial render deadline and operational I/O deadline distinct. Bound parent/child patch ordering and transport bytes; specify late errors, completion and no-JavaScript behavior. Completed results must resume without refetch; pending sockets/host tasks require an explicit completion/continuation/RPC/restart handoff, not a memory copy. See [streaming pipeline and acceptance](async-component-roadmap.md#4-compiler-generated-output-and-streaming-rendering--b004b020). B054 remains a handwritten browser runtime demo, not compiled native streaming SSR.
- [ ] **B021 — Events before activation — partial: bounded consumer button replay implemented under B289.** Decide and implement event capture/replay semantics without losing user input or duplicating actions; B289 replays supported static-button clicks after bridge loading starts; broader intents and interaction-triggered code loading remain pending.
- [ ] **B022 — Representative full-stack app — partial: browser-persistent ToDo implemented; backend planned for 1.0.** Integrate forms, keyed lists, navigation, server operations, database reads, refresh/error recovery and deployment to test the general framework rather than one-off demos. The project selects a complete ToDo application as the first reference project, including actual project configuration, shared code, documented build/run commands and tests. Define user-entered task titles, add/edit/complete/delete/filter and persistence against the supported framework slice; the project selects browser persistence first, with backend persistence later. December16: the project explicitly defers the persistent ToDo backend until1.0; it is not required for the Initial git push milestone. Generic database/ORM work stays in its existing scope. Do not present a fixed-data compiler fixture as the full app. Use this target to prioritize necessary B009/B010/B012/B013/B016/B025 capabilities; The first browser-persistent application now runs at `/apps/todo/` with project files at `/examples/todo`; 19 Chromium/Firefox checks cover CRUD, filters, reload, invalid payloads and unavailable storage. Backend persistence and the broader full-stack scenarios remain pending (B113).

## Native server and I/O

- [ ] **B023 — Production HTTP handling.** Maintained parser, fragmented headers/bodies, methods/uploads, framing validation, keep-alive, connection sequencing/limits and malformed-input coverage. Decide HTTP/2 proxy boundary. The present transport intentionally supports a restricted test protocol. December 9 B016 adds only a bounded RPC-specific Content-Length POST path, with fragmented body/framing/origin/header checks and sanitizer evidence; general POST/forms and production parser/connection handling remain pending.
- [ ] **B024 — General outbound async HTTP.** Async DNS, TLS, chunked responses, pooling, cancellation and a consistent cross-target timeout/deadline API.
- [ ] **B025 — Database adapters — partial: bounded SQLite tasks and shared-reactor read/SSR integration.** B175/B180–B182 supply one memory-only connection, two native worker jobs, typed task delivery and a real generated server-read/SSR/browser example. Persistent application CRUD, connection acquisition/pooling, transactions, migrations and richer drivers remain open. See [reactor contract](database-reactor.md).
- [ ] **B026 — Scheduler fairness and streaming backpressure — partial: bounded progress and output limits qualified; broader fairness/latency evidence remains.** Bounded producers/queues, fairness instrumentation, CPU budgets where enforceable and error containment. December 7 decision: practical fairness and cancellation at specified suspension/checkpoints; defer Par-style termination/productivity proofs. Do not claim CPU loops or blocking foreign calls are preempted by async labels/timeouts; define explicit execution/isolation policy or instrumentation where needed. See [Par discussion](par-design-discussion.md). December 11 async-component gate: bound owners/frames, ready work, I/O, output bytes/records, patch assembly and unsent transport bytes independently. Reserve parent/child progress capacity, park blocked work and coalesce wakeups. Require slow-reader, disconnect, one-permit and repeated disposal/reuse stress evidence; see [safety gates](async-component-roadmap.md#5-backpressure-and-safety-gates--b026b051). Concrete limits and CPU isolation policy remain to specify.
- [ ] **B027 — Server operation, deployment environments and adapters — in progress December19: Cloudflare website static assets + server Wasm.** Multi-loop sharding, configurable graceful request drain, metrics, deployment/resource limits, TLS/reverse-proxy setup and trusted forwarding/bind configuration. Extend current orderly cancellation/shutdown. December 10 the project requires environment-aware dev/build/deployment inspired by Solid/Vite, initially **Cloudflare Workers, server-side Wasm with a specified ABI/runtime, and native executables**. Keep browser/server code targets distinct from deployment profiles; reuse application semantics through explicit host capability adapters for requests/responses, I/O, timers, cancellation, streaming/backpressure, configuration/secrets and optional storage. Check unavailable capabilities early, isolate per-environment outputs/cache keys and validate development behavior in the intended host. Actual Vite integration versus Goose-native orchestration, a portable Wasm ABI/version, supported hosts/OS architectures and release sequencing remain to specify; no Vercel adapter is promised. [Recorded architecture, sources and host constraints](deployment-environments.md). The Gandr website now uses an implemented Cloudflare Static Assets/server-Wasm composition, verified in local workerd and public Chromium/Firefox interactions. Generic installed-SDK adapter packaging, storage/hashing/session bindings, dynamic request-page rendering and broader host qualification remain open. Native libuv is not linked into the Worker; the website assembly does not make all native capabilities portable.
- [ ] **B028 — Production validation.** Sustained load/soak and overload testing, memory measurements, parser fuzzing and real external API/database integration. Current concurrency tests establish a prototype, not production readiness. December17 extension direction: deployment adapters use the same managed local/remote source-package pathway as libraries and build integrations. Define their core build/host capability and artifact contract without a second resolver or runtime plugin engine; see deployment-environments.md. The chosen term is deployment adapter, with provider presets/configuration kept distinct where needed.

## Toolchain, performance and viability

- [x] **B062 — js-framework-benchmark integration and website results. Initial CPU integration complete December 8.** Added December 8 at the project's request: run [krausest/js-framework-benchmark](https://github.com/krausest/js-framework-benchmark) against a representative keyed Gandr/GSX entry, retain raw results and environment/provenance, and publish measured results/history on our GSX-authored site. Pin the upstream revision and browser/toolchain; run its correctness/keyed checks before timing, preserve failures and distinguish local measurements from upstream official results. Use selected same-machine reference implementations for comparisons; do not mix machines/browser versions or substitute a reduced workload for the standard suite. Prerequisites include scalable runtime row storage/templates beyond B010's eight slots/63 fields, stored strings/label updates, table markup and row actions, collection generation/updates and DOM-protocol conformance (B009/B010/B012/B013). Benchmark listeners must stay in the existing port block and override upstream default ports. Add reproducible runner commands, raw immutable run artifacts plus a site-readable summary and a GSX results page with methodology/version/hardware/status/download links. Two complete nine-case CPU runs and one failed trace-contaminated attempt are stored; a separate 10,000-row smoke run verifies owned server startup/cleanup. The GSX results route publishes both measured histories, the failed attempt and the smoke run, with 40 exact JSON download URLs. Full regression suite, 18 collection browser checks, eight publication gates and 32 site checks pass; [results page](../../website/routes/benchmarks/history.gsx), [browser evidence](../../results/collections-checks.json), [publication evidence](../../results/framework-benchmark-checks.json). This first integration covers CPU workloads; memory/startup/size coverage is a follow-up. [Integration plan](framework-benchmark.md). The project authorized requirements and implementation December 8, parking the async/error-recovery discussion until this is complete.
- [ ] **B063 — Extend benchmark coverage and profile measured costs. Primary-reference update complete.** December 8 the project selected Leptos and the latest stable Solid as the only primary framework comparisons. Solid 2.0.5 and Leptos 0.8.23 adapters now pass upstream keyed checks and the same-machine nine-case CPU run `20261209T014038Z-ad4773a6` (27 case/build results); preserve vanilla histories as archived harness checks. Follow up B062 with the upstream memory/startup/delivery-size suites, longer headful runs on an isolated machine and meaningful versioned comparison groups. Keep units/provenance separate; never merge incompatible environments. Profile row HTML parsing/insertion, fixed string/value copying and whole-list refresh scans before choosing reusable DOM-template or binding-batch optimizations. B067 now implements the first measured bounded insertion optimization; follow-up candidates and evidence are in [collection-performance.md](collection-performance.md): after the pinned Leptos source review, B068 completed cached DOM templates with compiled binding locations. B070 completed the bulk removal/clear pass. B072–B074 complete the selected dependency/key-routing, static metadata and copy-reduction slices, with general row scans and arbitrary helper instrumentation still outside this profile. Existing delegated events/keyed retention are already implemented. The project authorized those three optimizations on December 9; their contracts and separate matched measurements are tracked as B072–B074. B078 now completes the selected semantic dirty-row discovery pass, with sparse CPU benefits and measured dense costs. Remaining investigations include validation/reconciliation/string costs and the memory/startup/delivery suites. December 9 the project clarified that optimization iterations should time only Gandr (plus prior Gandr as needed); perform one explicitly selected full framework/statistics refresh later, not during each optimization. Other coverage and limit changes remain queued. Revisit the 20,000-row/256-byte client profile bounds and unify its reusable templates with resumable row-local state under B009/B010/B029. Queued; the initial CPU integration does not claim these capabilities.
- [x] **B064 — Performance page with React and Vue comparisons. Complete December 8.** The project requested preserving the existing Solid/Leptos/Gandr data, adding React and Vue, and publishing a dedicated performance page. Pin current React/Vue production adapters, retain previous immutable runs, collect a fresh same-machine five-framework nine-case run, and render a compact GSX matrix with version/environment/sample labels, raw downloads and history links. Completed in run `20261209T023955Z-010363f1`: all five upstream keyed checks and 45 CPU case/build results passed. React 19.3.1 and Vue 3.5.47 use pinned production adapters alongside Solid 2.0.5 and Leptos 0.8.23. The [performance page](../../website/routes/benchmarks/(benchmarks).gsx) publishes one same-run matrix and raw JSON; earlier runs and failed attempts remain preserved. Ten publication checks, 23 routing checks and 35 Chromium/Firefox site checks pass, including static rendering and mobile layouts. This expands the earlier two-reference preference; async/error requirements remain parked.
- [x] **B065 — Svelte comparison and Gandr per-case ranks. Complete December 8.** Add a version-pinned upstream Svelte production reference and collect a fresh six-framework CPU run. Show Gandr's rank in parentheses beside each median, with lower durations ranked first and equal medians sharing rank. Run `20261209T034829Z-a11ae3be` passed all six keyed checks and 54 CPU case/build measurements, using Svelte 5.60.2. All previous artifacts remain immutable and validate. Eleven publication checks and 35 Chromium/Firefox site checks pass, covering ranks/ties, exact raw downloads, six-build medians and mobile/static rendering.
- [x] **B066 — Lead with the four project goals. Complete December 8.** The project clarified the motivation: faster builds than Rust; faster execution than SolidJS/Svelte/Vue; easier LLM authoring without repeated lifetime-repair builds; memory safety without a large runtime or GC. Put these goals first on the landing page and root README, label them as targets, and describe SolidJS/Leptos as inspirations and guidance. Updated the GSX hero, root README, design notes and project instructions. The four goals appear before the language showcase discussion; SolidJS/Leptos guidance remains in the influences section. Both browser layout/activation suites pass within the 35 site checks. December 10 clarification: the opening copy, first goal, README and page description now explicitly lead with LLM coding agents and concise, reliable full-stack authoring. All 48 current site checks pass in Chromium/Firefox, including goal-order assertions and 320px–desktop layouts; GSX formatting checks pass. B084 records requested version-matched agent repair guidance, and B092 queues the styling/component discussion.
- [x] **B067 — Profile and optimize collection performance. First pass complete December 8.** The project authorized investigation and evidence-led optimization toward simplicity, runtime performance and build-speed goals. Profile generated Goose and the generic DOM bridge, preserve ownership/staging/keyed correctness, implement a reusable improvement, and rerun representative upstream cases. Retain original runs and publish measured before/after evidence without claiming broader parity. Batched adjacent fresh rows into bounded 128-row fragments, with no GSX/application changes. Run `20261209T051631Z-0703dd76` passed all six keyed gates and 54 CPU measurements: create 1k 85.9→50.5 ms, append 1k 96.1→54.6 ms, create 10k 1628.2→570.4 ms. Swap/removal were slightly slower in the small sample. Twenty collection checks, twelve publication gates (including retained summary URLs) and 35 website checks pass. [Investigation and queued next options](collection-performance.md), [raw before/after](../../results/collection-optimization.json), [warm build timing](../../results/collection-build-times.json). Keep further optimizations queued under B063 until selected.
- [x] **B068 — Cached collection DOM templates and compiled binding locations. Complete December 8.** The project authorized the first option after the Leptos review: cache static row DOM, clone it with compiler-generated binding locations, transfer only dynamic values in bounded batches, preserve staging/keyed identities/generations/Unicode/ownership, and compare against B067 before adopting it. No source-language or benchmark application changes. Adopted after run `20261209T060710Z-ff21dc70` passed all six keyed gates and 54 CPU cases: create 1k 50.5→42.7 ms, replace 1k 59.2→47.5 ms, create 10k 570.4→522.2 ms, clear 1k 36.6→21.5 ms. Update/swap total medians increased slightly while script decreased; retain the small-sample caveat. Twenty-six collection checks, twelve publication gates and 35 website checks pass. Combined changed-asset gzip cost is +2,746 bytes; warm component GSX/Wasm stages total about 18 ms. [Contract and evidence](collection-templates.md). Other B063 options remain queued.
- [ ] **B069 — Local grid/image assets. Cancelled; exclude from pickup.** The project clarified that the grid-image and media-player comments belonged to another terminal/project and asked us to ignore them. No asset caching or player changes are needed here. ID retained for history.
- [x] **B070 — Bulk collection clear/removal. Complete December 9, including quiet verification.** The project selected the next performance option: batch validated removal identities, use bulk DOM removal where safe, preserve static siblings, retained row state, staged publication, generation rejection and binding cleanup, then compare against B068. No new authoring syntax. Run `20261209T072023Z-7480794f` passed all six keyed gates and 54 CPU results: clear 21.5→17.9 ms (17% lower). Other totals were nonuniform; single-row removal recheck `20261209T073321Z-047ffba9` measured 20.7 ms at seven samples versus 25.6 ms in the full run and 20.1 ms baseline. Thirty-six collection checks and thirteen publication checks pass. Added interruption checkpoints/SIGTERM cleanup; retained the interrupted and intentional test attempts. [Contract, bounds, costs and evidence](collection-removal.md). The project subsequently confirmed background workloads were active and offered to stop them. Treat timing gains as provisional; the project confirmed readiness. Quiet matched run `20261209T074649Z-f303aa79` passed 18 case/build results at seven samples, measuring clear 21.6→16.3 ms (25% lower); other differences were small/mixed. Quiet six-framework run `20261209T075314Z-b11e563d` passed all 54 results and initially supplied the primary matrix; the final B072–B074 matrix supersedes it. Fourteen publication/integrity checks pass, preserving renderer bytes and distinct run groups. Other B063 options remain queued.



- [ ] **B045 — Incremental builds and unchanged-output preservation — partial: external-project stage cache implemented.** Added December 6 after inspecting current build behavior. Track transitive source/imports, src/compiler/toolchain versions, options, templates and external asset dependencies per target; skip unchanged GSX/native/Wasm targets, preserve identical generated files and invalidate only affected dependents. Cover no-op builds, one-page edits, shared dependency/compiler changes, missing outputs and failed builds. Existing launcher/runtime caches are useful but do not provide this application build graph. The project authorizes a reusable bounded stage cache for the new external-project workflow: content-verified inputs/outputs, toolchain/options invalidation, conservative shared dependencies, unchanged-file preservation and no successful receipts for failed or concurrently changed builds. Coordinate with B017/B032; this does not promise incremental C-function compilation or a complete general build graph. Four conservative starter stages now verify declared input/output bytes, actual compiler executable, source/stdlib roots and options. No-op output timestamps remain unchanged; CSS-only edits rebuild assets. Generic cache tests include real native/Wasm compilation, malformed/missing markers, helper/options changes and failed/concurrent builds; external-project tests add path spaces and generated-output symlink rejection. Stage metadata is atomic; output artifacts themselves are not transactionally restored after an interrupted/failed compiler. General import-precise graph discovery remains pending; see incremental-builds.md. December 11 bootstrap-safety slice implemented: shared POSIX locks, content/command/tool freshness checks and atomic successful executable replacement protect all nine Goose tool launchers. Rebuild failures, observed input edits and cancellation preserve the prior publication; owned process groups are drained on interruption. Executable/metadata commits remain separate, and this does not make general stage outputs transactional. See [contract](incremental-builds.md#compiler-bootstrap-coordination), tests/bootstrap.py and tests/tool_bootstrap_wrappers.py. Seventeen focused bootstrap checks, nine-wrapper cold/warm/backdated-input contracts, existing project-cache/starter/compiler checks, browser binding checks, editor checks and fresh external-project browser resumption pass. Other B045 import-precise cache/watch work remains open.

  **Completed bounded increment December17: reuse import-free module source.**
  Skip the redundant read/normalization/validation/hash when no imports can
  replace the source context; preserve importing-module restoration. Actual
  Linux open counts, unchanged generated artifacts/raw hashes, invalidation,
  module native/Wasm, diagnostics and unsaved LSP-overlay proofs pass. Small
  alternating docs-page comparison ~17–18% faster; no whole-site claim or
  compiler flag change. [Contract/evidence](incremental-builds.md#import-free-module-source-reuse--implemented-december17).


  **Completed bounded increment December17: static HTML literal coalescing.**
  The Goose compiler accumulates adjacent literals with explicit dynamic/capture
  barriers. Exact fixture HTML/state/client/manifest and native/Wasm, captured
  boundary, keyed and Chromium/Firefox checks pass. Isolated clean-site generated
  C131.3→55.0MB; native build107.72→34.21s; build/package/startup366.71→284.75s.
  One observed before/after pair, existing prerequisites, no quiet-machine/full
  suite claim. Embedded constants remain; no external templates or compiler
  executable flag changes. [Contract](static-html-emission.md),
  [timing/evidence](website-build-timing.md#implemented-static-html-merging--december17).


  December 17 measurement: an isolated clean native website build took 365.28s;
  packaging plus relocated health startup reached 366.71s. Page GSX compilation
  was 149.24s, final combined native compilation 107.72s; page Wasm was only
  2.70s. Fourteen identical outer/inner builder calls repeated (10.02s later
  calls). Investigate coordinated target caches, repeated shared-example
  parsing and bounded parallel pages before changing the native compiler.
  [Scope, evidence and follow-ups](website-build-timing.md). This is the
  debug/bootstrap developer-preview configuration, excluding downloads and
  full browser/publication verification; no build optimization landed here.

  Follow-up profiling (December 17): isolated checked compiler C -O2 trial reduced
  representative documentation compiles from ~0.55s to 0.13–0.14s, with identical
  model/client/manifest bytes (three pages, three samples each; not a whole-site
  gain). Compiler checks retained; normal build settings unchanged. Native HTML
  functions account for87.86% of code-symbol bytes; investigate structured static
  HTML append coalescing before native translation-unit redesign. GCC debug-info
  removal showed only a modest single-run difference. Clutch/Goose profiler
  pinned source and licenses inspected; neither qualified/adopted. See the
  [follow-up report](website-build-timing.md#follow-up-profiling-the-two-largest-stages).


- [ ] **B029 — Wasm size optimization.** Measure unused static-data pruning, schema-specific/streaming JSON decoding, formatting/library costs and Binaryen optimization. Validate behavior after changes and measure complete delivery including JS/state, not only raw Wasm. December17 expansion: compare current per-route clients with one app-wide or route-group Wasm bundle, measuring repeated common code and cumulative bytes across navigation as well as first load. Include compression, asset cache identity/headers, changed-release invalidation, startup/memory and build costs; keep logical route/state outputs separate from network bundles. Prototype static grouping before assuming separately loaded shared libraries are necessary. B035 retains the dynamic-linking/ABI feasibility work. See [browser delivery review](browser-wasm-delivery.md). Queued for0.5, not implemented by recording the concern.
- [ ] **B030 — Memory/language conformance.** Native versus direct-Wasm feature/layout compatibility, fixed-region exhaustion, memory budgets, high-water growth and long-lived/disposed computation lifetimes. Establish an explicit ABI instead of assuming byte compatibility.
- [ ] **B031 — Browser/platform coverage.** Safari/WebKit, mobile devices, text-heavy cases and broader browser capability integration; Chromium/Firefox already have test coverage.
- [ ] **B032 — Build and iteration measurements. Partial: Gandr-only shared build-path baseline measured December18.** Cold/warm compiler builds, incremental changes, checking, development/release modes and test turnaround. Measure Goose compiler dogfooding on realistic source sizes. December 9 the project explicitly requested a future compile-time comparison between the Wasm implementations for the performance page (currently Gandr and Rust/Leptos). Compare equivalent application workloads with labeled cold, warm, incremental and unchanged builds; separate src/compiler/bootstrap and dependency setup from application compilation. Record toolchain, release/optimization flags, cache state, stage times (GSX/transpilation, compiler, linking/wasm-bindgen/wasm-opt where applicable), repeated samples and artifact sizes. Reuse B063/B033 for framework comparison and publication. Queued only; do not run this comparison or rebuild references until explicitly picked up.
- [ ] **B033 — Agent-authoring and framework comparison.** Acceptance success, time to working changes, generation/repair tokens, compiler repair cycles, source/review effort; compare equivalent complete applications against gweb, Leptos and practical alternatives. Include bytes, startup/first interaction, update latency, memory and server concurrency.

## Explicitly deferred ideas

- [ ] **B053 — Reassess Par adoption against implementation evidence.** Maintain [adoption review](par-adoption-review.md): evaluate selected ideas for authoring/runtime value, and revisit omitted linear/session types, universal channel foundations, stronger deadlock guarantees and termination proofs when concrete evidence warrants it. Checkpoints: compiled async pipeline, chunked multi-file processing, dynamic streaming SSR, representative full-stack/LLM authoring evaluation. Record retain/revise/defer/remove/investigate decisions; this is not authorization to implement all omitted ideas. Initial inventory completed December 7; evidence reviews remain pending.
- [ ] **B034 — Shared async retrieval and rendered-output reuse — deferred.** In-flight deduplication and completed-value caching keyed by operation, parameters and relevant context; multiple reactive consumers share a pending result/value without repeated fetches. December 7 expansion: configurable component-output reuse for matching declared inputs/dependencies, including genuinely static output, integrated with streamed rendering. Separate request-local sharing from cross-request caches, data from rendered artifacts, and shared values from multicast/replay streams. Define scope, validity/invalidation, dependency/context keys, shared-work cancellation and instance-safe HTML/state/binding metadata when picked up. The project requested recording these directions without prioritizing cache architecture now; see [Par discussion](par-design-discussion.md). December 10 clarification: native async readiness does not by itself provide cross-consumer deduplication, freshness or mutation invalidation. Integrate shared read identity/context keys with router preloading and actions through the same reactive graph, without a separate legacy createResource authoring model. Keep request isolation and shared-work cancellation explicit. See [application-state requirements](application-state.md).
- [ ] **B035 — Shared Wasm libraries and island splitting — deferred feasibility.** Revisit separately compiled libraries, coordinated linking/shared-memory ABI and independent island loading after page-level delivery works. Measure whether the download/startup savings justify toolchain and ownership complexity; shared modules are not assumed impossible. December17: first assess simpler app-wide/route-group static bundles under B029; reducing cross-route duplication does not inherently require a dynamic library. Preserve this item as a distinct later feasibility review, not a prerequisite for grouped delivery.
- [ ] **B036 — Svelte-style templating — deferred evaluation.** Compare the same composition, list, async boundary and server-operation examples against GSX, including agent error/repair behavior. GSX remains the current authoring format.
- [ ] **B037 — String representation, including UTF-16 as the primary representation — deferred evaluation.** December 9 the project explicitly requested revisiting UTF-16 as the primary string representation, rather than only an optional UI encoding. Keep current UTF-8 while this is parked. Compare browser-focused and whole-stack UTF-16 against UTF-8, including boundary transcoding versus JS string construction/copying, backend/network conversion, memory/copy traffic, Wasm/delivery size and pointer-free resumption. Preserve consistent public string semantics across targets; UTF-16 code units are not Unicode characters. Measure ASCII, multilingual text and surrogate-pair cases before choosing. Batching and JS string handles remain alternative investigations; no representation change or implementation is authorized by this backlog entry.

## Completed foundations

- [x] **B038 — Local Goose/Wasm feasibility and concurrency experiments.** Native/backend and browser start/join behavior, failures, cancellation and memory reuse; [prototype](../../examples/interop/README.md), [evidence](../../results/prototype-checks.json).
- [x] **B039 — Bounded binary resumption proof.** Native state transfer into final Wasm storage with DOM preservation and validation; [resumption](../../results/resumption.md).
- [x] **B040 — Nonblocking native reactor prototype.** Concurrent HTTP fan-out, deadlines, cancellation, bounded blocking pool and shutdown; [architecture](server-architecture.md). Production extensions remain B023–B028.
- [x] **B041 — Typed async runtime/graph experiments.** Paired and dependent tasks, coherent refresh, supersession and scoped disposal; [slice](reactive-slice.md), [graph](async-graph.md). The reusable task API is now B003; language integration remains B004–B007.
- [x] **B042 — Initial GSX components and official adaptations.** `signal`, bare reads/writes, scalar memos, static composition/live integer props, generated SSR/bindings/resumption; [language](solid-language-prototype.md), [examples](../../examples/reactivity/examples/README.md).
- [x] **B043 — Compiler dogfooding in Goose.** Python compiler replaced by native Goose implementation, nine migration parity cases, 197 existing checks plus eight compiler CLI checks; [compiler guide](../../src/compiler/README.md), [migration](../../results/compiler-migration.json), [CLI checks](../../results/goose-compiler-checks.json).
- [x] **B044 — Durable backlog and answer-log workflow.** Created this file, [responses.md](responses.md) and repository [agent instructions](../../AGENTS.md), December 6, 2026. No implementation backlog item was started by creating this inventory.
- [x] **B048 — First owned stream runtime and operators.** Implemented December 6 after the project approved B047's proposed first slice. Composable Goose library: interval, debounce, sample, with-latest, combine-latest, bounded FIFO zip and switch-latest work/cancellation/completion routing. Scope-owned storage, explicit terminal events/capacity failures and stale callback guards. Real browser clock/demo at `/streams`; native/Wasm virtual conformance. [Runtime guide](stream-runtime.md), [source](../../src/runtime/streams/streams.goose), [62 focused checks](../../results/streams-checks.json), [ASan/UBSan evidence](../../results/streams-sanitizer-checks.json). Full suite passes 288 checks. GSX syntax/general async lowering and native libuv integration are not claimed by this slice; B047 tracks remaining work.
- [x] **B049 — Scalar scheduling foundation for core GSX.** Implemented December 6 on returning to core work: separate pending write queue, committed reads, accumulating compound/updater targets, microtask commit-before-DOM-before-effects, explicit source/host flush, nonpublishing latest projections, net-zero suppression and callback disposal guards. Native/Wasm plus real Chromium/Firefox batching checks pass. Schema/manifest format 4 keeps old scheduling snapshots out; committed image remains 104 bytes. [Contract](reactive-scheduling.md), [source example](../../examples/reactivity/Scheduling.gsx), [14 scheduling checks](../../results/reactive-scheduling-checks.json), [native sanitizer](../../results/reactive-scheduling-sanitizer-checks.json). At this milestone the suite passed 309 checks; B003 now adds reusable typed tasks and B004 is next. B002 retains broader scheduling scope.

## Current performance follow-ups — authorized December 9

- [x] **B071 — Performance-page optimization descriptions. Complete December 9.** Added all seven requested mechanisms plus the three new refresh/copy mechanisms as short GSX-authored descriptions at `/performance#optimizations`. The final six-framework matrix is `20261209T090313Z-4d338aa2`, all 54 measurements passed. The growing history crossed the prototype HTML cap; typed HTML now has a separate 1 MiB cap within the existing 16 MiB aggregate bound, and the site replies immediately if response submission is rejected. All 35 site checks and 14 publication checks pass, including retained raw downloads. No benchmark workload or collection renderer changed for the site-shell fix.
- [x] **B072 — Selective collection row invalidation. First slice complete December 9.** Conservative AST dependency guards skip unrelated row bindings; eligible scalar/key equality expressions route to old/new matching identities. Opaque/general expressions retain scans; arbitrary drafts still inspect keys/records. Validation scratch is separate from the committed index. All 54 collection checks pass. Final matched run `20261209T194241Z-e3c6dd27` measured selection 6.5→5.6 ms (14% lower), script 1.1→0.7 ms. Swap script was similar after removing an unnecessary reorder index rebuild; total remained slightly higher. No legacy selector API, new authoring syntax or general store completion. [Contract, all attempts and limitations](collection-refresh.md).
- [x] **B073 — Cache retained-update bridge metadata. Complete December 9.** Register root/row target and attribute descriptors once; updates send binding IDs and dynamic values. Experimental ABI is format 4 / cached-template-v3. Wrong scope/unknown descriptor rejection, root ownership after clear, Unicode and boolean attributes pass within 54 Chrome/Firefox collection checks. Immutable stage snapshots/diagnostics are retained; no separate timing win is established for metadata caching. [Evidence](collection-refresh.md).
- [x] **B074 — Reduce collection value copies. First slice complete December 9.** Three owned Goose buffers rotate committed/staged/scratch roles, removing accepted-draft and commit copies while preserving one isolated draft initialization copy. Borrow record reads, copy only changed slot snapshots, and bypass reconciliation for unchanged key sequences. Repeated accept/reject/commit tests preserve values and stabilize Wasm memory high-water usage. Combined B072–B074 changed-asset gzip size is 653 bytes smaller; five warm GSX/Wasm component builds total about 23 ms with compiler already built. Update/append timing benefits are unproven; broader ownership/COW/store changes remain out of scope. [Contract and measurements](collection-refresh.md).

- [x] **B075 — Bounded benchmark-history pagination. Implemented December 14.** Retain every run and raw download while bounding individual history documents as the archive grows. B071 raises the separate typed HTML cap to 1 MiB and avoids silent site response rejection; plan static page/group boundaries before that cap is reached. Do not drop failed attempts or rewrite finalized runs. Recording this follow-up does not authorize its implementation.

- [x] **B076 — Profile and reduce collection bookkeeping. Complete December 9.** Added separate generated-Goose phase profiling; a fixed-record snapshot comparison cost more than bulk copying. Removed that guard, narrowed validation/index entries to i32, cleared only an adaptive validation window, and reused the committed key index before matching. All 54 browser collection checks, eight native ASan/UBSan + Wasm model checks and 11 compiler checks pass. Goose-only nine-workload smoke and matched comparisons pass: update script 3.9→3.5 ms, total 28.4→24.8 ms; swap script 3.2→1.7 ms, reproduced at 3.2→1.6 ms with reversed order/15 samples. Swap total remained slightly higher, so no overall swap speedup is claimed. Tables use 512 KiB less storage; Wasm is 732 raw / 97 gzip bytes smaller. The runner now defaults to Goose-only; full framework statistics refresh is explicitly deferred. [All attempts, evidence and limits](collection-bookkeeping.md). Broader dirty-row tracking and other B063 work remain queued.

- [x] **B077 — Wasm delivery-size comparison on the performance page. Complete December 9.** Added a GSX table at `/performance#wasm-size` using exact saved Gandr/Leptos build artifacts, with raw/gzip Wasm, supporting JS, combined totals, build IDs and compression/exclusion notes. Goose Wasm is 31.4 KiB gzip versus Leptos 70.9 KiB; with supporting JS 40.0 versus 75.6 KiB. No Leptos rebuild or reference timing rerun. All 35 site checks pass, including exact table cells, provenance links and mobile layouts; the complete timing matrix is unchanged. [Exact input files/hashes](../../results/collection-bookkeeping/wasm-size-comparison.json). Compile-time comparison is queued under B032.

- [x] **B078 — General collection dirty-row refresh. Complete December 9.** Arbitrary synchronous helper edits use schema-generated semantic comparison and dirty positions; conservative scalar/structural/opaque paths remain. Dense-list fallback limits list/discovery overhead. All 74 browser collection checks, nine native ASan/UBSan + Wasm runtime/text checks and both upstream keyed gates pass; final smoke covers nine workloads. Quiet matched final run `20261209T214153Z-d5e435a3`, with candidate first, measures update script 3.3→2.1 ms (36% less), total unchanged at 23.2 ms. Selection/swap results are mixed. Alternating 100-sample no-op-DOM diagnostics find sparse/no-op CPU 70–81% lower and dense work 4–5% slower. Wasm costs +513 gzip bytes. Adopted with tradeoffs explicit; prior attempts retained and the complete reference matrix unchanged. Website evidence and Wasm sizes updated. [Contract, raw runs and diagnostic samples](collection-dirty.md).
- [x] **B079 — Gandr/Leptos tradeoffs and optimization roadmap pages. Complete December 9.** Added `/docs/leptos` covering actual per-label signals versus record discovery, DOM/bridge costs, both GC-free memory approaches, delivery, unproven build/LLM goals and framework gaps, with official guidance links. `/optimizations` and `/performance` share completed, candidate-awaiting-timing and ordered planned lists. All 38 site checks pass across Chromium/Firefox and phone/desktop layouts; the primary six-framework matrix is unchanged.

- [x] **B080 — Goose-written browser bindings generator. First slice complete December 9.** `scripts/gbind` builds the native Goose generator and lowers pinned, unmodified Webref DOM/Fetch definitions into ordinary typed Goose and matching JS host metadata. Default catalog selects 23 operations with inheritance/mixins, nullable/scalar/text values, checked JS failures, owned handles, EventListener dispatch/cleanup and text-Promise polling. Schema mismatch, stale/cross-scope handles, malformed packets, callback reentry/traps and unsupported selected definitions are guarded. All 24 Chromium/Firefox conformance checks, 16 generator CLI checks and 11 existing GSX compiler checks pass. Error diagnostics are explicitly limited to 512 UTF-8 bytes with a truncation flag; no native unwind or original thrown-object preservation is claimed. Broader WebIDL/overloads/aliases, richer callbacks, automatic closure/dispatch lowering and a B003 Promise adapter remain follow-ups, not full-platform or GSX async completion. [Contract/example/evidence](browser-bindings.md).

- [x] **B081 — Release requirements and public checklist.** Completed December 9: the project selected a self-hosted developer preview first. [Release plan](release-plan.md) records the decision, proposed six preview criteria, critical integration path and open discussion choices. The GSX-authored [public checklist](../../website/routes/roadmap.gsx) at `/roadmap` has 24 stable R-gates, explicit Open/Partial statuses, acceptance conditions and implementation B-ID references; production readiness and full Solid 2.0 functionality remain separate milestones. Added navigation, escaped source views for the plan/backlog and queued B082–B086 gaps. [41 HTTP/Chromium/Firefox site checks](../../results/site-checks.json) pass, including reference integrity, exact source text, no-JS behavior and 320–1440px layouts. Preview acceptance details and the issue-tracker recommendation remain proposals. This completes planning/publication, not the checklist features; recording them does not authorize implementing them all. Deferred ideas remain parked. December16 follow-up: concise `/roadmap` pending rows now group the existing connected-app, preview, beta and1.0 milestones, with post-launch reviews/investigations separate. The original detailed checklist and all24 R-gates are preserved at `/roadmap/details`; canonical B-status filtering and curated short remaining-work descriptions drive the overview. Publication/visual checks are in progress under build/roadmap-review.
- [ ] **B082 — Developer CLI and framework distribution. Partial: external starter and application commands implemented.** Release planning: a pinned, installable toolchain/CLI, project starter and workspace conventions, documented dev/build/check/test/deploy commands, production artifact packaging and clean-machine verification. Reuse B017/B018/B045 for routing/assets/incremental builds; no particular package manager or new implementation language selected. December 10 the project authorizes a parallel implementation pass beginning with a self-contained native website distribution and clean-working-directory verification. Evaluate reusing Pixi for locked native/tool dependencies and named tasks (mise is another candidate); retain only framework-specific CLI/scaffolding responsibilities in Gandr rather than inventing a dependency solver. The first `build/dist` bundle now passes relocation/asset integrity checks from a copied temporary directory; `scripts/package-dist.py` and [distribution contract](distribution.md) retain platform/libuv limits. The Goose-written `scripts/gandr doctor` now validates actual upstream version tokens, the Linux x64 host and required build prerequisites, with optional test-tool reporting and nonzero failure status. Its shell host probes do not install/download tools; first use compiles the cached CLI. CLI argument/missing/version/host checks pass. [Developer command](developer-cli.md) and [manager research](toolchain-management.md) document scope; the project authorizes a minimal external-project starter and Goose-owned build/check/dev commands, using the current installed native/Wasm toolchain and one supported synchronous resumable profile. Acceptance: create outside the checkout, build/run it, change a component, rebuild only affected stages and verify actual behavior. Coordinate B045/B011/B001. Toolchain distribution and clean-machine installation remain pending. Package-manager adoption and publishing a channel remain undecided. The current batch includes an isolated Pixi environment experiment, without replacing the default toolchain. The project additionally requests a managed installation/update process that can fetch version tags without requiring users to run Git commands. Discuss project-level version pins, explicit upgrades, retained prior versions/rollback, a separately selected development channel and eventual prebuilt release bundles; a managed tagged source checkout is an early-distribution option. This records updater requirements, not authorization to initialize Git, edit the current .git metadata, publish releases or implement the updater during the current starter batch. B093 now records the requested batteries-included framework direction; the starter should provide coherent defaults and first-party integrations rather than leave each application to assemble the stack. scripts/gandr new/check/build/dev now works outside the checkout using a strict Goose-parsed manifest, canonical Minimal.gsx, generated native SSR host and page Wasm. Fresh external starter browser proof passes Chromium/Firefox, real SSR, retained DOM interaction and exact artifact receipt validation. Development serves reserved port 5590 and builds once; watching/HMR remains B120. Optional locked Pixi proof succeeds with real Pixi GCC/libuv, native/Wasm compilation and external starter reuse; Pixi is viable, not rejected or adopted as mandatory. Clean-machine toolchain installation/updating, broader profiles and deployment remain pending; see developer-cli.md and tools/environments/pixi/README.md.
- [ ] **B083 — Application security and auth integration. Queued.** Release planning: explicit client/server-only boundaries; secrets excluded from client artifacts; input/wire validation, authentication/session/provider integration, authorization enforcement, CSRF/origin/cookie/CORS policy and safe HTML/URL handling. Provide tested reference integrations rather than assuming we must build a new authentication system or ORM. Coordinate B012/B016/B023/B027; choose details during design, not by this entry.
- [ ] **B084 — Compiler/runtime developer diagnostics and agent repair guidance. Partial: first compiler CLI slice implemented December 11; broader coverage remains queued.** Release planning: map generated native/Wasm/bridge failures to GSX sources, distinguish errors/cancellation/traps, actionable unsupported-feature diagnostics and debugging instructions. December 10 the project requires Solid-style text guidance when the transpiler reports a problem: stable diagnostic codes, source locations, a concise explanation and supported correction, with a code-specific pointer into a repair guide shipped with that toolchain version. Keep a short supported-syntax/limits reference for agents; examples must match the failing compiler profile, not imply unimplemented features. December 10 governing assertion: static typing, compiler validation and lint rules should help agents detect and repair mistakes while authoring. Prioritize fast checks and incremental feedback, thorough coverage of supported constructs, precise original-source locations, stable actionable messages and supported fixes; distinguish errors from warnings and unsupported features. Prefer one shared rule/diagnostic catalog across compiler, CLI and future editor/lint integrations to avoid conflicting advice. The first slice adds opt-in `--diagnostics text|json` output with format 1, one fail-fast JSON record on stdout, quiet successful output across default/async/async-view/collection profiles, trustworthy parser locations (file, line, Unicode-codepoint column), explicit null locations where semantic provenance is unavailable, and three conservative repair hints for bare signal reads, `signal`/`untrack(...)`, and read-only props/derived signals. [Contract](diagnostics.md), [source-backed code-only test/example](../../tests/diagnostics.py), [focused pass log](../../build/logs/diagnostics-resume-agent.log). It does not add codes, AST/source maps, fix-its, recovery, an LSP, runtime error/cancellation/trap mapping, or complete include-derived semantic spans. Coordinate B045 latency/invalidation and B011/B092 inherited-input/style-contract checks as those designs land; do not imply all application behavior can be proven statically. [Design and sources](design-and-plan.md#agent-authoring-diagnostics-and-styling-december-10). Coordinate B001 executable guide examples, B059 formatting, B082 distribution and B017/B045 fast iteration. Semantic completion/LSP and richer HMR remain optional improvements until explicitly made release gates. The first slice is implemented and verified; broader diagnostics/repair-guide emission remains queued.
- [ ] **B085 — Release engineering and compatibility policy — in progress.** Release planning: supported OS/architecture/browser/toolchain matrix, dependency/update policy, reproducible packages, notices, versioned API/wire/state/asset contracts, migrations/changelog and known-limit documentation, release CI and support/security-reporting process. Full Solid 2.0 functional coverage remains the 1.0 target unless the project explicitly approves exclusions; a developer preview is not parity or production certification.
- [ ] **B086 — Accessibility and progressive-enhancement validation. Queued.** Release planning: keyboard/focus behavior, labels, loading/error announcements, first-party example audits and graceful pre-activation/no-JS form/navigation behavior. Define the supported accessibility/progressive-enhancement contract and test it with B012/B021/B031; do not promise automatic application-wide compliance.
- [x] **B087 — Public capability example explorer.** Completed December 9: `/examples` and eight nested pages provide a grouped tree sidebar and GSX/Wasm Code/Preview controls. The [Goose catalog](../../website/examples/catalog.goose) lists nine real examples; [Goose generation](../../tools/examples.goose) reads their source files rather than duplicating snippets. Eight existing native/Wasm demos execute in lazy same-origin frames and retain state across view switches; the raw bindings fixture is explicitly code-only. Runtime-only/bounded limits are labeled. [48 HTTP/Chromium/Firefox site checks](../../results/site-checks.json) pass, including exact source text, every preview's behavior, sidebar links, keyboard switching, history, no-JS source/direct links and 320–1440px layouts. [13 compiler CLI checks](../../results/goose-compiler-checks.json) include supported frame markup and URL/attribute rejection. Fixed the shared bridge's optional legacy boot-status label. [Workflow](../../website/examples/README.md) and AGENTS now require a related source/catalog/preview/test update as each capability lands. This publication does not complete B001/B015 or implement compiler async lowering. December 9 extension: the two compiled async examples bring the explorer to eleven source-backed entries and ten executing previews; all 48 site checks and the full regression suite pass. B001 extraction remains queued. The B016 server-function example extends this to twelve source-backed entries and eleven live previews, verified by the same 48 site checks; its backend capability is a controlled public lookup, not a database. December 10 navigation fix: embedded async record/server-function/signal demos target the top-level page for their source links, returning to Code instead of nesting the website in Preview. The explorer now clicks those real iframe links and checks top-level navigation/source content in Chromium and Firefox; all 48 site checks pass.

## Website and branding — requested December 10

- [x] **B088 — Landing content and Learn/Reference documentation structure — current structure complete for0.1 December17.** Learn and Reference have distinct navigation, grouped supported topics, source-backed articles/examples and a native heading outline with independent browser scroll tracking. Why Gandr explains the framework goals and credits Goose's language benefits without adopting upstream performance claims. Canonical articles are standalone Markdown under docs/learn and docs/reference, mounted through GSX layouts; the guided tour is B091. Source views expose the actual Markdown/templates and shared source. Existing native outline/navigation evidence is retained; the0.1 close-out adds12 Chromium/Firefox guide observations covering exact code/source, upward/downward outline selection, working Counter preview, navigation, terminal output and no-JavaScript reading. Evidence: build/initial-closeout/docs-browser-checks.json. Unsupported feature topics remain B104; major visual design remains B089. This closes the existing documentation structure, not Solid documentation/API parity.

- [ ] **B089 — Modern developer-facing visual redesign and chain-reaction hero background. Partial: local visual design and both animation modes implemented; final visual review and public distribution treatment pending.** The visual direction calls for a modern, dynamic, polished developer aesthetic, taking inspiration from Railway and SolidJS while retaining our own identity. Improve typography, code presentation, hierarchy, navigation, spacing and responsive layouts; do not copy Goose’s look. Specific hero concept: a decorative animation **behind the main text** with spheres/dots travelling toward small clusters; impact causes an outward burst whose dots aim at other clusters, producing a continuing chain reaction. Many additional particles drift slowly through the background. Preserve that directed cluster-to-cluster behavior rather than reducing it to generic floating particles. Keep text/CTAs readable, respect reduced motion, provide a useful static presentation and bound animation/CPU/GPU cost. Choose implementation during pickup, preserving Goose/GSX app logic and generic browser capabilities. Coordinate B088/B090/B086; the later direct December19 instructions authorize the local implementation; publication remains separate.

- [ ] **B090 — Gandr brand, logo and companion mascot — partial: name selected December 10.** **Gandr** is the preferred working name, paired with Goose, with recorded candidate-domain availability; [name-ideas.md](name-ideas.md) already tracks Gandr/gandr.dev and prior name/domain research. Explore a distinctive logo and/or character that complements Goose’s mascot, suitable for the website, docs, repository identity and small icons. Gandr was selected on December 10 (B097); logo/mascot exploration remains queued. Preserve existing-use/domain evidence and verify current details when the naming/domain task is picked up. This entry does not confirm exclusive name use, register a domain or authorize renaming packages/source URLs. Coordinate the identity with B088/B089. December 11 scope: produce a faithful vector SVG replica of the supplied PNG, with rendered visual/numerical image comparison and iterative refinement. A dedicated subagent produced `website/public/logo.svg`, a reproducible tracing helper, rendered comparisons, a labeled 520px light/dark comparison sheet and a SHA256 manifest under `build/logo-svg`. Main-agent visual review rejected a striped candidate; extending scanline coverage fixed that defect. The selected SVG uses 37,634 vector shapes without embedded raster and is 3989634 bytes versus the 682,094-byte PNG. It is a close approximation with shading/rasterization differences and a substantial size cost, not an exact or compact hand-vectorized master. The original PNG and live site references remain unchanged; final brand/mascot work and any production asset switch remain open.

  December18 follow-up: produce a standalone mascot without the Gandr lettering
  or bottom connector decoration; reconstruct and even the neck/base currently
  occluded by the wordmark, preserving the face, expression, colors and outline.
  Preserve the original PNG and all prior vector attempts. Create a clean
  transparent master, then evaluate a compact true-vector SVG using image-model
  SVG output or VTracer/contour tools; render and compare at several sizes and
  on light/dark backgrounds. Prefer layered shapes to thousands of raster cells.
  No exact font name is known from the image or existing notes; do not invent
  attribution. For a separate wordmark choose an explicit licensed font and
  record it. First model to evaluate: GPT-Image-2.6 Sunburst, whose
  [official guide](https://developers.openai.com/api/docs/guides/image-generation)
  documents edits and SVG output; [VTracer](https://github.com/visioncortex/vtracer)
  remains a tracing candidate. Evaluate fidelity rather than assuming a best
  model without comparison. Queued; finish B333/B328 first.

- [x] **B091 — Gandr by Example introduction — current guided tour complete for0.1 December17.** docs/learn/by-example.md starts with attributed Goose foundations and direct upstream Why Goose/Features/tutorial links, then progresses through real GSX signals, props/composition, async dispatch, server functions and the complete browser-persisted ToDo sample. Source-linked fences display actual Goose/GSX files and expected native output; the Counter and async program use the shared Code/Preview player, without hand-maintained executable copies. The learning path, Reference overview and Learn sidebar link the tour.12 Chromium/Firefox checks verify actual source bytes, working Counter controls, page/outline links, Markdown Source and no-JavaScript readability. Six standalone-document checks and28 extractor/provenance checks pass. Broader tutorials, unsupported APIs and an editable playground remain separately tracked; this does not make the minimal consumer starter support all async profiles. Evidence: build/initial-closeout.

  January 1 follow-up: the [Goose learning track](../learn/goose.md) puts a
  runnable program before the storage model, separates the main language
  concepts into short lessons, and links covered and omitted topics to the
  relevant upstream sections.

- [ ] **B092 — Styling strategy and accessible component primitives. Design queued December 10.** Evaluate a small Gandr/GSX component layer with tested behavior/accessibility (keyboard, focus, dismissal, semantics and lifecycle), separate from its visual theme, taking guidance from shadcn's use of headless primitives. The project prefers concise component markup over repeated utility-class lists. Chosen authoring direction: ordinary CSS, shared semantic classes/components and CSS-variable design tokens; component CSS isolation and override rules remain to specify. December 10 addition: evaluate **CSS colocated in the component source file**, preserving ordinary CSS rather than requiring repeated per-element utilities. Compare single-file style blocks and compiler-extracted/scoped CSS approaches, with Vue/Angular and Solid ecosystem approaches as references to investigate. Define selector isolation, explicit global/shared styles, theming/overrides, dynamic values, diagnostics/source locations and per-route CSS extraction/deduplication; avoid assuming same-file CSS requires runtime CSS-in-JS or inline style attributes. Exact syntax remains open. Treat concise agent authoring with ordinary CSS as the accepted working assumption; no CSS-versus-Tailwind comparison or agent trial is required to adopt it. Decision December 10: **Less, Sass and SCSS are excluded**, including optional first-party preprocessor integrations. Migrating projects should translate their styles to standard CSS rather than preserve those authoring languages. Ordinary CSS is the canonical styling language; same-file syntax/scoping is still to be designed. December 10 state/selector decision: keep stylesheet definitions static; reactive UI state primarily adds/removes semantic classes. Preserve ordinary descendant/child/sibling selectors, structural pseudo-classes, inheritance and the cascade rather than expanding styling into per-element utility lists. Scope transforms must preserve selector meaning within documented boundaries; cross-component reach and genuinely continuous runtime values remain design questions. This is an agent-authoring preference, not a claim that relational selectors or parent-class updates are inherently faster. See the latest selector decision in design-and-plan.md. A small theme/token vocabulary means documented standard CSS custom properties for shared colors, spacing and typography, not another DSL or an exhaustive utility system. Tailwind remains an unselected earlier idea, not a promised alternative authoring path. Neither a shadcn port nor a new styling DSL is selected. Keep normal correctness/browser validation and measured performance claims separate from that authoring decision. Required inherited styling/theme contracts versus ordinary CSS inheritance are the next B092/B011 discussion; no typed styling syntax is accepted yet. Coordinate B011 composition, B012 DOM/forms, B086 accessibility, B018 assets and B033 agent trials. [Discussion and tradeoffs](design-and-plan.md#agent-authoring-diagnostics-and-styling-december-10). This entry authorizes investigation when picked up, not implementing a component suite now.

  December 14 follow-up discussion: evaluate compile-checked required CSS custom-property/theme contracts and local/shared stylesheet class-name validation under B092/B084. Retain ordinary CSS; consider @property vocabulary for supported value types, explicit dependencies for externally supplied styles, warnings for unresolved classes and hard errors only for defined required contracts. Standard cascade, legitimate unstyled marker classes and dynamic names prevent blanket guarantees. Exact syntax/scoping/severity remain open; [discussion](design-and-plan.md#checked-css-dependencies--discussion-reopened-december-14-b092b084). No implementation authorized by this question.

- [ ] **B093 — Batteries-included full-stack framework defaults. Design queued December 10.** The project requires an integrated framework in the spirit of SolidStart, with a more complete first-party experience rather than requiring every developer/agent to assemble the framework. Governing preference reaffirmed December 10: minimize the language/API surface and choose one canonical way per task; allow a second only for a concrete distinct need. Do not accumulate equivalent syntaxes, styling languages or migration compatibility modes. Judge additions by required agent context and repair effort, not just source length. Inventory the application setup and integration work users would otherwise repeat, then define coherent defaults across routing/typed navigation, data/server functions, async/reactive UI, styling/themes/accessibility components, forms, assets/build/dev tools, testing, deployment and documented auth/database integrations. This is a product direction and requirements task, not a promise that every listed integration exists or that we must write every dependency ourselves. Reuse suitable libraries behind supported first-party adapters where appropriate; keep the Goose native/Wasm model and concise agent authoring central. Map the selected defaults into B081 release gates and B082 starter/distribution, keeping developer-preview scope separate from production readiness and full Solid 2.0 coverage. Coordinate B017/B092 and existing domain-specific backlog items instead of duplicating their implementation. Recording does not authorize implementing the whole framework now.

- [ ] **B094 — Editable example playground: browser compiler or isolated server execution. Deferred discussion, December 10.** The project requires revisiting editable walkthrough/examples where changes compile and execute with visible output. Evaluate two delivery modes: an on-demand, cached src/compiler/toolchain running locally in browser Wasm; or server-side compilation/execution in an isolate, with Cloudflare as one candidate. Verify each host can support dynamic compilation/instantiation and the required memory, filesystem/import adapters, CPU limits and isolation; do not assume Wasm support alone proves Cloudflare compatibility. The full local pipeline needs both the Gandr GSX-to-Goose transpiler and Goose-to-Wasm backend, runtime/library inputs, diagnostics and preview initialization; compiling only the transpiler is insufficient. Direct Wasm generation could avoid shipping a C compiler, even though our native path uses generated C. Compare download/memory cost, cold/warm compilation, cancellation/restart, restricted preview capabilities and server cost/abuse controls. Keep it in a dedicated playground or explicit Edit action so normal docs do not download a compiler. Start with browser-capable examples; native/database/server-only capabilities need a separate supported host or explicit fixtures. Reuse actual B087/B091 examples and B001 checks. Cloudflare feasibility note December 10: ordinary Workers document precompiled Wasm instantiation and partial experimental WASI; running a precompiled compiler there does not establish that its newly generated output can also execute there. Revisit a verified execution facility, external runner or browser execution separately; see [deployment environments](deployment-environments.md). **Discussion/feasibility only; no implementation authorized.** Guided lesson/editor/preview layout is the preferred tutorial direction if browser compilation proves viable; record starter/reset/solution flow and use the same checked fixtures as documentation. December 10 Solid tutorial investigation: current editor is CodeMirror 6, browser-worker Babel/Solid compilation, sandboxed iframe preview and a Chii/Chobitsu embedded inspector. These are separate parts, not a browser-native editor API. [Evidence and Gandr implications](tutorial-playground.md); research does not authorize implementing the deferred playground.

- [x] **B095 — Adopt Apache License 2.0 for project-authored work. Complete December 10.** The project selected Apache-2.0 to follow Goose and goose-to-wasm. Added the full root license and README scope, Apache-2.0 metadata for the prototype and VS Code extension, and license packaging for future extension artifacts. Third-party and archived upstream licenses remain intact. Editor licensing revision is 0.0.3; the earlier installed extension and archived verification evidence remain historical. This changes licensing/distribution metadata, not language behavior. Verification: root/extension license equality, package/lock metadata and VSIX license asset checks pass. The editor suite passes 13 grammar and 14 formatter checks on rerun; its first run hit an intermittent empty-output/JSON failure in the unusual-executable-path fixture. No formatter runtime change was made for licensing.

- [x] **B096 — Clickable component definitions in website source views — implemented for captured components and registered examples December17.** December 10 route-specific Source links show the compiled build's exact Markdown and applicable GSX template chain, with a shared-components link. Semantic clickable component/shared-module navigation remains queued. The project requires to follow components directly from the Source view: clicking a GSX component reference opens the actual authored component definition/source, then allows following its child components. Resolve references against the same route/shared/include inputs used to build the viewed page, including source-backed example generation where applicable. Show exact escaped authored text with useful definition anchors and back/history navigation. Distinguish intrinsic HTML tags, unresolved/dynamic names and generated code; do not link arbitrary matching words or expose unrestricted filesystem paths. Preserve current source fidelity, highlighting, keyboard/no-JS navigation and explicit source allowlists. Coordinate B057/B087/B017/B084; this addition is recorded while B001 remains active. December 10 extension: Source must be route-specific and show all authored inputs for a template-backed page: original Markdown, the applicable GSX layout/template chain and navigable component/shared-module definitions. Generate the source tree from resolved build provenance, keep exact text/paths/anchors tied to the published build, and label any optional generated representations separately. Do not substitute generated output for authored inputs or always open the home route. [Source inspection requirements](content-and-rendering.md#source-inspection--b096).

- [x] **B097 — Rename the project to Gandr, keeping GSX. Complete December 10.** The project selected Gandr as the project name. Update current first-party website/docs/readme/editor branding and generated presentation labels; keep GSX, upstream Goose attribution and saved benchmark/source provenance intact. Existing internal artifact identifiers and installed extension identity can remain compatible unless distribution work explicitly migrates them. No domain registration is requested. Coordinate B090 mascot/logo and B001 source-backed documentation builds. Current website, root/docs copy, generated route titles and performance presentation labels use Gandr. The installed GSX extension is Gandr (GSX) 0.0.4 with its existing compatibility ID. Apache-2.0 remains selected. Existing saved benchmark artifacts keep their original names and checksums; no performance rerun occurred. The complete regression suite and 13 grammar/14 formatter adapter checks pass; initial editor fixture failures were sandbox child-process EPERM, resolved by running the checks outside the sandbox. [Verification](../../results/gandr-documentation-regression.json).

- [ ] **B098 — Markdown content pages rendered through GSX templates — partial: static slice implemented December 10.** Goose-written bounded Markdown/frontmatter lowering, matching nested GSX templates, required string metadata, named indexes, source-backed example directives and exact authored route/template Source snapshots now power /docs/routing and /docs/leptos. A source-backed /examples/markdown page supplies the native preview. [Working contract](markdown-content.md), [30 content checks](../../results/content-checks.json) and ASan/UBSan compiler checks; broader content catalogs, rich metadata, general GSX/async children and SSG remain open. The following requirements describe the broader target. The project requires content-heavy pages authored in Markdown, using shared GSX templates for layout/navigation/head metadata and supported interactive content. Dogfood this for substantial Learn/Reference content after the feature lands. Specify route discovery, typed metadata, content slots, headings/anchors, links/assets, code highlighting, original-source diagnostics and raw HTML policy. Preserve B001's single authored source for compiled/tested code and live examples; do not paste copies into Markdown. Plain Markdown plus explicit source/component references is the starting direction; no general MDX expression language or exact frontmatter/directive syntax is selected. December 10 accepted requirement: expose parsed frontmatter as typed template input and support required metadata fields. Missing/wrongly typed required fields (or a missing block when fields are required) must fail the content/site build with original Markdown locations and schema references, rather than throwing a new Goose runtime exception. Required fields need explicit optional/default treatment; exact schema/format/nested-layout rules remain design work. See [frontmatter contract](content-and-rendering.md#typed-frontmatter-as-layout-input--b098b011). December 10 folder-collection requirement: expose typed Markdown page descriptors (generated route URLs and validated frontmatter) for automatic indexes/sidebars, while applying layouts independently to each matched page. Generate the catalog from canonical route/content discovery; listing metadata must not execute all pages or eagerly bundle their bodies. Accepted collection defaults: direct folder members, explicit nested/tree selection and optional frontmatter ordering with deterministic fallback. Exact ordering field/tie-break rules, index inclusion/filtering, schema composition and transitive invalidation remain to specify. Exact catalog API remains proposed; [collection requirements](content-and-rendering.md#folder-content-collections--b098b017). Coordinate B011/B017/B045/B060/B088/B091/B100; [requirements](content-and-rendering.md). The static Markdown/template slice is implemented and dogfooded by the site; the broader requirements above remain queued. Matching Solid-style layout file/directory discovery now composes static Markdown layouts outer-to-inner without per-page wrapper imports. Applying these layouts to general GSX pages and runtime/async children remains unsupported, as specified in the working contract.

- [ ] **B099 — Shared application libraries and module imports. Partial: local GSX components/types and bounded ordinary Goose helper/enum/record packages implemented.** Project-local dotted GSX imports provide transitive discovery, cycle/duplicate diagnostics, source provenance and dependency fingerprints. Ordinary Goose package imports support checked scalar, enum, bounded text and nominal flat i64/bool record arguments/results; B293 adds the record-input bridge, and December17 adds bounded u8[..N] text fields in record results; December20 also copies those bounded live UTF-8 fields into imported record arguments before the helper call, with capacity guards and actual native/Wasm proof. Portable relative helper closures are supported under B307. Native project builds and filesystem check roots derive package imports from compiler metadata. Remaining: imports across async/server/layout inputs, general packages/exports, richer nested/collection record arguments, explicit visibility and server/browser/shared capability integration. Preserve Goose's module model rather than introducing a competing module system. Coordinate B009/B011/B017/B045/B082 and B027 host profiles; [implemented contract](application-modules.md) and [requirements](content-and-rendering.md).

- [ ] **B100 — Per-route SSR/SSG and direct static hosting. Partial: per-route prerender selection and mixed delivery implemented under B313; whole-site export under B281/B288. Bounded public assets implemented December17.** The project requires mixing request-rendered routes with pages generated as HTML during the build and served directly by the hosting platform without invoking the application executable. Specify typed per-route rendering configuration, parameter enumeration, build-time data access, generated HTML/state/assets, metadata/redirect/404 handling and deployment manifests. Preserve independent choices of rendering time and browser interactivity: SSG can still include page Wasm, while live server functions still require a backend. B027 adapters must configure static/dynamic/API route precedence and actual host bypass; pure-static builds should reject unresolved request-only/live server dependencies unless an external backend is configured. December20: gandr.dev serves prerendered documentation and browser assets directly through Cloudflare Static Assets; typed calls/actions and live streams use its server-Wasm backend. This verifies website host bypass but does not complete the generic consumer adapter or dynamic route enumeration. Coordinate B017/B018/B019/B027/B060 and B098 Markdown templates; [requirements and references](content-and-rendering.md). The first synchronous build.goose URL selection and host-neutral manifest are implemented under B313; richer routing, deployment and regeneration remain open. December17 capability clarification: current hosts serve explicit generated/registered asset lists, not a configurable arbitrary public directory. Specify a conventional public asset directory or build.goose asset mounts, MIME/cache behavior, export copying and static/dynamic/API precedence as part of this follow-up; preserve the current generated asset boundary. This note does not start that implementation.

- [x] **B101 — Organize design documentation and integrate starter branding.** December 10: moved 41 root design/spec Markdown files to docs/design, retained root README/AGENTS and updated authored links, source-serving paths and tests. Historical results/provenance remain unchanged. Added docs/README.md, recorded the guided tutorial/editor direction under deferred B094, and used the supplied unchanged website/public/logo.png in navigation, hero and favicon with an explicit PNG response. The project then requested doubling the large landing logo: desktop is now 520px (previously 260px), with a 400px mobile target capped to available width and a later scroll handoff. The desktop example panel now starts 32px below the navbar independently of the text column, which retains clearance below the large logo. Removed the navbar links to landing-page anchors (Language and How it works), retaining the separate page links. Examples is the first navigation item. The hero now describes a fine-grained reactive framework built on linked Goose, with first-class signals, concise people/LLM authoring, explicit runtime/build-speed targets and appreciation for SolidJS/Leptos. The project requested an oversized landing logo crossing the navbar region, with a compact sticky-navbar logo revealed after scrolling; CSS uses a generic host-provided scroll measurement for that presentation. Browser/site verification covers asset bytes and display; final identity work remains B090.

- [x] **B102 — Preserve browser Back/Forward cached pages. Implemented December 10.** The project reports intermittent blank pages after Back. The shared Wasm bridges currently dispose/remove roots on every pagehide, including persisted history-cache transitions. Preserve the existing document, Wasm state and listeners for persisted transitions, retain cleanup on final/nonpersisted exits and explicit disposal, and verify repeated cache lifecycle events plus real Back/Forward navigation in Chromium/Firefox. Apply the guard to Solid, customer, graph, task and region demo bridges; this is lifecycle correctness, not a client-side router. Implemented persisted-event guards without one-shot handlers, preserving cleanup after repeated cache entries. [32 Chromium/Firefox history checks](../../results/history-checks.json) cover original root/state/listener retention, async refresh, task clocks, final cleanup and two real five-page Back/Forward sweeps. Browser automation reloaded rather than cache-restored the real history entries in this run; deterministic persisted-event tests exercise the cache branch explicitly.

## Source notes

This inventory consolidates [design and plan](design-and-plan.md), [project notes](project-notes.md), [Solid compatibility](solid-compatibility.md), [language prototype](solid-language-prototype.md), [server architecture](server-architecture.md) and their linked experiments. Historical proposals remain evidence of ideas, not proof of implementation or fixed size/performance guarantees.

- [x] **B103 — Make Benchmarks the primary comparison page. Implemented December 10.** The project requires renaming Performance to Benchmarks. Put the current comparison at /benchmarks, retain saved run history under /benchmarks/history and preserve the old /performance entry as a compatibility link. Updated navigation, cross-links, headings and source/build/test mappings. The compatibility entry includes query/trailing-slash forms and the old page Source URL. New HTTP/browser checks pass; saved measurement data and raw artifact URLs are unchanged, with no benchmark rerun.

- [ ] **B104 — Review missing documentation topics with their missing features — in progress: detailed Solid coverage inventory.** The project directs that mirroring Solid's sections/subsections must not publish unsupported features as if they work. [Coverage matrix](documentation-coverage.md) maps missing topics to existing implementation IDs and requires both feature implementation and Learn/Reference/example/test documentation at pickup. Review choices before implementation; partial supported slices may be documented with explicit limits. The supported-slice Learn pages `/docs/concepts/stores` and `/docs/building/todo` and Reference `/docs/reference/update` are implemented, with actual profile bounds. The draft guide embeds the canonical StoreUpdate.gsx via a compile-checked registry entry; the ToDo guide links the real project/config views and running preview. Missing-feature topics remain discussion work. No placeholder deployment guide or wholesale adoption of Solid's JavaScript API surface. Coordinate B088/B091 and each linked owner. December 11 audit corrects stale retry/integer-only-callback/one-component-owner wording and adds sections for static async composition, boolean callbacks, explicit refresh, stream delay, named cycles, bootstrap safety, verification scope and project source tabs. Boolean callback code is included from its real compile-checked source; cycle diagnostics now have a source-backed CLI explorer entry. [Coverage audit](recent-implementation-documentation.md). Broader missing-feature documentation and stronger B001 associations remain open. The project now explicitly picks up B104: expand the topic map into a detailed current Solid Learn/Reference inventory, map each topic/API to Gandr support, existing B IDs, docs and real examples, then deliver missing work in reviewable feature/example/article increments. Preserve minimal Goose-native authoring rather than copy every JavaScript helper. Use focused checks during development; defer the full suite until the project agrees the increment is ready. Navigation discovery now covers 62 Learn pages, 35 tutorial lessons and 224 exact Reference links, with local support/docs/examples, B-ID ownership and acceptance mappings. Detailed article bodies and target API semantics are reviewed per selected packet; navigation completeness is not parity certification. [Learn inventory](solid-learn-inventory.md), [Reference inventory](solid-reference-inventory.md), [review workflow](documentation-review-workflow.md). The learning path and glossary form the first reviewable documentation increment; full project testing awaits review agreement.

- [ ] **B105 — Mutations/actions and optimistic writes, with documentation — partial: explicit server form actions.** Missing from the current mirrored documentation outline. Discuss a canonical explicit side-effect/mutation authoring model distinct from rerunnable reactive reads, including duplicate invocation, retry/idempotency, cancellation versus completion, coherent publication, optional optimistic state and rollback/error recovery. Coordinate B002/B005/B012/B016/B052/B083. When an agreed slice is implemented, add Concepts: Mutations, Building Apps: server writes/forms, precise Reference entries and tested real source examples. No API spelling selected and no implementation authorized by this backlog request.

- [ ] **B106 — Review the Svelte add-on and web ecosystem for Gandr capabilities. Partial: research prepared, adoption discussion pending.** The project requires visiting installable Svelte integrations (including formatter modules such as Prettier) and discussing whether Gandr needs their functionality. Inventory every current official sv add entry, distinguish community/editor/build integrations, record purpose, fit, existing Gandr coverage, proposed implementation owner and eventual docs/example/checks. A first [primary-source inventory](svelte-tooling-review.md) is prepared for discussion, including language-tools/LSP, VS Code and the actual Prettier Svelte module; feature adoption remains undecided. Start with the [official catalog](https://svelte.dev/docs/cli/sv-add): ai-tools, better-auth, devtools, drizzle, enhanced-img, eslint, mdsvex, paraglide, playwright, prettier, storybook, sveltekit-adapter, tailwindcss and vitest; also inspect the experimental catalog entry and custom/community add-on mechanism. Review language tools/LSP, VS Code, formatter plugins, check/type tooling, Vite/build adapters and relevant community categories separately. The project now authorizes a broader research pass covering widely used web-stack capabilities, including Better Auth, database/migrations, validation/forms, accessible UI, tests/tooling, content/search, deployment and supporting integrations. The [ecosystem integration review](ecosystem-integration-review.md) now extends the inventory with primary-source recommendations, existing B-ID/release-gate links and a distinction between reusable libraries/protocols, bindings, Gandr adapters and necessary implementation. Auth, database, forms/validation, accessible UI, typed routing and content/search recommendations remain proposals; this does not select Better Auth, an ORM, a security implementation or every ecosystem feature as a preview gate. Research does not authorize installing/adopting integrations or implementing a new auth/ORM/security stack. This is a dated initial inventory, not a claim that every community npm/editor plugin was surveyed. Adopt capabilities selectively, not JavaScript dependencies by default; preserve Goose-native src/compiler/tooling, the existing gsxfmt, ordinary CSS, and Less/Sass/SCSS exclusions. Do not reopen Tailwind or implement third-party adapters merely because they appear in the inventory. Coordinate B082/B084/B088/B092/B093/B104. Recording authorizes discussion/research at pickup, not installation or implementation.

  December 14 i18n discussion: research recommends Paraglide-style generated typed message functions as the closest Gandr API reference, with Lingui extraction and ICU/Unicode locale rules informing catalog/tooling design. No universal most-liked ranking was established and no API, message format, dependency or implementation is adopted. Request-owned server locale, reactive client locale, matching server/browser catalogs, type diagnostics, plural/formatting correctness and translation policy need design. [Research notes](svelte-tooling-review.md#internationalization-api-discussion--december-14).

- [x] **B107 — Private downloadable syntax/editor support — complete for0.1 December17.** Versioned VSIX0.0.7, portable Goose/GSX/Markdown-fence grammars and language configuration are generated from the real editor source, hash-checked and served by the native download allowlist. Standalone editor documentation covers installation/upgrading, manifest/checksum verification, workspace trust, formatter discovery and the compiler-owned native LSP's supported synchronous diagnostic profile. Packaging and all five asset checks pass; the full TextMate/formatter/thin-LSP editor tests pass with normal process execution, including the intentional metacharacter executable-path fixture. Evidence: build/initial-closeout/editor-tests.log and existing package/download manifests. Public Marketplace/Open VSX publisher/signing/distribution decisions are separately pending under B317; broader semantic editor work remains B312. No external publishing performed.

- [x] **B108 — Conventional repository layout. Implemented and verified December 10.** The project requires organizing the project like a normal Git project without initializing Git. Separate source/compiler/runtime, examples, tests, website assets and generated outputs; make root development commands coherent; move stray branding/naming research into appropriate folders. Update imports, build/test/source-display paths and documentation. Preserve existing .git metadata, immutable benchmark/results provenance, one-source examples and reserved ports; The compiler/shared libraries/runtime/server/browser hosts now live under src/, runnable sources under examples/, tests/package commands at the root, the site under website/, ports under config/ and naming research under docs/research. The monorepo layout is accepted by the project. packages/ reserves optional first-party libraries (B110), with no plugin engine added. Core build/run now uses Makefile (or direct native/Python commands); Node/npm are test tooling only. make build was verified with node/npm/npx blocked. Authored assets are staged into ignored build/public; the previous generated cache is retained temporarily outside the repo. Root npm test, editor checks, browser bindings and 74 collection checks pass. All 434 moved source/config/doc files are retained, and 3,022 protected archive/Git metadata files are byte-identical. [Layout contract](repository-layout.md), [migration evidence](../../results/layout-migration/summary.json). No Git initialization or benchmark timing run occurred.

- [ ] **B109 — Prebuilt documentation/site search and optional integration. Discussion queued December 10.** The project recalls static-site text indexing and wants to evaluate implementing it in Goose/Gandr for documentation search, potentially as an optional first-party plugin/integration. [Pagefind](https://pagefind.app/) and [Starlight's default Pagefind integration](https://starlight.astro.build/guides/site-search/) are likely reference points: build an index ahead of time and query it client-side without a search service. Initial indexing is explicitly a build-time operation that emits static files for the search field; browser query code still runs against those artifacts, with dynamic/runtime index generation reserved for later discussion. Discuss canonical route/heading/content extraction from the existing build, excluding navigation/duplicated snippet output, tokenization/Unicode, title/heading weighting, prefix matching/ranking, snippets/highlighting, stable section URLs, incremental invalidation and a bounded/versioned optionally chunked index. Goose should own index construction and search logic (native/Wasm); GSX supplies an accessible keyboard/search UI and the host supplies browser capabilities. Compare a small scoped implementation with a Pagefind adapter before deciding; no JavaScript search engine, plugin ABI or full search parity selected. Include feature implementation, source-backed example, Learn/Reference docs, deterministic result/ranking and payload/browser tests when picked up. Coordinate B088/B098/B100/B018/B045/B082/B106. Recording authorizes discussion, not implementing search during the layout migration.

- [ ] **B110 — Optional first-party packages and declarative build integrations. Discussion queued December 10.** The project expects substantial optional first-party libraries (search, accessible UI/shadcn-like primitives and future integrations) that other frameworks distribute separately. Give these a clear packages/ home distinct from core src/, whether or not independently published initially. Discuss one application config enabling selected packages/build integrations, ordinary Goose/Gandr imports for runtime libraries, a Goose-owned build-extension plan over canonical page/content/type manifests, declared inputs/outputs/dependencies/cache keys, ordered generation before asset hashing/publication and clean host/process boundaries. Static search (B109) is the first concrete build-time artifact producer; ordinary UI components (B092) need no hook unless they generate assets/metadata. Prefer typed data/artifact contracts over arbitrary build-script mutation or a new plugin DSL. The project narrows the source-package requirement to lightweight dependency/version management, rather than a full packaging/bundling/publishing system. Source locations may be Git repositories, local/shared workspaces or Internet-hosted source trees that follow an agreed manifest/snapshot protocol. Agents should be able to share source snapshots without mandatory commit/push/release steps. Discuss separating source location from exact content identity: resolved commits or content-addressed manifests/file hashes, a lock recording complete snapshots, explicit updates, immutable cached snapshots and explicit mutable local development. Validate an entire remote snapshot before using it to avoid mixed-version files; exact protocol, authentication, transitive-version policy and config spellings remain proposals. Git is one supported direction, not a mandatory transport. The existing native website runtime bundle is a separate deployment artifact; it does not imply adopting a source-package archive/registry system. The project favors source dependencies identified by Git repository pointers, avoiding a separate registry where practical. Upstream pinned Goose already supplies repository/ref imports, cached fetches, local paths and a flat root-declared dependency model; evaluate reusing that before writing another resolver. Discuss resolved-commit locks, explicit updates, local overrides, conflict diagnostics, offline/cache behavior and native/browser capability compatibility. Keep host-tool/environment management (Pixi) distinct from application-source dependencies; Gandr GSX imports/build-graph integration remain B099 work. Exact config spelling, hook phases, registration/distribution/versioning and safe diagnostics remain proposals; [package/build-extension discussion](build-integrations.md) records the proposed boundaries and next questions. Future runtime indexing must reuse the library independently of build hooks. Coordinate B082/B093/B099/B098/B100/B018/B045/B106/B108. Record configuration, package authoring docs, real examples and cache/rebuild/integration checks when implemented; no plugin engine or package APIs implemented by the current layout work. December17 accepted direction: local workspace packages must use the normal managed inclusion/dependency/build pathway; repository URLs and publication are optional source locations, not prerequisites. The website should dogfood this path for its optional first-party packages. See build-integrations.md.

- [x] **B111 — Implemented features and unified public roadmap/burndown — completed December 10.** The project requires an implemented-features listing and a visible detailed burndown, then explicitly asks to merge the latter with the existing roadmap. Keep /roadmap as the single status destination: retain its canonical R01–R24 release gates and append build-generated B-ID work entries from this Markdown backlog, with explicit completed, partial, in-progress, queued, deferred and cancelled states. /features lists completed work only, with profile limits, evidence/example links and links into the corresponding roadmap entries; partial implementations stay on the roadmap. Reuse canonical backlog text/status rather than copy a second editable checklist; present supported partial slices through a reviewed capability catalog. Keep both pages usable without JavaScript, link them in navigation, validate generated IDs/statuses/source fidelity, and preserve original release-gate acceptance text. December 10 extension: group completed Features entries into readable categories and show a short summary with expandable details. Use canonical backlog status and exact detail provenance; distinguish this UI from the separate B116 asynchronous-publication requirement. Goose owns generation; Python only orchestrates. No separate competing burndown page or blanket production/full-parity claims. Implemented by `tools/capabilities.goose`, with content/status mutation tests and 58 site checks across Chromium/Firefox, including grouped completed-only entries, full B-ID inventory, retained R gates, narrow layouts and no-JavaScript access. [Publication contract](public-status.md).

- [x] **B112 — Verified terminal output beneath Goose examples — completed first native slice December 10.** The project requires an Output section below website code displays for ordinary Goose programs showing their actual terminal stdout. Reuse build-verified executions/publication receipts and exact authored sources rather than handwritten output copies. Start with standalone native Goose examples in the public explorer, preserving line breaks and escaping; keep GSX live previews distinct. Runtime-library and browser-capability snippets must identify their execution context when standalone terminal output is unavailable. Source inspection of server/library implementation files does not authorize executing arbitrary code during an HTTP request. Implemented three source-backed Goose Output sections in `/examples/goose-basics`, `/examples/goose-inline` and `/examples/goose-references`, plus Getting Started. Publication verifies registry/source/display receipt hashes and rejects missing or stale evidence; exact output and live/no-JavaScript explorer checks pass in Chromium/Firefox. B001 retains broader executable documentation/test-association work. Coordinate B001/B087.

- [x] **B113 — Complete example projects and application explorer — completed first ToDo project December 10.** The project requires full runnable applications showing real build/configuration and shared project files, beyond single-file capability demos. First project is the ToDo reference app (B022), initially using browser persistence, with a later backend extension. Keep each app in its own conventional directory with README, source, supported configuration/build/run path and tests; website source tabs show selected exact files from the built project, with a Running App tab and eventual repository links. Generate presentation from the real files rather than duplicated code; preserve explicit client/server/profile/deployment limits. Recommended follow-ups for discussion: a small issue tracker (master/detail, reusable forms, validation, server functions and persistence), a live dashboard (parallel requests, refresh/cancellation and stream updates), and a Markdown blog/docs starter (typed frontmatter, layouts, content catalogs, search and SSR/SSG). These recommendations are backlog proposals, not authorization to implement all follow-ups. Implemented `examples/apps/todo`, a build/hash manifest, six exact project source views and the live `/apps/todo/` preview. Goose owns task data, mutation, filtering and bounded serialization; generic browser capabilities provide input/storage. Project/source receipt checks and 19 Chromium/Firefox application checks pass. This delivers the chosen browser-persistent first project, not backend persistence or the broader B022 full-stack gate. Coordinate B022/B087/B096/B099/B109. December 11 viewer enhancement completed at the project's request: replace per-file disclosure arrows with a filename tab group inside Code for ToDo and every multi-file project viewer, default to the primary source, preserve Preview/file selection and show exact authored file bytes without duplicate primary display. Chromium/Firefox checks verify six exact sources, Enter/Space selection,320–1440px layouts and retained source selection through Preview; results/source-file-tabs-20261211.json. December 11 steering: separate complete apps into a canonical Samples section (`/samples`, `/samples/todo`) instead of the teaching Examples tree. Complete sample sources/config/styles remain intact and should be downloadable/reusable with the same result; preserve legacy destinations or redirect them. Future full applications belong in Samples. Coordinate B121 teaching markup cleanup; this new section is authorized alongside the active conditional-mount slice.

- [ ] **B114 — Precompressed rendered-output cache — partial; complete prerendered identity/gzip cache implemented.** December30: selected filesystem-site pages now build gzip sidecars, validate identity/encoded hashes and renderer/policy identity, retain bounded immutable bytes and deliver negotiated representations with ETags/304 independently of live encoders. The focused actual consumer/socket proof passes: build/precompressed-responses/checks.json. Component/input-dependent reuse, Brotli variants, compressed-fragment assembly and performance measurement remain deferred; coordinate B034/B020/B362. [Current scope and remaining work](../roadmap/B114.md).

- [ ] **B115 — Extract a reusable native server package. Queued December 10.** The project requires separating the generic native web server from Gandr application/compiler code so it can be maintained and used independently. Begin as a package within the accepted monorepo, with optional independent distribution later. Existing src/server/transport.c is a bounded libuv capability layer; src/server/reactor.goose still directly imports website/demo/generated models. Define a reusable transport/reactor/response API, application dispatch boundary and separate demo composition root; avoid dependencies on GSX/site content in the generic package. Preserve deadlines, cancellation, generation/identity safety, bounded admission/output, shutdown behavior and fixed test-port configuration. Consider an interface for already encoded immutable response bodies under B114, with correct ownership and backpressure. Keep current prototype HTTP limitations explicit; extraction does not establish production HTTP, TLS or deployment support. Coordinate B023/B024/B026/B027/B082/B110. Implement after agreed package/API boundary, with independent native examples and existing reactor regression checks; no separate repository or external publication requested now.

- [x] **B116 — On-demand feature details through a server endpoint — completed December 10.** The project requires placing content in separate files during the website build so the server/browser can load it asynchronously, in the context of categorized expandable Features details. The project clarifies that this is website behavior: fetch details only when expanded, using a server endpoint for specific build-generated detail files. It is separate from per-route SSR/SSG and does not introduce a language construct or a general framework fragment API. Preserve Goose-owned content generation, source provenance, static allowlisted URLs, cache/invalidation hashes, accessible loading/failure states and a usable no-JavaScript path. Avoid a second JavaScript application model; browser code may supply the generic fetch/presentation capability. Coordinate B111 and the existing native static-asset transport. Keep the endpoint bounded and allowlisted; The Goose build emits content-hashed detail fragments and a bounded preloaded allowlist; the generic disclosure host fetches once on expansion, reuses successful results and supports failure/retry. Mutation/manifest/escaping tests and Chromium/Firefox lazy-request, direct-link/no-JavaScript, unknown-path and source-fidelity checks pass. [Contract](public-status.md); no general fragment framework API is claimed.

- [x] **B117 — Format authored source for readable Source views. Completed December 10.** The project requires readable multi-line source on website Source pages. Reused the existing Goose-written GSX formatter rather than introducing another formatter: all 61 authored GSX files under website/examples pass check mode and a second-pass idempotence check; the existing 22 formatter/compiler-equivalence checks pass. Applied upstream Goose format to all 95 authored Goose files under src/website/tools/examples (81 changed, 14 already formatted), with no parse errors and a passing native formatter check. Generated outputs, dependencies, benchmark sources/archives and historical results were excluded. Build/source-fidelity verification follows the new sources; B059 retains the formatter implementation contract. Native formatter output preserves existing code line breaks rather than adding a full statement-reflow pass.

- [ ] **B118 — Fluent HTML/component builder API. Design discussion queued.** The project requires evaluating a Leptos-inspired alternative to GSX: typed builder calls that chain statements and nest child/component construction declaratively. Compare readability, ordinary Goose idioms, composition, discoverability and concise LLM authoring against the same GSX counter, keyed list and async component examples. Prefer ordinary Goose functions/library constructs where practical rather than new keywords; assess whether a second authoring form earns its language/API cost under the minimal-surface goal. Both forms should feed the same component/binding/ownership model, preserving signals, typed callback/prop authority, native/Wasm behavior, SSR/resumption and future async output semantics rather than creating another runtime. Discuss interoperation, diagnostics, formatting/source views and equivalent checked examples before selecting an API. GSX remains the current canonical authoring format. Coordinate B011/B004/B010/B033/B059/B084; recording this idea does not authorize implementation during the current external-starter batch.

- [ ] **B119 — Component-rich Markdown, analogous to MDX. Design discussion queued.** The project requires Markdown-like content files that embed executable Gandr components, beyond B098 static Markdown/templates and the existing source-example directives. Reuse real GSX components, typed props/shared imports, document metadata, layouts and native/Wasm rendering rather than introducing a JavaScript/React MDX runtime. Discuss one canonical extension/embedding/import spelling, static versus interactive components, scoped signal/async ownership, server-only capability separation and diagnostics at the original content location. Preserve source-backed documentation/examples, frontmatter validation and build provenance so Source views expose the content, layout chain and referenced components without duplicated code. Include compile/native/browser checks, failed/missing component/prop diagnostics, incremental dependencies and correct page-level assets when an agreed slice is implemented. Coordinate B098/B099/B011/B001/B096/B018/B092; ordinary Markdown remains appropriate for plain content. Recording this requirement does not start its implementation in the current starter batch.

- [ ] **B120 — State-preserving development reload and hot replacement. Partial: CSS, compatible single-root scalar replacement and opt-in automatic rebuild coordination implemented; broader reload queued.** The project identifies hot-patching/hot-swapping while retaining development state as a key full-stack workflow requirement. Start with stylesheet replacement, then compatible synchronous component/Wasm replacement that snapshots writable sources by stable component/binding/key identity, restores type-compatible values, recomputes derived state and reconnects DOM/events. Define reset/migration behavior for changed types, removed/new state and incompatible structure; never treat an old linear-memory image as valid under a changed schema merely because both modules use Wasm. Preserve ownership, event generations, queued-write/flush semantics and cleanup/cancellation of old async work. A persistent native dev coordinator can rebuild/restart an application worker while browser state survives; backend in-memory state, active requests and external resources need explicit transfer/drain contracts. No hot native function replacement or open-resource migration is implied. Initial acceptance: set count to 7, edit markup or a derived formula, apply the new build and retain count 7 with correct derived output, no duplicate events/effects and no stale completion. Add failed-build retention, CSS-only, selective reset, disposal and native/Wasm/browser evidence. Coordinate B082/B045/B007/B008/B004/B019/B084; ordinary dev builds once; B292 adds opt-in scalar source watching, failure retention and restart coordination. General HMR and broader state migration remain pending. Memory/lifetime direction recorded at the project's request: authored signals are lowered into persistent owned state, not retained component call-stack frames. Today the default client emits module-level State image and Writes values (`src/compiler/emit.goose`); async locals that survive suspension use generated continuation frames. Goose distinguishes the native call stack from compiler-managed scoped data stacks, and either a global or a long-lived owner can retain data without a GC. Replacement should occur between event turns after the current handler finishes, at a defined coherent publication boundary; specify the treatment of pending writes/held async work. Capture logical persistent source values, initialize the new module/owner, restore compatible state and recompute derived values. Ordinary temporary locals and the executing instruction position are not preserved. Existing pointer-free bounded images help validate/copy current data, but changed schemas and future referenced/growable values require typed migration/serialization rather than arbitrary memory copying or retention of an old CPU stack. Keep production resumption validation strict; a development migration path must be explicit. This is design direction, not working hot replacement. Record/design only during the current starter batch.

December16 B120 update: B267 now verifies opt-in `GANDR_DEV_STATE=1` transfers compatible single-root synchronous i64/bool source values after an explicit successful rebuild/restart, recomputes derivations, preserves the old UI on failed builds, and excludes dev assets/APIs from production. Actual Chromium/Firefox and relocated-consumer evidence is under build/away-dec16. General watching, keyed/async/effect/rich migration and native resources remain open. Earlier fixed-process-only statements describe the previous milestone.



## Active autonomous implementation pass — December 10

The project explicitly authorizes continued priority-ordered pickup with a few parallel
agents while away, superseding the normal one-item stop for this pass. First
close the existing history/publication regression, extend B001 receipt coverage
and verify/implement the bounded B002 callback/nested flush gap. Advance only
dependency-ready accepted work; keep deferred/design-discussion items parked,
with source-backed examples and evidence for landed slices. This is not an
authorization to publish/deploy externally or make unselected API decisions.

December 11 current B007/B004 pickup: implement compiler-assigned static child lifetimes, scoped cancellation/event guards and independent publication for disjoint changes. Shared-input changes remain coherent. Supply a real GSX example, native/Wasm lifecycle checks and Learn/Reference documentation; defer broad testing until review. The additional Why Goose accordion and explicit attribution for Goose-derived documentation are authorized alongside this pickup.

December 11 continued pickup: B007/B010/B011 bounded Show when={boolean} mounting. One component child per branch, static branch slots with renewed generations, cancellation/draining and DOM removal/replacement. False branches do not start work; remount resets local state. No nested Show, fallback, keyed conditional values, boundary APIs or arbitrary dynamic component types in the first slice. Focused native/Wasm/sanitizer/browser checks and actual example/Learn/Reference text; full suite remains deferred.

- [x] **B121 — Concise teaching markup with shared presentation — completed first teaching slice.** December 11 the project requires removing nonessential class/id attributes from teaching examples and documentation snippets so the demonstrated feature is easy to read. Keep actual presentation using shared ordinary CSS and host wrappers; preserve necessary behavior/accessibility attributes and attributes whose subject is styling itself. Display the same canonical files that are compiled/tested; never show stripped copies. Full application samples retain their complete markup, CSS and configuration. Update selectors/evidence without weakening behavior checks and keep B001 source fidelity.

B121 verification: 25 current teaching component sources contain no incidental class/id attributes; full ToDo source and stylesheet remain intact. Shared site CSS and semantic/compiler-owned test selectors preserve appearance and behavior. B113 now has Samples pages and a deterministic exact-source ZIP with checkout/toolchain prerequisites; public archive bytes are startup-validated by the Goose server. Eleven teaching/Samples publication checks pass, alongside the 25-source audit and exact archive validation; full suite remains deferred.

December 11 completed review packet evidence: [conditional children, teaching cleanup and Samples](../../results/batches/conditional-samples-20261212T033204Z/manifest.json). B007/B010/B011 broader ownership/composition work remains partial; B121's first teaching cleanup is complete. At that historical checkpoint B005 first Loading was the next proposal; its completed bounded slice is now recorded under B122.

- [x] **B122 — First Loading readiness and retained refresh.** Completed first bounded slice under parent B005. `Loading fallback={static HTML}` wraps one async-owning child, starts eligible work eagerly, publishes first fallback/content and retains ready DOM during coherent refresh. A Show child may return Loading; removing it cancels exclusive work, while remount resets state/readiness with fresh generations and stale-event/result rejection. Synchronous/zero-field children need no fallback. Completed native SSR resumes without refetch; pending images reject. Up to eight nonnested boundaries, four async signals, 63 fields and 64 instances. Nested Loading was deferred here and is now covered by B123; external async props, reactive/component/async fallbacks, Show/For inside Loading, dynamic head, on/reset, isPending, Errored/Reveal and streaming remain open under B005/B020/B052. [Contract](loading-boundaries.md), [actual source](../../examples/async/Loading.gsx), `/examples/loading`, `/docs/concepts/loading` and `/docs/reference/loading`. Focused evidence: 23 lifecycle cases on native/Wasm and ASan/UBSan, 15 compiler acceptance/rejection/ABI checks, nine Wasm/resumption checks and 18 Chromium/Firefox publication checks. The job-draining wakeup regression is covered in both existing async owner profiles. Markup-valued fallback formatting gains stable first-pass layout and compiler-equivalence coverage; 30 formatter checks also pass under ASan/UBSan over 92 authored GSX files, plus 17 editor adapter/13 real TextMate checks. Full suite and broad sweeps remain deferred.

Loading review packet: [selected sources and focused evidence](../../results/batches/loading-20261212T043233Z/manifest.json). Next proposed B005 work is nested Loading and nearest-boundary readiness; not started.

Completed pickup: B005 nested Loading with nearest-boundary readiness and independently settling nested fallbacks; continue focused feature/example/Learn/Reference validation, with full suite deferred. The project also requests CSS in Source views at the index and every applicable directory level (B096), and a separate simple three-layer black/orange/light-gray SVG trial without deleting the detailed SVG (B090).

B096 CSS Source increment: Goose route discovery now records global and per-directory ancestor CSS, including pathless groups; snapshots are deduplicated across pages. Index/docs Source aliases and shared Source views include applicable exact CSS. The served global CSS uses the same build snapshot. Eleven focused native/discovery/cache tests and four Chromium/Firefox Source publication checks pass. This does not implement stylesheet autoload/scoping or semantic component navigation.

- [x] **B123 — Nested Loading and nearest-boundary readiness.** Bounded B005 extension: each field belongs to the nearest boundary, nested work starts eagerly, outer content can reveal with inner fallback, and an inner result may settle behind a hidden ancestor without DOM/events/effects. Materialized range tracking avoids duplicate/missing inner placement. Synchronous wrappers reveal inline; shared refresh remains coherent. Show removal cancels nested work and remount renews generations. Nested-only manifest format 8 / async-view-loading-v2 / ownership 4; flat format 7 and non-Loading 5/6 retained. Up to eight total boundaries and four async signals; richer fallbacks/external async props/on/reset/Errored/Reveal/streaming remain pending. [Source](../../examples/async/NestedLoading.gsx), [contract](loading-boundaries.md), `/examples/nested-loading`, Learn/Reference loading guides. Thirteen native/Wasm/ASan/UBSan lifecycle cases, three Wasm/resumption checks and 16 Chromium/Firefox nested publication checks pass. Existing 23 flat lifecycle cases, 15 compiler checks, nine flat Wasm/resumption checks and 18 flat browser checks also pass. Full suite deferred.

Nested Loading/CSS review packet: [selected sources and focused evidence](../../results/batches/nested-loading-css-20261212T061942Z/manifest.json). Next proposed: B052/B005 typed failure and Errored contract, starting with owned error values and retry/escalation decisions; implementation requires that API discussion. No automatic pickup.

B090 layered study: a separate `website/public/logo-layers.svg` now uses three paint groups (black silhouette/outline, dark-orange bill, flat light-gray head/neck) and four fitted paths derived from source masks. Rounded bill/right-neck extraction defects were corrected after visual review. The deliberately cropped base-layer study omits lettering, wheels, eye and shading; it is not a full replacement. Detailed `logo.svg`, original `logo.png` and live PNG references are preserved. Reproduction helper and rendered comparison are under `tools/trace_logo_layers.py` and `build/logo-layers`; exact delivery sizes and comparison diagnostics are in the review packet. B090 remains partial.

Current design pickup: the project explicitly requests parallel agents for B052/B005 typed failures and the Errored API, plus one additional darker-gray logo layer. This authorizes concrete design proposals and the separate logo pass; new authoring APIs remain proposals until reviewed. Existing runtime/error-boundary completion claims do not change. Preserve prior logo variants and implement only one new gray shade.

B052/B005 design review packet is ready: [consolidated proposal](error-boundary-review.md), with separate typed-failure/runtime and Errored API investigations. Recommended named typed fallback receives `FailureInfo` and scoped `reset: fn()`; pending refresh retains success, failure selects the error fallback, retry retains that fallback until recovery. This is a proposal requiring review, not compiler/runtime implementation or a completed Feature. Proposed gates cover owned failures/fallback lifetime, real retry UI, completed-error SSR/resumption and later frame-local/domain recovery. The roadmap links to the proposal.

B090 next-gray pass: separate `website/public/logo-layers-gray.svg` adds exactly one medium-gray shade over the preserved base; source-derived mask and fitted contours, comparison and byte/hash checks are in `build/logo-layers-gray`. Existing base SVG, detailed SVG and original/live PNG remain unchanged. Exact sizes/evidence are recorded in the associated metadata and logo design notes.

December 12 next development pickup: implement B052 internal owned failure/retry state, safe bounded public projections, scoped reset capabilities and generated async-owner integration. Preserve B003 tasks/lifetimes and existing coherent publication; do not expose unreviewed Errored GSX syntax or claim error-DOM/SSR-error-image support. Add a real ordinary-Goose runtime example and focused native/Wasm/sanitizer tests plus affected docs/publication checks. Full suite/broad sweeps remain deferred.

- [x] **B124 — Owned failure/retry state foundation.** First internal B052 slice: per-generated-job component/attempt identity, owned private task error and separate checked safe public projection, first failure latching, scoped single-use reset capability, pending retry retention, recovery clearing and cancellation/disposal separation. Canonical Goose tasks/lifetimes reused by both async owner profiles. Invalidation revokes old reset authority before frame reuse; initial failure can recover without a prior committed view; unrelated jobs remain independent. [Contract](failure-runtime.md), [Goose example](../../examples/async/FailureRecovery.goose), `/examples/failure-runtime` shows exact checked native output. 61 native/Wasm/sanitized runtime cases and ten generated-owner cases pass. Internal lifecycle interop is not Errored GSX syntax, fallback rendering, a callback API, error SSR/resumption, rich error RPC, shared tasks or general frame-local catch; B052/B005 remain partial. Existing visible failure behavior stays diagnostic-only. Full suite deferred.

December 12 active pickup: B005/B052 compiler-generated Errored fallback and scoped reset UI. Implement typed safe error display, retained fallback during retry, independent sibling progress and completed-error resumption; focused checks and source-backed Learn/Reference/example publication before completion. Full suite remains deferred.

December 12 pause requested by the project during B005/B052 Errored implementation. Compiler/model/owner integration and actual example are authored; 30 generated-owner lifecycle cases pass native and ASan/UBSan, with latest Wasm built but expanded parity/resumption still to run. Earlier 11-case parity and nine CLI checks passed. Learn/Reference/explorer source authored, not rebuilt/published. Browser integration, completed-error native demo handling, source-receipt refresh and final evidence remain pending. Resume from build/active-batch-checkpoint.json; do not mark completed.

- [x] **B125 — Compiler-generated Errored fallback and scoped reset.** Completed bounded B005/B052 slice: one static boundary names a pure `FailureInfo` / `reset: fn()` fallback. Refresh retains ready content; failure selects safe fallback; retry keeps it visible until coherent recovery. Failed retries renew generations; stale/duplicate/disposed resets and late completions reject. Independent siblings keep progressing, local state is retained and a superseded unpublished error does not replace healthy DOM. Completed safe error/success SSR images resume without refetch; pending images reject. Manifest format 9 / async-view-errored-v1 / ownership 5. Actual [source](../../examples/async/Errored.gsx), [contract](errored-boundaries.md), `/examples/errored`, Learn `/docs/concepts/errored` and Reference `/docs/reference/errored`. Source displays are generated from the same real file. Focused native/Wasm/ASan/UBSan lifecycle, resumption and compiler checks plus Chromium/Firefox publication verify this slice. Show/For on the same page, nested error/fallback escalation, rich/domain errors, server-function integration, general local catch and streaming remain open; B005/B052 stay partial. Full suite and broad-site sweeps deferred.

Current pickup: B005 Reveal ordering, authorized after the Gandr rename. Implement a bounded compiler slice over Loading with sequential/together/natural publication and collapsed sequential fallback tails; preserve eager work, nearest readiness, coherent refresh, conditional lifetime reset, source-backed docs/examples and focused native/Wasm/browser verification. Nested Reveal and Errored composition stay deferred. Full suite remains deferred.

- [x] **B126 — First Reveal ordering boundaries.** Completed bounded B005 slice: static sequential/together/natural policies over direct Loading slots, collapsed sequential fallback tails and eager execution. A later result can be ready but hidden; visible effects/events remain gated. Synchronous slots and nearest nested Loading readiness avoid artificial deep barriers. A whole group can live under Show; remount resets order and rejects stale work. Refresh retains ready content/local state; newer unflushed inputs prevent stale first release. Completed closed/open SSR resumes without refetch or DOM rewriting; pending and mismatched policy images reject. Format 10 / async-view-reveal-v1 / ownership 6, without additional task queues or serialized availability state. [Contract](reveal-boundaries.md), [actual source](../../examples/async/Reveal.gsx), `/examples/reveal`, Learn `/docs/concepts/reveal` and Reference `/docs/reference/reveal`. 134 generated-owner lifecycle cases pass native/Wasm and ASan/UBSan, 19 Wasm/resumption checks and 21 compiler checks pass; actual Chromium/Firefox publication checks cover every policy and collapsed frontier behavior. Existing Loading/Errored and required source-backed receipt checks pass. Nested Reveal/composite slots, keyed/dynamic membership, Errored/server-function composition and streaming remain pending; B005 stays partial. Full suite/broad sweeps and performance runs deferred.


- [x] **B127 — Replayable four-item Reveal comparison.** Together, sequential and natural groups each show the same four items and canonical 2000/4000/500/1000 ms delays. Independent Reset buttons remount only their own scope; Reset all restarts twelve requests. Literal keyed Show accepts synchronous bool/i64 identities, cancels retired work, drains before frame reuse and validates snapshot keys. Reveal permits sixteen async signals/Loading boundaries; non-Reveal profiles retain four/eight limits. Keyed pages use manifest 11 / ownership 7; Reveal uses async-view-reveal-v2. Source-backed Learn/Reference and the public example reflect the new contract. Twenty-two generated-owner cases pass native/Wasm and ASan/UBSan; three comparison resumption/parity checks and 29 compiler checks pass. Browser execution covers matching delays, policy release, isolated/repeated reset, stale cancellation and bounded memory. Existing policy fixtures stay separate from the public demo. Nested Reveal/dynamic slot membership, error composition and streaming remain pending; full suite and performance runs deferred. [Contract](reveal-boundaries.md), [source](../../examples/async/Reveal.gsx), `/examples/reveal`.

- [x] **B128 — Nested Reveal groups and composite slots.** Direct nested groups participate as one outer slot while all work starts eagerly. Inner sequential/together/natural policy follows outer permission; outer together uses first-visible minimal readiness, while sequential advances only after full recursive composite completion. Collapsed ancestors suppress later composite fallbacks, Loading severs membership, and hidden work has no visible effects/events. Existing Loading flags, scope generations and task cancellation are reused; no new scheduler or serialized readiness fields. Nested format 12 / async-view-reveal-v3 / ownership 8 has explicit parents and tagged members; flat formats 10/11 stay unchanged. Bounds remain eight total groups, sixteen async signals/Loading boundaries and eight direct slots per group. [Actual source](../../examples/async/NestedReveal.gsx), `/examples/nested-reveal`, Learn `/docs/concepts/nested-reveal` and Reference `/docs/reference/reveal` accompany 246 native/Wasm/ASan/UBSan lifecycle checks across all nine policy pairs, both collapse settings, three-level and Loading-severance fixtures; 57 Wasm/parity/resumption checks and 30 compiler checks pass. Chromium/Firefox verify eager work, ancestor holds, minimal/full readiness, DOM-before-effects, preserved ranges and cancellation, including native fixture snapshots in real browser clients. B127 comparison remains separate and its focused regressions pass. Arbitrary descendant discovery, dynamic slots, Errored/server-function composition and streaming remain pending; B005 stays partial. Full suite/broad sweeps/performance deferred.

B127/B128 follow-up: the project requested slower public demonstrations. Both use
2000/4000/500/1000 ms, with demo-specific 15 s task/HTTP budgets; ordinary build
and reactor deadline defaults remain unchanged. Validate real browser timing,
source-backed documentation and scoped deadline behavior.

B128 demo correction: the project requires sequential to show item 1, then items 2/3/4
together, with both sections laid out as 1/2/3/4. Use an inner sequential group
in both public nested examples. Keep natural/composite minimal-readiness
semantics in the compiler and policy fixtures; update displayed source/docs
and assert the requested visible order in Chromium and Firefox.

B128 demo follow-up: add a third independently resettable Natural section with
the same four items/delays. Reveal in arrival order (3, 4, 1, 2), retaining
numbered positions and independent sibling state.

## Authorized four-item boundary batch — December 13

The project authorized the next four development increments through completion while
away. Work sequentially through B129–B132, preserving the public Reveal demos,
adding actual examples/docs and focused native/Wasm/browser evidence. Do not
expand this authorization into an indefinite backlog sweep.

- [x] **B129 — Direct built-in boundary children.** Completed bounded normalization: Loading accepts Loading or Reveal directly without empty helper components. Nearest readiness, eager work, zero-field shell publication, scope restoration and coherent retained refresh remain canonical. [Source](../../examples/async/BoundaryChildren.gsx), `/examples/boundary-children`, [composition contract](boundary-composition.md). No general children or pending SSR handoff.
- [x] **B130 — Loading around Errored.** Completed handled-error readiness: a selected safe error fallback is output for its enclosing Loading while unguarded data remains required. Direct nesting, ancestor visibility, one-time range materialization, retained retry/local state and completed-error resumption are checked. [Source](../../examples/async/LoadingErrored.gsx), `/examples/loading-errored`. One Errored per page; nested errors and Show/For error pages remain unsupported.
- [x] **B131 — Reveal and Errored composition.** Completed bounded single-error composition: handled output obeys sequential/together/natural order, collapsed tails and hidden reset rejection. Retry retains released output; an outer error can replace/cancel and retry a whole group. [Source](../../examples/async/RevealErrored.gsx), `/examples/reveal-errored`. Direct slots remain Loading/Reveal. Error composition uses format 13 / async-view-error-composition-v1 / ownership 9. No nested escalation, server-function errors or streaming.
- [x] **B132 — Checked publication receipts for boundary examples.** Completed B001 increment for the three new canonical examples: Goose-owned plans cover source, compiler/runtime/bridge, native transport, builders and test harnesses; before/after markers and native/Wasm/Chromium/Firefox observations bind published artifacts. Thirty-three receipt mutation checks reject missing, failed, mismatched and stale evidence. Source plans are checked associations, not untrusted-harness attestation; broader B001 coverage remains partial.

Four-item verification: 124 lifecycle cases pass native/Wasm and ASan/UBSan,
with completed success/error and rejected pending resumption; ten focused
composition compiler checks and thirty existing Reveal compiler checks pass.
Chromium/Firefox exercise all three actual previews, native completed-error
responses, retained retry, exact Source and embedded Preview. Learn
`/docs/concepts/boundary-composition` and Loading/Errored/Reveal Reference pages
use the actual sources and describe current bounds. Existing Loading, Errored
and Reveal regression checks remain part of the focused review. Full suite,
broad-site sweeps and performance tests remain deferred. B005/B052/B001 remain
partial beyond these bounded increments.

## Authorized full-stack boundary bundle — December 13

The project approved the proposed four-item bundle. Complete B133–B136 in order, using
existing canonical tasks, native in-process calls and generated browser RPC.
Keep focused verification and source-backed docs/examples; full-suite, broad
site sweeps and performance measurements remain deferred.

- [x] **B133 — Loading with server functions.** Completed bounded B005/B016 integration: native SSR invokes server bodies directly; browser refresh uses generated typed RPC. Independent reads start together, completed SSR resumes without refetch and same-input refresh retains coherent data/local state. [Actual source](../../examples/server_boundaries/LoadingServer.gsx), `/examples/server-loading`, [contract](server-boundaries.md). Existing static bounds, public loopback transport and completed-only SSR remain.
- [x] **B134 — Errored with server functions.** Completed bounded B052/B016 integration: backend/RPC failures select safe typed fallback, scoped retry retains output, failed retries renew reset generations and repair preserves siblings. Browser abort cancels actual native HTTP work; stale/disposed results and duplicate reset commands reject. [Source](../../examples/server_boundaries/ErroredServer.gsx), `/examples/server-errored`. No new rich-error wire codec, nested errors, mutation or authentication model.
- [x] **B135 — Reveal with server functions.** Completed B005/B016 integration: backend calls stay eager under sequential/together/natural visibility rules, handled failure output and retained retry. Each policy and either guarded-slot position is checked in both native and browser programs. [Source](../../examples/server_boundaries/RevealServer.gsx), `/examples/server-reveal`. Browser previews resume completed state; first-pending ordering is native/Wasm-tested. No streaming or dynamic slot registration.
- [x] **B136 — Complete backend-backed dashboard sample and checked documentation.** Completed B022/B001/B104 increment: [full application](../../examples/apps/dashboard/README.md), `/samples/dashboard` with eleven actual source/config/host/CSS tabs, exact downloadable source and embedded running `/apps/dashboard/` preview. It also builds/runs as a standalone native Goose executable on reserved 5590. Learn `/docs/building/full-stack-boundaries` and Reference `/docs/reference/server-boundaries` display canonical files, including shared/server source. Four Goose-planned receipts require native/browser artifacts, RPC registry, native/Wasm/HTTP/browser evidence and dashboard executable/source download. The deterministic HTTP service is not a database, authenticated API or production deployment.

Full-stack bundle verification: 252 lifecycle cases across eighteen native/browser
program profiles pass native/Wasm and ASan/UBSan, including all Reveal policies
and either guarded-slot position. Nineteen RPC compiler/privacy checks pass.
Fifty actual HTTP/Chromium/Firefox observations cover public codec/origin/method
checks, safe failure/failed retry, cancellation after native backend work starts,
source/Preview fidelity, completed-error resumption and the standalone sample.
Fifty-two receipt mutation checks reject missing/failed/stale evidence, including
missing browser models and RPC registry. Canonical source-plan/receipt checks
pass ASan/UBSan; existing selected receipts are refreshed. Full suite, broad-site
sweeps and performance runs remain deferred. B005/B016/B052/B022/B001 remain
partial beyond these completed bounded increments.

## Authorized editable-text bundle — December 13

The project approved the four-item bundle. Extend existing owned UTF-8 storage and
Goose lowering, keeping one canonical input/event authoring form. Start with
256 UTF-8 bytes per owned text value; reject invalid/oversized values without
truncation or partial publication. No UTF-16 redesign, unbounded strings, rich
collections, new resource API or production transport expansion is implied.

- [x] **B137 — Writable owned text signals.** Completed bounded B009 slice: canonical 256-byte UTF-8 state, staged writes, semantic equality, derivations, read-only props and checked native/Wasm resumption. Actual [source](../../examples/text/OwnedText.gsx), `/examples/owned-text`, Learn `/docs/concepts/text` and Reference `/docs/reference/text`. Native/Wasm/ASan/UBSan and both browser engines verify owned values, images and live updates; general strings/operators/collections remain open. [Contract](text-values.md).
- [x] **B138 — Text input and textarea bindings.** Completed bounded B012 slice: static text/search input and textarea value properties, typed onInput/currentTarget.value, generation/lifetime checks, escaped SSR/leading newline, selection retention, equality and IME handling. Invalid UTF-16, invalid UTF-8 and values over256 UTF-8 bytes reject without truncation. Actual [source](../../examples/text/TextInputs.gsx), `/examples/text-inputs` and shared Text Learn/Reference. Focused native/Wasm/sanitizer/compiler and Chromium/Firefox checks pass. Keyed/collection controls and general forms remain open.
- [x] **B139 — String arguments for async/server functions.** Completed bounded B009/B016 slice: zero-to-four mixed i64/bool/string parameters, owned capture across suspension/nested calls, semantic comparison and strict generated v5 RPC for public string profiles. Each text is256 bytes; aggregate body384; oversized requests fail before dispatch. Scalar-only v4 profiles stay matched; extern adapters and pure-helper return limits remain. Native/browser-program/Wasm/ASan/UBSan, malformed HTTP and private-code separation checks pass. [Wire contract](server-functions.md#owned-string-argument-extension--december-13); nested/collection arguments, auth and production transport remain open.
- [x] **B140 — Checked server-backed text lookup sample.** Completed B022/B001/B104 increment: the actual dashboard has a cancellable metric-name lookup with owned text input, empty/Unicode queries and stale-result rejection. Its standalone native host, actual source tabs, deterministic download and Chromium/Firefox preview match the built application. Four server-boundary profiles and two new text examples have refreshed checked publication receipts; receipt mutation tests reject stale/missing/failed evidence. [Sample](../../examples/apps/dashboard/README.md), `/samples/dashboard`, Text and full-stack Learn/Reference. No database, auth, general result collection or streaming claim.

- [x] **B141 — Percent slower than fastest and a separate Gandr rank column.** Completed requested benchmark presentation change. Framework headers put the name above a smaller version line. The54 duration cells remain plain timings with raw sample links. Only Gandr shows a slowdown, beneath its rank in the adjacent rank column: “X% slower than <framework>”, using the fastest displayed build and unrounded saved medians for that operation. Fastest/tied-fastest and zero baselines are explicit. This refines the earlier all-framework percentages at the project’s request. Chromium/Firefox verify the duration cells, Gandr labels and ranks. No new benchmark run.

- [x] **B142 — Feature-first Why Gandr and revised introduction.** Completed requested copy/layout change. The landing intro uses “Perfect for LLMs and the developers who love them” and “Fast for the user. Fast for the agent,” with native/Wasm, signals and async fan-out. Build/runtime comparisons stay goals and streaming stays planned. `/docs/why-gandr` leads with framework features, then memory-safe Goose foundations and all shared attributed upstream accordions. Both browser engines verify copy, credit, ordering and accordion behavior.

- [x] **B143 — Minimal teaching snippets without incidental live-region attributes.** Completed requested B121 cleanup: removed incidental aria-live from teaching code/hosts, keeping displayed source generated from actual files. Counter styling/checks use structural selectors; complete application samples retain their full context. Actual Counter/source publication and both browser engines verify updates. The concise teaching-code policy is recorded in AGENTS.md; this is an authoring rule, not a general accessibility lint system. December13 follow-up: removed incidental aria-label/labelledby/describedby from teaching sources and replaced label-dependent CSS/test hooks with visible/structural selectors. Full application samples stay complete. Rebuilt source-backed displays and previews; teaching markup publication checks verify exact cleaned source, Counter increment/reset and Reveal grid styling in Chromium/Firefox.

B142 copy refinement: use the project’s “Perfect for LLMs and the developers who love
them” direction, native server/Wasm browser, first-class signals, automatic
async fan-out and “Fast for the user. Fast for the agent.” Keep Rust build and
browser-framework comparisons as validation targets, and label HTTP/HTML
streaming as planned rather than presenting the handwritten runtime prototype
as working compiler-generated streaming SSR.


## Current pickup — nested failure handling

- [x] **B144 — Expanded ten-entry browser benchmark — local comparison completed December19.** Added Vanilla JS, Vue Vapor3.6.0-rc.5, upstream-prebuilt Dioxus0.7.2 and Marko6.3.28 to the prior six; Angular excluded. All90framework/case smoke combinations and all ten keyed gates pass. Run20261219T210807Z-fa5f207d passes90CPUcells/1450samples with actual compiler/browser/build/source hashes; current native Goosev2026.6 and direct-Wasmv2026.6-10 are recorded. Full archives and saved Dioxus Wasm remain in the independent benchmark clone; compact original manifest, summary and raw JSON are stored under results/framework-benchmark/runs. First attempt20261219T195840Z-298fe29d remains failed and unpublished after one pre-workload browser startup timeout left13/15samples in one cell. A bounded startup-only retry has four behavior checks; the clean run needed zero retries. Website primary framework selection remains unchanged pending review. Hosted forks await GitHub sign-in; actual upstream benchmark PRs are deferred until Gandr is live (B254).
- [x] **B145 — Nested typed Errored ownership and nearest handling.** B005/B052 bounded extension: several static error boundaries with parentage, nearest async-failure routing, independent safe records and generation-checked retry. Preserve the existing pure named fallback contract and never convert Wasm/native traps into recoverable errors. Implemented and checked:51 main lifecycle/image checks plus19 Reveal/eight-boundary cases in native/executed Wasm with ASan/UBSan. Direct ownership remains separate from guarded subtree cancellation/invalidation; parent input changes preserve independent child failures. [Contract](nested-errored.md).
- [x] **B146 — Nested error visibility, recovery and completed images.** Compose the new scopes with Loading/Reveal, retain output through retries, suppress hidden events/effects, invalidate descendant authority when an ancestor fails and validate completed success/error resumption. Static bounded membership remains; dynamic Show/For, arbitrary failing fallback functions, domain errors and streaming remain separate. Sixteen main image acceptance/rejection checks,12 variant image/effect checks and16 Chromium/Firefox runtime observations pass. Completion-order regressions retain the parent recovery lane and distinguish cancelled descendants from restored failures. [Contract](nested-errored.md).
- [x] **B147 — Nested failure examples and checked documentation.** Actual source/live preview with independent sibling and inner/outer failure/retry controls, source-backed Learn/Reference, Features/Roadmap and current publication evidence. Keep examples minimal. Completed with a current canonical source/artifact receipt and20 Chromium/Firefox runtime/publication observations. Full suite, broad sweeps and all performance tests remain deferred during this language review pass.

- [x] **B148 — Runnable documentation Code/Preview players.** Requested December14 during B145–B147: complete source-backed examples with a meaningful existing live preview use the same GSX/Wasm Code/Preview interaction as the examples explorer. Short fragments, design sketches, individual app files and nonvisual/native-only snippets remain code/output. Share actual source and preview endpoints; defer iframe loading until selected, preserve state across tab changes and isolate multiple players on a page. Implemented in the Goose example publisher and bounded Markdown embed path;13 Markdown pages plus the docs index use the players. The exact introductory Counter has a dedicated minimal preview shell at /demos/counter. Both browser engines verify state retention and independent activation.
- [x] **B149 — Copy buttons for examples and documentation.** Requested December14: copy exact rendered source from teaching players, selected sample files and documentation code blocks, preserving Unicode/newlines and excluding syntax-highlighting markup or UI text. Provide success/failure feedback without changing displayed code. Implemented as generic clipboard host controls outside the exact code nodes. Twelve checks across Chromium/Firefox verify complete/fragment examples, Unicode/newlines, selected application/CSS files and success/failure/fallback behavior. Clipboard capabilities are substituted during checks so system clipboard contents remain untouched.

- [ ] **B150 — Follow-up hardening after the functional proof of concept — deferred during breadth-first implementation.** The project requested December14 that working required functionality, live examples and normal end-to-end paths take priority over depth-first boundary/edge-case exploration. Track additional failure/timing permutations, broad lifecycle/capacity/malformed-input campaigns, extra sanitizer/negative-test expansion and minor presentation polish here; prioritize after reviewing the complete functional path. Fix build blockers, broken normal interactions, data loss and known safety violations as they arise; do not add exhaustive new test matrices to every feature increment. Existing focused checks can still validate changed functionality. Forms follow-up includes unmatched select values, richer option structures, reset/focus behavior, oversized-value feedback and broader ownership/validation integration; do not block the normal-flow proof on those matrices. This records follow-up work, not authorization to start all hardening.

- [x] **B151 — Single select and radio controls.** B012 functional slice: owned string signals, select value/onChange with static options, named radio groups with checked/value/onChange, correct native selected/checked HTML and live value properties. Default static profile first; multiple/dynamic options, keyed/async controls and deeper hardening remain separate. The actual preferences form compiles to native/Wasm and normal interaction passes in Chromium/Firefox.
- [x] **B152 — Controlled form submission.** B012 functional slice: form/onSubmit with a no-argument handler, native submit buttons/Enter and boolean required validation. An authored onSubmit owns client-side submission and prevents native navigation; forms without it retain native behavior. State stays in normal signals; no implicit server mutation/RPC or FormData API in this slice. Seven native/executed-Wasm checks and six initial Chromium/Firefox normal-flow observations cover submission, Enter, native required validation and controlled updates.
- [x] **B153 — Working form example and documentation.** Source-backed example with select, radio, text and submission; Code/Preview in Learn, reference contract and Features/Roadmap. Implemented with one actual source at examples/forms/Preferences.gsx, /examples/forms, /docs/building/forms and /docs/reference/forms. Seven native/executed-Wasm checks and eight Chromium/Firefox normal-flow/publication observations pass, with a current canonical receipt. Expanded edge-case matrices stay under B150.

- [x] **B154 — Lucide clipboard icons.** Replace text Copy controls with vendored Lucide Copy, Check and Circle X icons, with accessible labels and hover titles. Keep exact source copying and keyboard operation; include the pinned upstream licenses, without a CDN or runtime package. Requested as steering while B016 server-action work is active. Implemented with Copy/Check/Circle X, icon-only 36px controls, keyboard focus and status labels/titles. All twelve existing documentation/player checks pass in Chromium/Firefox, including icon transitions and unchanged copied source. December14 placement follow-up: copy icons overlay the top-right of code containers with zero toolbar height, preserving exact source and hidden-panel behavior. Twenty-four desktop/mobile placement/copy observations and all twelve existing clipboard/player checks pass in Chromium/Firefox. [Evidence](../../results/batches/copy-overlay-20261215T031652Z/manifest.json).

- [x] **B155 — Separate first-party UI subproject.** The project requires a separate subproject folder for the shadcn-inspired Gandr UI work. Use packages/ui/ for reusable Goose/GSX code, behavior adapters, ordinary CSS/theme tokens, focused tests, examples and package docs; root build/packages/ui/ owns generated output. The website consumes real package source instead of keeping copies. Initial Button/IconButton, Tabs, Accordion, Tooltip and Dialog remain proposed B092 work; the folder does not implement them, adopt React/Tailwind or add a package manager. Coordinate B092/B099/B110; do not start the entire component suite merely to create its home.
- [x] **B156 — Website Tools and first-party packages section.** The project requires a website section for substantial optional tools/packages. Add /tools in navigation and package overview pages for Gandr UI and planned static search, with existing formatter, browser binding generator and editor integration discoverable. Clearly distinguish available tools, limited existing capabilities and planned packages. Keep package implementation separate from website presentation, link backlog/design status and use real package sources for future docs/examples/downloads. No fake package installation commands or unsupported live demos. Implemented /tools, /tools/ui and /tools/search with navigation/footer links; eight focused observations pass across Chromium/Firefox for discovery, links, exact authored Source views, backlog anchors and responsive layouts. Package UI/search remain explicitly planned.

- [x] **B157 — Explicit event-triggered server-action compiler.** B016/B014 first functional slice: server action fn marks a native write, an event handler assigns its typed result to a source signal, and isPending(result) reports an internal staged pending source. Compile native and browser task programs separately; reuse B003 task ownership and generated server codecs. Rendering, field edits, reactive invalidation and SSR/resumption must never trigger writes. One static component, scalar result and bounded supported arguments first; no optimistic UI, arbitrary async event continuations, automatic retry/revalidation or full Solid action compatibility implied.
- [x] **B158 — Native server mutation and real browser form path.** B016/B012 functional proof: a Goose process-memory preferences backend validates/copies submitted arguments and returns a typed revision; browser calls generated same-origin RPC, while private helpers stay out of Wasm. Pending UI, one explicit submission, success and transport failure must work without page navigation. Use canonical B003 tasks for completion/cancellation, with no rollback/exactly-once/auth/database/durable-persistence claim. Focus on ordinary end-to-end evidence, keeping broader hardening under B150.
- [x] **B159 — Server-action example, Learn/Reference and public capability evidence.** Publish actual Component/Server/backend source and a matching running form through the existing explorer/Code-Preview model. Add the concise Learn/Reference contract, clear first-slice limits, current source-plan receipt and Features/Roadmap status. Source stays canonical rather than copied into tutorials. Update forms/server-functions descriptions to separate implemented event-triggered mutations from still-pending general action/optimistic/revalidation functionality.

- [x] **B160 — Evaluate c-orm as a reusable database foundation.** The project explicitly requests a research worker for https://github.com/SamuelMarks/c-orm. Inspect pinned implementation beyond README claims: Goose/C binding effort, real async versus synchronous fallback, event-loop/worker fit, cancellation/pooling, ownership/NULL/text/blob mapping, prepared queries, transactions, migrations, dependencies and licenses. Compare with direct sqlite3/libpq adapters; focused existing-dependency smoke checks may support the report, without installing packages, benchmarking, integrating the ORM or selecting database architecture. Record findings in c-orm-evaluation.md with revision/source evidence and a small proposed integration experiment. Coordinate B025/B106/B110; research does not authorize adoption. Source-only evaluation completed at pinned revision 58e289573548f7344dcf7a4471df87aa996702c6: feasible C ABI, synchronous-driver async wrappers/external executor, manual result ownership, no task cancellation, and a broad dependency graph. Worker-backed c-orm and direct SQLite/libpq approaches remain discussion options. No builds, package installs, benchmarks or integration were performed.

B157–B159 evidence: six native and executed-Wasm scenarios, six compiler diagnostic checks, and seven canonical browser-verification IDs with twelve real Chromium/Firefox runtime/publication observations pass. The multi-file explorer and Learn Code/Preview use the actual Component/Server/Backend/Functions sources, with generated native/browser/support/RPC artifacts and probe binaries in a current v2 source-plan receipt. Broader B014/B016/B105 remain partial: static action and async-view profiles are separate, and rich failure UI, optimistic updates, read revalidation, auth/database integration and streaming remain open. No full suite, benchmark or new sanitizer campaign was run.

- [x] **B161 — Evaluate the next-best C ORM integration candidate.** The project requires a worker to screen alternatives to c-orm, select the strongest C-facing candidate and repeat B160's pinned source-level analysis. Evaluate actual reusable ORM/query/mapping/migration functionality, maintenance, C ABI/Goose binding effort, ownership, asynchronous/worker execution, cancellation, dependencies/licenses and native/server-Wasm constraints. Distinguish C++ wrappers and driver-only libraries from C ORM implementations. Blocking operations may be acceptable behind Gandr's bounded worker boundary; do not assume they alone disqualify a candidate. Compare with c-orm and direct drivers; report advertised/implemented/tested scope plus a small proposed proof. Research only: no dependency adoption, architecture change, package installation or benchmark. Report in c-orm-alternative-evaluation.md; B025/B106/B110 remain governing discussion items. Completed source-only: selected current Gom 2.x alpha at 697515ef3e5a3ab6d4f9592182929aceb893d29e after screening sqxclib, csorma, Hoel and driver/C++ alternatives. Implemented prepared parameters, SQLite lease workers, PostgreSQL futures, typed records and migration/session code are promising; alpha ABI, GLib/GObject/libdex, ownership/cancellation and deployment fit need a small server-only Goose proof before adoption. No build, install, benchmark or integration was performed.


- [x] **B162 — Drizzle-inspired typed database package — first native proof complete December 14.** The project explicitly authorizes an implementation worker for a separate packages/db subproject, following the packages/ui boundary. Build a Goose-written schema/generation and typed-query first slice: one canonical schema, checked columns/value types, a typed projection, parameterized SQLite read/insert and owned result decoding. Evaluate pinned Gom 2.x as the execution foundation; if its alpha GLib/Dex stack blocks a proportionate local proof, record actual build evidence and label any direct SQLite execution adapter provisional rather than claiming Gom integration. Reuse B003 task ownership for asynchronous execution where feasible; explicitly distinguish a synchronous native proof from completed reactor/task integration. Focus on actual successful execution and representative compile-time rejection, not an exhaustive ORM or boundary campaign (B150). Keep package source separate from core/compiler/site; generated output belongs in build/packages/db/. General joins, arbitrary projection inference, relationships, migrations, pooling, transactions, rich RPC and deployment compatibility remain separate until implemented and tested. Coordinate B025/B009/B099/B110; B160/B161 remain completed source-only research history.


B162 scoped completion: packages/db has a Goose-written parser/generator, one-table i64/text/bool schemas, typed columns/predicate and a named primary-key/text projection. Generated schema and parameterized SQL feed a synchronous SQLite C adapter; records/text are copied into Goose storage and connection tokens are checked. Two schemas execute; wrong column/value/projection access and unsupported schema types reject. General schema shapes, chainable query composition, async task/worker integration, persistence, transactions/migrations and Gom binding remain unimplemented; B025 stays open. The actual native example is discoverable at /examples/database and /tools/database. Explorer source is exact, but native package stdout is not yet associated with a site-build output receipt; extend B001's native dependency/context support later rather than inventing a verified-output claim. The package CLI runs the actual source and asserts its stdout. No full suite or benchmarks were run.


- [x] **B163 — Typed internationalization package starter — first slice complete December 14.** The project selects Paraglide-style generated typed message functions and authorizes a beginnings-of-a-package implementation, separate from core and UI/database packages. Create packages/i18n with a Goose-written catalog compiler, ordinary Goose generated functions, explicit typed locale selection, string/scalar interpolation, two real locale catalogs and focused native/Wasm/type-error checks. Publish source-backed documentation/example with verified terminal output where supported. Keep the initial scope small: no claims of complete Paraglide compatibility, plural/ICU support, implicit request context or reactive GSX integration. Generated outputs belong in build/packages/i18n/. Coordinate B106/B110/B099/B001.
- [ ] **B164 — Locale-aware message variants and formatting.** Finish the i18n package with language-correct cardinal/ordinal plurals, exact-number/select branches and number/currency/date/time/list formatting. Choose and document an established message syntax/format and version, locale-data/backend strategy, supported numeric/string types, escaping and cross-locale parameter contracts. Reference Paraglide and Unicode/ICU rather than English-only plural rules. Validate native/browser agreement, catalog diagnostics and representative translated examples; do not adopt an unreviewed full ICU implementation or promise complete locale coverage from interpolation.
- [ ] **B165 — Internationalization in requests, routing and reactive components.** Connect generated functions to request-owned server locale and a defined reactive client locale/context without process-global request leakage. Specify locale detection/selection precedence, localized URLs/typed navigation, html lang/dir, metadata and coherent locale changes across Loading/Errored/Reveal. Preserve SSR/resumption agreement for locale, time zone, formatting data and state; cover one working native/browser application example. Coordinate B011/B017/B027/B083 and avoid assuming Paraglide itself performs reactive locale switching. Explicit typed locale arguments remain the starter's bounded API until this integration is implemented.
- [ ] **B166 — Internationalization catalog workflow and delivery.** Finish translator-facing catalogs and project integration: stable message identities, base-locale and missing-translation/fallback policy, source locations/placeholder checks, extraction versus catalog-first authoring, unused-message checks, editor/agent guidance and reviewed rich-text/component slots without raw-HTML injection. Add declared build inputs/cache invalidation, page/locale loading and splitting, runtime/client capability boundaries, CLI/config/import/package integration and real Learn/Reference/examples. Keep one canonical authoring path; do not add equivalent template syntaxes or a JavaScript runtime merely to copy a library. Coordinate B001/B018/B045/B084/B092/B099/B110; broader hardening follows B150.


B163 scoped completion: packages/i18n owns a Goose-written catalog compiler and a canonical typed declaration with English/Spanish catalogs. It emits ordinary Goose functions taking an explicit Locale enum plus string/i64/bool parameters, with literal/placeholder interpolation and caller-owned text. Nine focused checks execute native and actual Wasm output, compile-reject invalid message/locale/argument usage, exercise a different generated locale/message and reject missing/unknown placeholder catalogs while preserving prior output. The website documentation build generates the module and compiles/runs the actual example; /examples/i18n shows exact source/catalog tabs and verified terminal stdout, with /tools/i18n and a Building Apps guide. No plural/select/ICU, locale-aware formatting, global/request/reactive locale, SSR integration or loading/splitting is claimed. Those remain B164–B166; no full suite, broad hardening or benchmarks were run.


- [x] **B167 — Authentication package starter — native session slice complete December 14.** The project requests to do the same separate-package start for auth, taking Better Auth as a strong API reference. Start packages/auth with typed public user/session outcomes, a native server-only bounded session store, opaque OS-CSPRNG tokens and session creation/lookup/expiry/sign-out checks. A trusted-identity fixture must explicitly precede session creation; it is not password/OAuth/passkey verification or a working login integration. Keep tokens out of public session data, source-backed output and browser modules. Record Better Auth's typed API/session/adapter ideas without claiming a full port, wire compatibility or adopting a TypeScript/React runtime. The project explicitly selects native Goose sessions first, with login providers chosen next. Coordinate B083/B016/B110; no production auth or HTTP integration is claimed by this starter.
- [ ] **B168 — Authentication providers and account lifecycle — partial: native email/password proof B171.** Select the first actual sign-in provider path behind the native auth package contract: an external Better Auth/OIDC service or suitable maintained native libraries. Implement one end-to-end identity verification flow before claiming login support. For password auth use a reviewed password-hashing implementation, credential policy and bounded expensive-work execution; for OAuth/OIDC handle state/PKCE/nonce, issuer/audience/signatures and callback binding with maintained implementations. Plan passkeys/WebAuthn, email verification/reset/recovery, account linking, MFA and reauthentication as separately scoped provider/lifecycle increments. Never accept a user id, email or client-supplied role as proof of identity. No new cryptographic algorithm implementation is authorized by recording this item.
- [ ] **B169 — Authenticated HTTP/request and reactive application integration — partial: local proof B172.** Connect auth to native request context and server functions/actions, real cookie parsing/issuance/clearing (Secure/HttpOnly/SameSite and appropriate host/path scope), origin/CSRF protections, login/logout transport, safe redirects and no-store/user-specific caching. Derive authorization identity from the verified server session, keep tokens/keys/private modules out of browser snapshots and generated RPC, and define typed anonymous/authenticated/expired/error behavior. Add a source-backed working protected-page/API example and coherent reactive session updates, SSR/resumption and async cancellation. Coordinate B011/B016/B023/B027/B083/B105; the current loopback RPC gate is not general authentication.
- [ ] **B170 — Durable auth storage, policy and release readiness.** Replace process-memory prototype storage with owned bounded async database/session adapters and reviewed migrations. Specify token storage/hashing, rotation/revocation, expiration/clock policy, concurrent request/store ownership, account/session custom fields, trusted role/permission/organization policy and fresh-auth requirements. Add rate limits, enumeration/error behavior, secret/key management, auditing/redacted logs, provider/email configuration and deployment host support. Keep authentication separate from per-operation authorization; enforce both server-side. Before production claims perform the targeted security review and representative adversarial/provider/logout/revocation tests. Broader hardening is B150, while known safety/data-loss/auth-bypass issues block any affected feature. Coordinate B025/B028/B083/B110.


B167 scoped completion: packages/auth implements a pure Goose native session lifecycle using upstream OS-backed secure randomness, typed user/session/creation outcomes, a caller-owned 32-entry process-memory store, explicit trusted timestamps, token encoding and sign-out. Ten focused checks cover lifecycle/token behavior, public-model native/Wasm parity and two compiler rejections. The real source and verified terminal output are registered at /examples/auth-sessions; /tools/auth and a Building Apps guide distinguish sessions from actual identity verification. No password/OAuth/passkey verifier, auth service, cookies/CSRF middleware, authenticated RPC, persistent storage, reactive auth or production readiness is claimed; B168–B170/B083 remain open. Native store/tickets must remain server-only; the public-model proof is not a general compiler import firewall.


- [x] **B171 — Native email/password provider proof — first slice complete December 14.** B168's first actionable provider slice: actual local account enrollment and password verification, then issue/revoke existing native sessions. Prefer maintained libsodium Argon2id encoded-hash/verify APIs already available on this host, not new cryptography or a TypeScript service. Use explicit UTF-8 credential limits, internally assigned user ids, salted private hashes, generic bad-password/unknown-account rejection and bounded expensive-work execution through libuv, completed/cancelled through canonical B003 tasks. Keep provider/native/public-model boundaries explicit; never log credential/token/hash values. The first profile is single-owner, process-memory and native Linux, with a standalone worker capability loop rather than integration into the HTTP reactor. Prove successful login, wrong/unknown rejection, owned async arguments/results and cancelled/disposed late completion suppression. Publish real source/verified terminal output, provider/dependency contract and focused checks; actual cookies/protected HTTP/reactive UI stay B169, durability/account lifecycle/production review stay B170/B168. Native package proof does not verify ownership of an email inbox. Do not start all account-lifecycle methods or an exhaustive security campaign in this slice.


B171 scoped completion: native Goose email/password enrollment and actual verification use libsodium Argon2id encoded hashes through a two-job libuv worker capability and canonical B003 task ownership. Nine focused checks cover the real flow, copied inputs, internal user ids, generic rejection, policy/UTF-8, late cancellation/disposal and bounded/off-owner execution plus a type rejection. The first profile uses one operation/provider, 32 in-memory accounts, 15-scalar/256-byte passwords, case-insensitive bounded ASCII address handling and explicit 64 MiB/two-pass Argon2id. No email ownership is asserted. Its loop is standalone, not the HTTP reactor; finish/close are blocking CLI helpers. Actual cookies/protected HTTP/reactive login are B169, durable storage/security/dependency review are B170, and broader provider/account lifecycle keeps B168 partial. Source/output is registered at /examples/email-password; existing sessions-only fixture remains separate. No full suite or performance run was made.


- [x] **B172 — Local authenticated application proof — first slice complete December 14.** Wire B171 password work to the actual libuv reactor without blocking, retain/cancel request-owned tasks, expose bounded loopback-only signup/login/session/logout/protected transport, and keep authoritative identity in private scoped cookies. Require exact local origin/custom request headers for mutations, strict cookie/body parsing and no-store personalized responses. Build a real GSX/Wasm form and public-session view using existing generated actions/signals, per-request safe SSR initialization and resumption without a login side effect. Publish actual source and running preview with focused native/HTTP/browser checks. This is not general compiler-propagated auth context, permission policy, persistent accounts, email ownership or production TLS/proxy hosting; B169 remains partial and B168/B170 remain open. Keep provider semantics Goose and host capability glue generic; do not add a separate JavaScript app model.


B172 functional evidence: actual native signup/signin/session/logout/protected HTTP, a generated-action GSX/Wasm form, per-request public-user SSR and resumption now run on the real reactor. Bounded libsodium workers wake the event loop; request disconnect cancels account/session publication. Focused direct HTTP checks include actual UTF-8 credentials, rejection, origin/cookie authority, independent health progress and same-address retry after disconnect. Chromium/Firefox exercise the matching compiled UI, cookie isolation, reload and logout. The framework still uses an explicit application dispatcher around generated codecs; it does not yet provide general typed authenticated request context. Production cookie/TLS/proxy policy and durable storage are separate.

- [ ] **B173 — Typed auth context for ordinary server functions and actions — partial: action/read/SSR slices B177/B178.** Remove the need for the B172 application's explicit auth dispatcher by designing and implementing a small canonical server-only request/session context contract for B016/B105. Preserve request ownership, typed anonymous/authenticated outcomes and server-side authorization; never accept user identity or tickets as public RPC arguments. Generated native dispatch should supply trusted request identity, while browser output carries only declared public values. Define the supported authoring signature and failure behavior before implementation; do not introduce a legacy resource/hook API or imply that authentication automatically grants permission. Add one source-backed protected function/action using the framework contract and focused actual browser/HTTP evidence. Coordinate B169/B083; general production policy, persistence and permissions remain B170.


- [x] **B174 — Typed integer plural/select message generation — first slice complete December 14 under B164.** Extend the separate Goose i18n generator with one documented established message-format subset, integer cardinal/exact and string select variants, reviewed rules for explicitly supported locales, typed arguments and escaped text results. Execute the actual source example natively and as Wasm and reject unsupported/malformed variants. Preserve baseline interpolation. Full ICU, fractional/ordinal plurals, additional locale data and locale-aware number/date/list formatting remain B164; do not claim complete internationalization.
- [x] **B175 — Bounded asynchronous SQLite task adapter — first slice complete December 14 under B025.** Extend the separate typed-database package with native worker-owned SQLite operations, copied arguments/owned typed results, canonical B003 tasks, bounded admission, connection serialization and cancellation-safe drain/close. Reuse generated schema/parameterized query metadata instead of a second hand-maintained table. Verify a runnable native example and unchanged sync type/query checks. Native task proof does not complete reactor/HTTP/database integration, migrations, pooling or a general ORM. Cancelling delivery is not a promise to roll back an already running write.
- [x] **B176 — Canonical auth application source-plan/browser receipt — first slice complete December 14 under B001.** Associate the actual local authenticated application with Goose-owned declared source inputs, compiler/native/browser artifacts, exact required assertions and version-2 verified publication. Include private auth/worker/transport dependencies and the real cookie/protected/SSR/cancellation flow. Reuse existing focused checks and reject stale source/artifacts; do not infer runtime success from file presence. Keep coverage explicitly bounded and retain prior evidence. Coordinate B173 so the receipt measures the final generated-context application, not the previous explicit-dispatch build.


- [x] **B177 — Compiler-supplied server-action RequestContext — first slice complete December 14 under B173.** The first bounded context slice uses an explicit first `context: RequestContext` parameter in the --actions server input. Native dispatch supplies a live request handle after host/origin validation; user_id/authenticated projections come from the native auth adapter. The hidden parameter consumes one native argument position and is removed from browser calls, public RPC arity and payloads. Keep per-program context across suspension and reject client/return/non-first declarations. Prove independent contexts complete in reverse order, and run the protected action through generated dispatch rather than the example-specific auth lookup interceptor. General server async/SSR context, host-independent middleware and permission policies remain B173/B170; login-provider routes may retain the auth adapter.

B174–B177 batch evidence: the i18n package passes twelve focused checks, including
actual native/Wasm message execution; its example and Learn source/output pass
four Chromium/Firefox publication observations. SQLite passes the authored
insert/read example plus seven bounded lifecycle checks and unchanged sync
type/query probes; six exact source tabs/output and Learn publication pass four
browser observations. Generated native RequestContext fixtures suspend two
independent requests and complete them in reverse order with correct identities;
client/result/non-first contexts reject. Fourteen live HTTP checks and sixteen
auth browser observations produce the canonical auth-application v2 receipt
(thirteen required assertions). Fourteen affected existing receipts were refreshed.
New docs: database task Learn, RequestContext Reference and updated auth/i18n
Learn. B173/B025/B164/B001 remain partial; no full suite, benchmarks, new broad
hardening matrix or production readiness claim.


- [x] **B178 — Trusted context for async server reads and SSR — first slice complete December 14 under B173.** Extend the explicit first native-only RequestContext parameter to server async fn reads. Shared/component call sites omit context; generated native continuations retain it across direct/nested calls and SSR owner jobs, while browser RPC carries only public parameters. Validate contextual RPC admission including transitive callers. Publish one cookie-backed SSR/read/refresh example without login side effects or credential snapshots; keep action provider routes unchanged. Ordinary host-independent middleware, permission policy, rich session errors and production deployment remain B173/B169/B170. Add focused native/generated, HTTP and browser checks; defer broad edge matrices/full suite under B150.


B075/B178 focused completion: history uses one authored route template and
independently compiled eight-run documents. Chromium/Firefox traverse all four
pages, covering each of thirty saved runs exactly once, exact captured Source,
raw downloads and out-of-range rejection. Results and scores were not changed.
The read example proves request-owned SSR and direct/shared/server-wrapped reads,
public-only RPC arguments, no-store, completed resumption without refetch and
cookie-backed browser refresh. Seven generated native/compile checks and ten
browser observations pass; the canonical auth-reads v2 receipt records nine
required assertions. Nineteen existing server compiler guards, six action CLI
checks and the prior action context proof pass. Fifteen affected existing
canonical receipts are current. Learn/Reference and actual source examples are
updated; parent B173 remains partial for broader host/context and policy work.
No full suite, benchmark timings or new broad hardening matrix was run.


- [x] **B179 — Separate optional extension documentation — implemented December 14.** The project requires optional packages/plugins documented in their own website sections instead of core platform documentation, because applications may use first-party implementations, alternative libraries or their own. Add an Extensions listing, per-package overview/guide navigation, clear optional/replaceable status and separate core tooling. Move existing auth/database/i18n guides without copying their source or losing examples/Source views; retain compatibility for previous URLs. Classify optional package capabilities separately on Features. This is documentation organization, not a new plugin runtime or installer API.


B179 publication evidence: /extensions lists optional/replaceable packages;
five overview sections and three moved guides have extension-only navigation,
shared styles and native scroll outlines. Core Building Apps links exclude
package guides; /tools contains core developer utilities. Optional package
examples and completed capabilities have distinct categories. Ten focused
Chromium/Firefox organization/Source/bookmark observations, four database/four
i18n publication observations and refreshed auth/read receipts pass. Old package,
guide and Source URLs remain compatible aliases. No new plugin loader, package
installer or framework runtime API was introduced; no full suite or timings run.


- [x] **B180 — SQLite workers on the shared reactor loop — first slice complete December 14.** Attach the existing bounded SQLite worker to an externally owned libuv loop, preserving standalone CLI operation and owner-thread typed task publication. Completion must wake the reactor; do not nest uv_run from a request handler. Retain one database/two-job admission, copied arguments/results, cancel/drain/close semantics and no rollback guarantee. Verify real worker completion on a live shared loop with focused normal-flow checks.
- [x] **B181 — Owned native async capability results — first slice complete December 14.** Extend the provisional extern async capability binding from scalar results to existing bounded UTF-8/flat-record owned results using the same schema-generated codec and B003 program lifetime. Keep arguments initially one i64. Add a small explicit native task-host binding so generated server dispatch can submit/cancel ordinary typed work through a Goose adapter; browser code must contain neither native adapter nor native capabilities. No database-specific language syntax or alternate resource API.
- [x] **B182 — Request-owned SQLite server read and SSR example — first slice complete December 14 under B025.** Connect the worker package and native capability host to generated server reads, native SSR and browser RPC, using generated schema/query metadata and owned typed record results. Publish the real component/server/adapter/build source and extension guide. Exercise a successful lookup/refresh and missing result, cancellation authority and concurrent health progress. Memory-only demo data is not durable storage, pooling, migrations, general ORM or permission policy; keep broader B025 partial and B150 hardening deferred.


- [x] **B183 — Curated feature overview instead of completed-work tiles — implemented December 14 at the project's request.** Make /features a concise set of categories and bullet-point capabilities with short descriptions and useful guide/example links. Author human-facing feature names independently of backlog titles/status. Retain technical implementation records and deferred work under the roadmap, including their evidence/async detail files. Keep optional extensions distinct. This presentation update steers the active B180–B182 database work; those items remain active.

B183 focused publication: /features now presents 32 curated capabilities in seven
semantic bullet-list categories, each with a short description and guide/example
link. Names and descriptions are independent of backlog work records. The old
completed-work cards and asynchronously loaded evidence remain at
/roadmap/implemented, linked from Features and Roadmap. Six Chromium/Firefox
observations verify listing/link behavior, exact authored Source/catalog/CSS,
working evidence expansion and narrow-screen layout. Focused generator checks
pass. No full suite or benchmark timings run; B180–B182 remain active.

B180–B182 focused completion: the real external libuv loop alone pumps SQLite
workers, including wakeup, cancelled delivery and shutdown. Generated native
capability DTOs preserve owned UTF-8/record results and reject malformed or late
cancelled completion; browser modules exclude native capabilities. The published
SQLite component uses the same typed server read for native SSR and browser RPC.
Eight Chromium/Firefox observations cover no-refetch/no-store resumption, Unicode
rows, missing data, refresh, concurrent lookups/health, six exact source tabs and
the optional extension guide. Its canonical v2 receipt has nine required assertion
IDs; sixteen affected existing receipts were refreshed by their focused harnesses.
B025 remains partial: this public memory-only proof supplies neither durability,
pooling, migrations, transactions, general ORM nor production authorization.
The first database receipt attempt omitted required generated artifacts; its
validator rejected publication, then the complete inventory passed. Failed logs
remain available. No full suite, timings or broad new hardening matrix was run.

- [x] **B184 — Selected-branch async signal dependencies — bounded first slice complete December 14 under B006.** Implement the accepted condition/selected-input tracking rule for one static async owner: `signal value = chooseLeft ? loadLeft(left) : loadRight(right)`. Start only the selected defined async call, preserve its pending work across inactive source changes, and cancel/retire it when its selected inputs or branch change. Retain coherent publication, generation-safe late-result rejection and explicit refresh. First proof uses one conditional async signal and synchronous source/constant selector/argument expressions; diagnose unsupported multi-owner/boundary/async-input combinations rather than silently approximating them. No new public keyword, eager inactive fetch, implicit cache or general dynamic graph claim. Add actual source, native/Wasm/browser proof and Learn/Reference coverage; keep broader B006 generality and B150 hardening separate.

B184 hardening follow-up under B150/B002: after the core proof is reviewed, revisit
return-to-published-input reuse during a pending conditional refresh, inactive
edits after an unhandled failure, nested selectors/branches and broader ownership
or boundary combinations. These are not claimed by the first source-only slice;
do not turn this first proof into a depth-first edge-case campaign.

B184 focused completion: six native scenarios execute identically in Wasm;
three generated Wasm host observations prove pending-job retention and rejection
of late results even when a host ignores abort. Three compiler guards reject
unsupported input/owner/result combinations. Eight Chromium/Firefox observations
cover actual SSR/no-refetch resumption, inactive edits, branch cancellation, five
exact source tabs and the Learn player. The canonical source receipt has eight
required assertion IDs. The prior owned native-result proof still passes; seventeen
affected existing examples were refreshed with focused harnesses. B006/B002 remain
partial; full suite, timing runs and broader B150 hardening remain deferred.

- [x] **B185 — Verification associations for existing teaching examples — selected slice complete December 14 under B001.** Connect shipping, derived-cart and live-props examples to canonical source plans and the existing native/Wasm/browser harness. Verify served Wasm, actual Source bytes, completed resumption and the demonstrated interactions without copying their authoring source or expanding into new runtime functionality. Keep standalone and site builds coordinated; publish real receipts only after checks pass. Move touched harness reports/screenshots into build so historical results stay immutable. Broader B001 coverage and B150 hardening remain separate.

B185 focused completion: the reused teaching harness passes19 observations across
native/Wasm and Chromium/Firefox, including exact served modules and Source bytes,
resumption without initial DOM writes, retained DOM interactions, shipping-threshold
recovery and live nested/expression props. Three canonical v2 receipts each carry
six required assertion IDs. Eighteen affected prior receipts are refreshed; the
selected inventory now has21 canonical profiles. Builds take entry/namespace/output
paths from the canonical plan for these examples. The public testing guide and
explorer labels are updated. Touched screenshots/reports go into build, preserving
historical results. No new runtime feature, full suite, benchmark or new broad
sanitizer/edge sweep was introduced; broader B001/B150 scope remains open.

B008 next design discussion: [effect cleanup proposal](effects-cleanup-proposal.md)
is prepared against current official Solid2 and Goose references. The project has been
asked to choose explicit cleanup(value) trailing registration versus a Gandr-only
returned cleanup block. Neither is accepted or implemented; await the answer.
Existing print-only effects and lexical Goose defer semantics remain unchanged.

- [x] **B186 — Persistent documentation sidebar navigation — complete requested website slice.** Load another documentation page beside the existing left sidebar without a document reload or sidebar scroll reset. Reuse native-rendered markup and page-specific Goose/Wasm behavior; refresh the article, outline, document metadata and Source link. Preserve Back/Forward and normal links outside the compatible docs shell. This site navigation slice does not complete typed application routing or URL-bound signals.
- [x] **B187 — Practical filesystem routing and router-state documentation — complete requested website slice.** Expand Learn/Reference with a complete starter file tree, URL mappings, parenthesized directory groups versus named index files, sibling Markdown layouts, composition/collision rules, build commands and unsupported conventions. Add a router-state section distinguishing current active-link presentation/query matching from planned typed active-route and URL/query bindings under B017; do not invent unsupported APIs or imply URL signals are implemented.
- [x] **B188 — Consolidate Why Goose into Why Gandr — complete requested website slice.** Remove the standalone authored page and sidebar entry; direct internal links to the existing Why Goose section of Why Gandr. Preserve upstream attribution and all already-consolidated accordion content.

- [x] **B189 — File list/tree browsing in Code/Preview examples — complete requested website slice.** Add a compact file explorer with List/Tree views using actual project-relative paths, coordinated with existing filename tabs and the selected source panel. Keep all selection/view state in generated GSX/Goose and displayed bytes sourced from the actual files. Support nested folders and small screens; no second JavaScript application model.

- [x] **B190 — Merge teaching examples into documentation — complete requested website slice.** Put the catalog and teaching example pages under Learn / Examples, using the shared Docs sidebar/outline and the same actual Code/Preview components already embedded in guides. Keep one source/catalog and existing example URLs compatible. Remove the separate teaching Examples top-level area; complete application Samples stay separate. Coordinate the persistent docs sidebar and file List/Tree work; do not duplicate code or introduce another JS application model.

- [x] **B191 — Explicit website application root and project-relative Source — complete requested website slice.** Treat website/ as the application root with routes/ as its filesystem-router directory, and display Source filenames/tree paths relative to that root rather than exposing the monorepo website/ prefix. Align the actual app configuration/build entry and routing guide with that layout, preserving exact source bytes and shared generator provenance. Source views should reflect a normal Gandr application's folders without copying or cosmetically rewriting code.

- [x] **B192 — Extension cards and package documentation areas — complete requested website slice.** Present optional extensions as a card catalog. Each card opens its package introduction and documentation sidebar, with the applicable guide/reference links and the shared right-hand outline. Keep core Gandr docs separate, and keep planned packages honest about unavailable APIs. Reuse existing package pages and guides rather than duplicating authoring sources.

B186–B192 focused completion: the website uses app.json / build.py with routes/
at its application root; Source headings are relative while captured bytes stay
exact. Teaching examples share Learn at /docs/examples, with old page/Source
aliases; Samples remain separate. Goose owns file tabs and List/Tree state.
Native Features accordions retain the 32 curated capabilities across seven groups.
Five Extension cards lead to package-specific introductions and existing guides;
planned packages remain labeled. Why Goose is consolidated under Why Gandr with
all fourteen attributed topics.

Chromium/Firefox observations: four persistent-sidebar/Back/Forward/player checks,
six structure/source/tree checks, six feature-publication checks and ten extension
checks. Twelve copy hover/style/keyboard checks pass; the earlier B154 icon now
has white strokes, a transparent background and hover/focus visibility. Existing
21 canonical example profiles are refreshed using their actual focused harnesses.
A Firefox Source-navigation test race was fixed by awaiting the target URL, keeping
the exact-byte assertions. No full suite or precision benchmarks were run.
Typed public route/query state (B017), general nested application layouts and
broader navigation failure/history hardening (B150) remain separate. B008 cleanup
syntax still awaits the previously requested choice.

- [x] **B193 — Reader-facing documentation without backlog IDs — complete.** Remove work-item identifiers from Features, Learn/Reference, teaching/example capability badges and extension documentation. Use descriptive roadmap links and ordinary feature names; keep stable IDs on the roadmap and internal tracking/provenance. Remove ID prefixes from displayed teaching-source comments without duplicating or rewriting displayed code. Verify rendered reader copy, exact sources and retained roadmap IDs; no new runtime feature.

B193: 132 native reader pages pass the ID-free text/link check; roadmap work and
release IDs remain. All21 canonical example receipts and the changed callback/store
source proofs are refreshed. Final website publication is being recorded. No full
suite or benchmarks. Source bytes and historical evidence are preserved.

December 14 parallel core pickup authorized by the project: B008 effects/lifecycle, B006
reactive dependencies and B009/B013 richer values/stores. Agents first establish
non-overlapping actionable increments from existing accepted design. The earlier
B008 cleanup syntax choice is still pending; the explicit registration proposal
remains the recommendation, not an accepted API until the project answers.

- [x] **B194 — Ordinary Goose effect calls and owned cleanup — bounded increment complete under B008.** User approved explicit cleanup(value) trailing registration. Implement typed ordinary helper calls, owned capture/cleanup storage, cleanup-before-rerun/disposal, no SSR apply and post-DOM scheduling. Reuse Goose support modules; do not reserve placeholder subscribe/unsubscribe operations as language intrinsics. Add source-backed native/Wasm/browser proof and documentation. Broader async/dynamic effects remain separate.
- [x] **B195 — Selected synchronous memo dependencies — bounded increment complete under B006.** Track a conditional memo's selector and active branch at settlement, retaining conservative metadata/fallback for unsupported shapes. Preserve scheduling/equality and existing syntax, demonstrate inactive-edit recomputation suppression in native/Wasm, and publish an actual example and documentation. This does not complete a general dynamic graph.
- [x] **B196 — Owned string fields in default record stores — bounded increment complete under B009/B013.** Add bounded UTF-8 fields to default resumable flat records, typed record props and record draft updates using the canonical owned-text runtime. Preserve committed reads, semantic equality, deterministic byte state and native/Wasm resumption. Keep nested/collection stores and the experimental non-resumable collection profile separate. Add a real source example and focused verification/documentation.

B193 final evidence: results/batches/reader-copy-20261215T045606Z/manifest.json.
The effect-cleanup choice is now approved: explicit cleanup(value) trailing blocks.
B194–B196 agents have GO after that publication freeze; earlier pending-choice
notes are historical and do not override this approval.

Package direction reaffirmed by the project: B099/B110 should reuse Goose's flat
root-declared source packages and fetching/cache as the foundation. Gandr adds
GSX/CSS/build/target integration. Start a later proof with commit pins and local
paths; keep a separate resolver/registry/lockfile and HTTP snapshots deferred.
This does not replace the active B194–B196 implementation batch.

B150 follow-up found during core integration: the older broad
tests/solid_compiler.py rejection list still treats stored string signals as
unsupported, although that feature is already implemented. Keep that failed
attempt as evidence; refresh historical acceptance/rejection expectations before
a full-suite gate. The active batch verifies its existing scalar scheduling
fixtures directly and does not treat that stale broad suite as a passing check.

B194–B196: three canonical source-backed demos pass15 combined native/Wasm and
Chromium/Firefox observations, including exact state parity, completed resumption,
served Wasm/source fidelity and executing Docs previews. Effect checks record real
Goose resource lifetime traces and DOM-before-cleanup/apply ordering. Selected memo
checks instrument evaluator execution in test-only native/Wasm code. String records
prove Unicode, live typed props and equal-update suppression. Existing scalar
scheduling passes20 observations and draft compiler checks pass16; real TextMate
and formatter adapter checks pass. All137 reader routes are ID-free; roadmap IDs
remain. No full suite or precision timings. Broader master items remain partial.

Integration corrected default/async string-field type classification (the SQLite
example exposed it), scoped helper calls to effect apply and preserved print-only
effects/async namespace/collection helpers. The native/Wasm trace verifier buffers
Goose stdout chunks into lines; it does not assume one callback per print call.
The earlier broad rejection suite has stale stored-string expectations; B150
tracks it, and that suite is not represented as passing.

- [x] **B197 — Website describes current implemented behavior — implemented and published.** Remove future-direction/design demos and forward-looking promises from landing, Features, examples, docs and extension catalogs. Plans belong in the roadmap; preserve their design/source material rather than deleting it to re-add later. Keep precise current limitations, attribution and historical benchmark evidence. Audit/count concrete moved sections, keep useful implemented runtime demos honestly labeled, and verify no speculative demo is presented as a working API. Continue the authorized B194–B196 core batch alongside this presentation work.

- [x] **B198 — Anonymous GSX fragments and direct fragment returns — implemented and published.** Support <>...</> as sibling grouping without an emitted HTML wrapper, including direct return <>...</>; as well as the parenthesized form. Preserve child ownership, binding order and rendering semantics across supported profiles; no keyed/attributed Fragment API requested. Add a real source example, native/Wasm execution/browser preview and Learn/Reference coverage, with formatter/highlighting compatibility. Continue B194–B197 work alongside it.

B197/B198 final focused evidence:20 four-profile native/Wasm/browser observations;
all25 canonical publication receipts refreshed; eight current-only website, six
Features, ten extension, four persistent-sidebar and six structure observations
pass. Anonymous/nested fragments preserve sibling order and state parity, direct
returns execute in Chromium/Firefox, and source-backed Learn/Reference players
show the actual file. Formatter passes31 normal and31 ASan/UBSan checks. Experimental
collections explicitly reject fragments; no keyed Fragment API is introduced.
Four preserved planning sections live at /roadmap/{async-direction,ui,search,
optimizations}; UI/search are status-only outside roadmap. Full suite/timings
remain deferred. A legacy formatter loose-report overwrite is documented in
build/formatter-review/provenance-note.md; its producer now defaults to build/.

- [x] **B199 — Required GSX children slots — bounded implementation complete under B011.** User picked up runtime children/slot composition after B198. Reuse `Children` from static Markdown for one required nested-markup parameter, exact-once placement and forwarding through ordinary components. Preserve lexical signals/handlers while attaching to the receiving component's existing output ownership; do not add a new scheduler, HTML-string prop or reinvocation API. Prove native/Wasm updates and existing async fan-out/ownership, publish source-backed examples and Learn/Reference coverage. Named/optional slots, render factories, inherited providers and automatic runtime router layout composition remain separate.

B199 focused evidence:11 native/Wasm/diagnostic checks,33 static Markdown content
regressions and27 combined core native/Wasm/Chromium/Firefox observations pass.
Learn/Reference players execute the canonical source; async source-only page is
exact and carries no fake preview. All26 selected publication receipts refreshed,
35 Features in seven groups verified, four Docs-navigation and144 reader-route
audits pass. Existing broader B011 scope remains open. No full suite or timings.
An initial source-only-page check incorrectly waited for a Wasm bootstrap; fixed
the harness to verify its static source without requiring hydration. Failed log
is retained. Next proposed: B017 GSX route layouts using the same Children slot;
not started by this completion.

B110 discussion update: Vite-like flexibility recommendation is recorded in
build-integrations.md: one validated config, named target/host environments and
ordinary Goose extensions contributing declared tasks to a framework-owned
build graph. Initial translation-generation/search proof is proposed only.
No plugin-engine implementation is authorized by the question; active B200
route-layout work continues.

- [x] **B200 — Matched GSX route layouts — bounded implementation complete under B017/B011.** User authorized GSX route layouts using B199 Children. Implement matching sibling file/folder Layout(children: Children), nested outer-to-inner composition, reactive layout/page state, exact-once children checks, per-page Wasm and exact layout/leaf/CSS Source provenance. Retain typed static Markdown frontmatter layouts, with clear contract diagnostics when a GSX leaf is placed under a metadata-only template. Reuse the existing compiler/parser/children machinery and route discovery/cache; add a source-backed running example and Learn/Reference updates. Persistent layouts across navigation, async route configuration, dynamic parameters and new build-plugin APIs remain separate.

B110 accepted refinement: executable ordinary Goose is the first build
configuration mechanism. Defer any new JSON/other config format until needed;
this supersedes the JSON-first proposal above. Reuse Goose packages/.build
C sources, flags/libraries and optional dependency-owned CMake targets. Record
native/Wasm host distinctions and typed FFI wrappers. Existing prototype JSON
inputs require an explicit later transition, not an unrequested migration now.

B099/B110/B082 distribution discussion: prepare importable runtime/build-library
package boundaries for Goose dependency fetching/pins, while keeping CLI/native+
Wasm toolchain bootstrap/install separate. Current monorepo is not automatically
an importable Gandr library package. Source packaging is proposed, not an extra
implementation started during B200.

Accepted B082/B110 distribution direction: own global Gandr installer/launcher
and toolchain provisioning; Goose source dependency resolution/pins underneath.
Local Goose package asset proof carries non-Goose GSX and CSS through embed_file
and compiles/runs successfully (build/package-assets-proof). B099/B110 still need
actual component/asset build integration; do not claim direct packaged GSX imports
work today. No package/plugin implementation replaces the active B200 task.

B082/B110 on-demand execution clarification: evaluate Goose-managed package tool
entry points, resolved-ref executable caching and argument forwarding (npx/dlx
experience). Optional global shim installation can be separate. Proposed upstream
`goose exec` syntax is not implemented or approved, and no external request was
sent. Consider a local importing runner as a bounded proof; preserve own bootstrap
for toolchain provisioning/fallback. See distribution.md; B200 continues.

- [ ] **B201 — Goose package-tool distribution PR — deferred until after go-live.** the explicit project decision: launch with Gandr's own installer/global CLI and toolchain provisioning. After go-live, prepare a PR for upstream Goose adding the package tool execution/install support needed to distribute and invoke Gandr through Goose's package system (named tool entries, resolved-version fetching/build caching, argument forwarding and optional command shims). Exact API/CLI and prebuilt-versus-source behavior require a focused proposal; do not claim existing goose exec/install support. Keep library imports and installed toolchains distinct. This is a post-launch action, not a developer-preview release gate or authorization to open an issue/send a PR now. Coordinate B082/B099/B110; preserve a viable standalone installer.

Latest distribution decision supersedes earlier primary-upstream-exec
recommendations: own installer for launch; B201 upstream PR after go-live.

B082/B099/B110 release-shape requirement: make the standalone installation
approximate eventual Goose tool-package distribution. Include valid source SDK
package roots/non-binary GSX/CSS/assets and explicit tool source entries alongside
matching prebuilts/toolchains; reuse Goose fetching once those entries exist.
Generate release views from canonical monorepo sources, verify relocation and
asset/native-dependency lookup, and avoid binding our format to Goose's private
cache paths. Exact layout is proposed; no wholesale repository move or new
package resolver is authorized by the discussion. B201 upstream PR stays post-launch.

B082/B110 consumer distribution requirement: no Python/Node runtime requirement
for Gandr application creation/build/run. Use Goose for shipped compiler/build/
configuration tooling; contributor-only repository/website/testing scripts may
remain Python/Node. Port remaining consumer bootstrap, stage-cache behavior
and command orchestration rather than merely wrapping them. CSS/assets, generated
browser JS, prebuilt tools and C/native dependencies remain legitimate payloads.
Require clean-environment evidence before marking the consumer boundary complete.

B082/B110 accepted consumer acceptance criterion: default create/build/run
requires only bundled Gandr/Goose/Wasm tooling and the normal C compiler/platform
SDK prerequisites. No mandatory Python, Node/npm, Make or CMake for an ordinary
app. Bundle/manage framework dependencies where practical; explicitly selected
native packages may declare additional requirements. Validate in a clean
environment before closing the migration; current broader doctor requirements
are not evidence this is achieved.

Accepted environment split: Pixi is for Gandr contributors/framework builds and
repository dependencies, not ordinary Gandr application users. Align consumer
installer/doctor/docs with the Goose/Clang-level requirement, while keeping
contributor setup separate. Current Pixi coverage remains subject to its own
validation; choosing its role does not certify all platforms/dependencies.

B200 focused evidence:14 actual native/Wasm/cache/diagnostic checks,23 routing
and33 content regressions,11 children checks, ten Chromium/Firefox route-layout
observations and27 prior core observations pass. All26 canonical publication
receipts refreshed. Four-file tabs preserve exact sources; native Source includes
leaf/layout/CSS snapshots; separate page modules and fresh full-document state
are verified. Features36/seven categories, six Features/six structure checks and
146 reader routes pass. An early browser readiness predicate referenced an
undeclared global during navigation; corrected to globalThis.gooseSolid. Catalog
file-list metadata uses fixed-capacity fields to obey Goose value/array rules;
failed attempts are retained. No full suite or precision timings. Broader B017
and B110/B082 migration goals remain open; B201 stays deferred after go-live.

- [x] **B202 — Multi-file browser replaces the file strip above code — implemented and published.** The project clarifies that List/Tree belongs in the existing file-selection area immediately above the code, replacing the duplicate filename strip and separate side browser. Reuse the same source selection and real files across route-layout examples, teaching entries and samples. Keep Code/Preview behavior and source fidelity; verify wide/narrow layout and selection in both views.

B020 renderer-policy discussion: evaluate zero-wait immediate slots as the
default after processing ready synchronous work; positive initial waiting can
remain optional under one shared deadline. Preserve critical HTTP status/head/
no-JS requirements, patch ownership, Reveal visibility and backpressure. The
low-level renderer already accepts budget0; compiled native streaming is still
pending. Recommendation recorded in par-design-discussion.md, not a newly
approved policy or implementation replacing active B202.

B202 evidence: six Chromium/Firefox structure observations cover three real
multi-file entries, geometry directly above full-width code, no duplicate strip/
sidebar, List/Tree selection and390px layout. Ten route-layout and27 core
observations pass; all26 canonical source-publication receipts refreshed and
146 reader routes pass. Three desktop/mobile screenshots captured. Source bytes
and actual preview controls remain verified. Full suite and benchmarks deferred.
B020 immediate-slot/optional-shared-wait proposal recorded separately; no runtime
streaming default or implementation changed by this UI work.

B020/B110 requested render-wait configuration: sensible framework default and
application setting in the shared Goose configuration, page overrides and
possible per-boundary/component controls. Proposal: provisional0ms default;
page budget replaces app default; local use-site caps shorten the page/ancestor
absolute deadline from initial-render start. No per-component timer resets or
accumulated list delays. Keep query deadlines, critical headers/status and Reveal
separate. Local syntax/default/precedence remain under discussion, not implemented.
See par-design-discussion.md and async-component-roadmap.md.

- [x] **B203 — Extension catalog coverage and ORM terminology — completed catalog slice; names remain tentative.** Requested December 15: make optional-package work discoverable from Extensions, including the UI component-library scaffold and static-search plans as well as the existing database, i18n and auth packages. Preserve B192's package-specific documentation areas and B197's current-only capability claims: clearly separate working experimental packages from scaffolds/plans, linking future work to the roadmap rather than inventing APIs. Use **ORM** as the database package category, while accurately describing the current bounded typed SQLite implementation rather than claiming a complete ORM. Paraglide is the i18n reference; Drizzle is the typed-query reference; shadcn/ui informs the UI-library direction without React or Tailwind dependencies. **Drizzlish** and **Paraglidish** are tentative names, not adopted package identifiers. The project proposes an **-ish naming convention only when a package substantially follows its reference's API and behavior**; superficial inspiration alone is insufficient. Review implemented similarity and attribution before selecting names or renaming packages/URLs. Inventory other optional tools before adding cards; do not portray contributor tools or core platform capabilities as implemented extension libraries. Coordinate B025/B092/B106/B109/B110/B163/B192/B197. Recording this follow-up does not start implementation.

B017 router requirement — intent preloading (December 15): preload an internal
destination URL on link mouseover, before navigation. Design keyboard-focus
equivalence and optional touch/programmatic triggers alongside hover. Distinguish
route code/assets (including page Wasm/CSS/bridge dependencies) from eligible
read-only destination data; integrate the latter with B034's shared operation,
parameter and request/session identity so navigation consumes the prefetched
work rather than fetching again. Preloading must not activate the route, change
the URL/history, mount visible components or execute mutations/actions. Define a
small configurable policy for intent delay, bounded speculative work, freshness,
invalidation and cancellation; avoid a separate preload-only data model. Failed
or stale speculation must leave ordinary navigation usable. Acceptance: hovering
a link starts eligible work, clicking reuses it, and changed parameters/context
cannot reuse the wrong result. Public client navigation and its dependencies
remain unfinished; this records a requirement, not a working router feature.
See application-state.md. Broader router capability review remains under B017.

Active December 15 batch: the project authorizes several implementations with agents.
B203 covers extension discovery/ORM terminology; B082/B110 targets a bounded
Goose-native consumer build entry; B096 targets clickable actual component
definitions; B017 targets static destination asset warming on hover/focus.
Shared-data preloading and general navigation/cache behavior remain separate
requirements, not implied by the asset slice. Focused checks and one integrated
website publication are planned; no full suite or precision benchmarks.

December 15 batch completion (B203/B017/B096/B082/B110):

- B203 now publishes five extension cards: typed ORM, i18n and auth, plus
  explicitly labeled UI scaffold and search plan. Existing package URLs and
  source-backed documentation remain intact. Drizzlish/Paraglidish and the -ish
  convention remain proposals requiring real API/behavior similarity; no package
  rename is implied. Ten extension and eight current-site browser observations
  pass across Chromium/Firefox.
- B017 first intent-preload slice: Goose route discovery emits an allowlist of
  actual interactive page Wasm. The documentation host warms those bytes on
  hover/focus after its configured75ms delay, bounds speculation, and lets actual
  Docs navigation join/reuse the fetch. Five transport checks and four browser
  observations verify one asset request and no speculative HTML, component or
  application-data execution. This is a host capability, not a public typed
  application router or shared-data preload/cache API. Broader B017/B034 remain
  open. See [contract](router-preloading.md).
- B096 shared-component Source links: the Goose presentation lexer links actual
  shared component tags to definition anchors derived from the shared source.
  Exact landing/layout/CSS bytes and unique actual-definition anchors pass in
  both browsers; a native lexer fixture covers source preservation and unknown/
  quoted names. Local component resolution, arbitrary imports/package graphs and
  full semantic navigation remain open. See [contract](source-navigation.md).
- B082/B110 bounded consumer proof: an executed typed build.goose entry and an
  internal Goose executor build real GSX/native/Wasm/assets with Python/Node
  absent from a tool-only PATH. Preserved artifacts, HTTP checks and both-browser
  Counter behavior support the proof. Public build/dev deliberately retain the
  existing Python stage cache until B045 is ported; contributor launcher bootstrap,
  general build-library/package APIs and clean standalone installation remain
  incomplete. New starters include the Goose entry plus compatibility metadata;
  no second public build command is adopted. The standalone host now uses its
  own minimal application.build rather than the reactor's optional auth/database
  adapters; existing starter/no-op/CSS invalidation checks pass after this fix.

Shared-source publication refreshed all26 canonical example receipts and
verified actual source/artifact/harness bytes. Focused routing23 and core27
checks pass. Full suite and precision benchmarks remain deferred. Proposed next
pickup: B045/B110, port incremental stage caching to the Goose consumer executor
before switching the canonical build/dev path; preserve current invalidation and
unchanged-output contracts. Do not start automatically.


- [x] **B204 — Solid 2 conditional class values — completed bounded synchronous slice.** The project accepts the Solid2 class model December15: `class={{ active: isActive, disabled: isDisabled }}` with ordinary bare signal reads, plus canonical class-array composition for base strings and conditional objects where implemented. Keep static class strings valid, require Goose boolean conditions, preserve native SSR/resumption and staged reactive publication, and change DOM classes only when the resolved class value changes. Class names remain static source literals in this first compiler slice. No classList or class: directive alias; verify the current Solid2 migration/reference. Add actual source-backed live example, Learn/Reference guidance and native/Wasm/browser checks. General dynamic object keys/collections, CSS token/provider/class validation and unsupported compiler profiles remain separate requirements; adopting the class model does not implement CSS type safety. Coordinate B012/B092/B084/B001.

Active December15 follow-on batch: B204 conditional classes; B045/B110 Goose
consumer stage cache preserving canonical build contracts; B096 route-local and
layout Source-definition navigation; B092/B155 first actual UI primitives in the
separate optional package. Four agents work independent source areas; parent
owns integration/docs/catalog/publication. Choose small usable slices and defer
breadth-first hardening under B150. No full suite or precision benchmarks.

- [x] **B205 — Learn and Reference in primary navigation — completed.** The project requires December15 that Learn and Reference become separate navbar links instead of sidebar-top tabs. Keep the section-specific sidebar, active section indication, existing docs URLs, no-JavaScript links and retained sidebar scroll during compatible navigation. Update browser navigation guards/tests that previously identified platform docs by the tab strip. This steers the active B204/cache/Source/UI batch; no new router language API is implied.


B205 follow-up: the project reports the navbar jumps between pages and requests the
same navbar throughout. Measure main-page geometry, scrollbar/reserved brand
space, responsive links and Source-page shell differences; fix shared rendering
rather than duplicating navbar markup across routes. Preserve the accepted
landing-logo handoff. Include no-JavaScript and narrow-screen behavior.

- [x] **B206 — CSS syntax highlighting and source formatting — completed structural slice.** The project requires a CSS color formatter on the website. Asked whether this means CSS syntax highlighting/color-value display, readable source formatting, or both. Continue independent navbar/core batch work while awaiting the answer; do not infer adoption of a new styling language or CSS type-checker. Whichever scope is chosen, displayed code must remain exact authored source and ordinary CSS remains canonical. Coordinate B057/B059/B092/B096 and the website Source/code viewers.

B206 clarification: the project explicitly chooses both syntax highlighting and readable CSS source formatting. Implement in Goose, keep source display exact and ordinary CSS semantics intact.

- [x] **B207 — Samples opens its first application — completed.** The project requires removing the extra /samples landing listing. The main Samples link opens the first sample (currently ToDo); /samples and its Source bookmark remain usable aliases for that view. Keep the sample sidebar available to switch between ToDo and Dashboard, and preserve full downloadable/source-backed application content.


- [x] **B208 — Source-backed compilation and async-dispatch walkthrough — completed teaching slice.** Show real GSX beside the actual compiler-emitted Goose, with files generated during the documentation build rather than handwritten expansions. One async walkthrough must make early dispatch clear: a parent request, two instances of the same child component and a different child component all start eligible independent work before rendering consumes results. Record actual native/Wasm dispatch/completion/render steps, not invented timings. Explain compiler-generated component setup and resumable function frames versus runtime scheduling and rendering; dependencies and unresolved branches remain barriers. Use plain lifecycle language instead of requiring newcomers to learn “ownership”; component removal/cancellation and stale-result protection are familiar expected behavior, with technical details in reference documentation. No claim of arbitrary dynamic component discovery or general streaming SSR. Coordinate B004/B007/B001/B096.

- [x] **B209 — Remove redundant source links from previews — completed.** Remove GSX SOURCE / COMPONENT SOURCE header links inside live preview frames; the surrounding Code tab already returns to exact source. Retain functional preview status and standalone page behavior. Verify the Code/Preview switch preserves current state and that full source remains available. This is presentation cleanup, not removal of the navbar Source feature.


B208 teaching clarification: cancellation and stale-result behavior should be explained in Learn as expected component lifecycle, not given dedicated showcase prominence. Preserve existing source/tests and old URLs as reference evidence. Lead the new example with the compiler's static component/input analysis and generated resumable frames, followed by runtime ready-work service, host I/O admission and completion-driven continuation. Distinguish request-start commands from actual transport network timings. Renderer invocation is not required to start eligible work.


December15 integration evidence and scope:

- B204: strict boolean class objects/arrays, SSR/resumption and changed-token writes are implemented in the default synchronous profile. Six core examples pass32 native/Wasm/browser observations, including external class retention and actual stylesheet colors. Overlapping tokens reject in this first slice; general dynamic maps and CSS type safety remain open.
- B045/B110: public build/dev stages now use the Goose executor and its content-verified four-stage cache, including no-op timestamp preservation, CSS-only invalidation and failed-output rejection. The source-checkout launcher still uses Python to bootstrap that executable. A sparse-PATH native/Wasm/HTTP proof excludes Python/Node from the consumer build itself; both-browser counter proof passes. General build graphs, imports and release installation remain open.
- B096: route/template-local component definition links now take priority, with actual shared-component fallback and unique anchors. Both-browser exact-source/navigation checks pass. Arbitrary imports and package graph resolution remain open.
- B092/B155: separate optional UI package now has Button, IconButton and native Accordion with typed activation callbacks and ordinary CSS. Native checks and two browser groups cover keyboard activation, native disabled behavior, disclosure, labels, stylesheet delivery and exact served Wasm. General forwarding/imports and the broader headless suite remain open.
- B205/B207: shared GSX navbar also renders the Source shell; measured geometry agrees across nine routes and four viewports in both browsers. Learn/Reference stay visible, sidebar navigation is retained, and Samples opens ToDo with Dashboard available in its sidebar.
- B206: shared Goose CSS highlighting is used by Source/code views, and the separate Goose structural formatter formats the authored website stylesheet. Both-browser CSSOM comparison preserved431 rules before the intentional mobile overflow fix. Focused syntax/exact-byte and formatter/idempotence checks pass. This is not full CSS validation or CSS type safety.
- B208: the new Learn walkthrough shows parent work, two Metric instances and Profile, actual emitted Goose and a controlled dispatch trace. Eight request starts precede all completions and rendering, followed by out-of-order completions and validated14/54/94/134 results. An optional contributor Wasm check executes the same module-scoped-state fixture and compares trace/HTML with native; the displayed trace is labeled native. No network-latency benchmark or new dynamic/streaming renderer is claimed. Learn describes obsolete-response protection with Alice/Bob and ordinary cancellation instead of making ownership jargon a prerequisite; old regression/example URLs remain usable.
- B209: preview source banners are removed; Code and the main navbar Source action remain available. Source-backed Code/Preview behavior and exact displayed files are checked with the focused publication work.

All27 canonical example publication receipts now match actual source, plan, harness, host and artifact bytes. Final integrated website publication and reader checks are recorded in build/classes-ui-batch; full suite and benchmarks remain deferred. B150 follow-up: the existing example catalog can produce repeated topic groups when entries of the same group are noncontiguous. Consolidate its navigation grouping later; this does not change the example source or runtime contract.


- [x] **B210 — Animated async dispatch and rendering walkthrough — bounded increment complete.** Requested December15: an actual HTML visualization for How async requests start, with a vertical indented component tree, independent request flights to/from a right-hand service lane, pending indicators, meaningful response data and a visibly separate renderer cursor. Include play/pause/replay and stepping so dispatch, completion and rendering can be distinguished. Explain a dependent child becoming ready in the parent's completion rather than implying an extra render traversal. Reuse the visual model for a clearly labeled streaming-design scene: one shared initial render budget, pending holes, continued ordered serialization and later slot-targeted patches when data arrives. Current compiler-driven dispatch is verified; general compiler-generated streaming SSR remains B020, so do not present the design animation as a completed streaming implementation. Keep authoring/interaction state in GSX/Goose and generic browser timing/presentation in the host; use deterministic educational timings, not performance measurements. Preserve the existing source-backed compiler/trace walkthrough and label its numeric adapter keys rather than pretending they are realistic application results. Verify current Solid2 scheduling before making competitive claims; source-order visitation does not alone imply request serialization.


- [x] **B211 — Fair async scheduling comparison with Solid2 — source review and scoped documentation complete.** The project explicitly requires truthful, balanced comparisons. Early async work/decoupled visibility are not unique: Solid2 has eager memos and can start sibling/preloaded work concurrently. Verify precise examples before claiming Gandr avoids a Solid waterfall. Show the Solid repair (separate eager memos, upfront requests/Promise.all or preloading), distinguish JavaScript await sequencing from a Solid runtime limitation, and preserve genuine input/branch/side-effect barriers in Gandr. Publish current Gandr limitations alongside differences: bounded profiles/static analysis, restricted values/composition and pending compiler-driven streaming SSR. Do not claim a measured performance advantage without matched evidence; no full benchmark run is authorized by this documentation comparison. Coordinate B004/B020/B104/B208/B210 and solid-compatibility.md. Sources checked December15: Solid2 createMemo reference, ASYNC_WATERFALL and SSR_BOUNDARY_WATERFALL diagnostics, and the current migration guide.


- [x] **B212 — Bounded string effect triggers and helper arguments — bounded increment complete.** Away-work pickup under B008/B196: reuse owned bounded strings in default synchronous GSX effects with the existing Goose trailing-block syntax. Preserve scalar effects, helper calls, cleanup ordering and staged publication. Implement only a small accepted slice; no new async-effect authoring or escaping closures. Add actual source example and native/Wasm evidence; general captures remain B008 work.
- [x] **B213 — Standard aria/data metadata attributes — bounded increment complete.** Away-work pickup under B012: native/resumed/reactive aria-* and data-* values use ordinary GSX attributes and scalar/bounded-text values. Validate attribute spelling, escape values and reject generated data-gs-* identity overrides. This is standard HTML metadata support, not a complete ARIA semantic validator or arbitrary DOM-property API. Add focused native/Wasm/browser evidence and a source-backed example.
- [x] **B214 — Controlled optional UI Switch and ToggleButton — bounded increment complete.** Away-work pickup under B155/B012: caller-owned boolean props, typed fn(bool) callbacks and native-button keyboard activation, labeling and disabled suppression. Ordinary package CSS; no React, new JavaScript application model, Tabs/Dialog redesign or broad headless-suite claim. Package source/examples/docs and focused browser evidence must agree.


- [x] **B215 — Independent async lets across pure intermediate derivations — implemented and native/Wasm verified.** B211's functional/source probe found a real current limitation: `let first=fetchNumber(id); let formatted=first*2; let second=fetchNumber(id+1); return formatted+second;` initially delayed the second request through a conservative lexical barrier. Under the accepted automatic async-let direction, independent ready inputs in a straight-line block should start without waiting for a pure intermediate value. Remove that unnecessary dependency, prove both starts precede the first completion on native/Wasm, and preserve results, cancellation, explicit await, ordinary if and short-circuit/effect barriers. Do not claim universal speculation or a Solid advantage from this fix. Document precisely which pure forms are eligible and any remaining barrier cases. This is a functional ordering proof, not a timing benchmark. Coordinate B004/B211 and Par design records.


- [x] **B216 — Native hidden boolean visibility — bounded increment complete.** Away-work B012 pickup: ordinary `hidden={bool}` in the default GSX profile, with strict type checking, SSR presence/omission, resumption and reactive generic-host updates. Hiding must retain component state and work; it is not Show/disposal. Keep one standard HTML spelling and no new CSS directive or implicit lifecycle. Add actual native/Wasm/DOM evidence and an example showing retained state after hide/show. This does not add arbitrary HTML properties, multi-select or a general dynamic rendering API.


- [x] **B217 — Typed string component callbacks — implemented and published.** B011/B196 increment: fn(string) and local string handler parameters, owned bounded-text staging, literal/live child arguments, caller authority and existing non-escaping/static ownership restrictions. Canonical StringCallbacks.gsx and actual native/Wasm handler proof; controlled TextField probe needs no new event ABI. Do not generalize to arbitrary callbacks/escaping closures.
- [x] **B218 — Native progress and optional UI Progress — implemented and published.** Standard progress intrinsic with integer value/max, native missing-value indeterminate behavior and accessible label. Optional package determinate wrapper adds no JavaScript application state. Native SSR and actual two-browser Wasm progress update proofs pass; keep richer numeric/form attributes separate.
- [x] **B219 — Demonstrate existing bounded async string parameters — evidence and live integration complete.** Source review found string arguments already supported by defined async functions and async-view owners. Add actual Component/Functions/capability source, native/Wasm suspension proof and controlled HTTP live preview. Refresh stale contracts rather than claiming a newly added ABI. Standalone diagnostic entry/external adapter remain i64-only.
- [x] **B220 — Keyed UTF-8 record examples and evidence — existing support documented and verified.** Default bounded keyed renderer already compiles owned UTF-8 fields after the record-string work. Add NamedUsers.gsx, native/Wasm rename/reorder/escaping proof and real-browser retained DOM verification. Update stale strings-unsupported documentation only to the tested bounded scope: eight slots, integer keys, owned text, synchronous rows; no nested/async lists or general field tracking.
- [x] **B221 — Static documentation search foundation — bounded increment complete under B109/B110.** Goose exporter enumerates only canonical public Learn/Reference routes and renders their actual HTML without starting a search server. Separate optional package builds a deterministic index and native/Wasm query API accepting bytes, with title/heading/body ranking, prefix matching, stable ties and bounded snippets. Do not index Source, private design/archive or code/navigation chrome. Initial CLI/library proof and real site-content index; browser widget, plugin DSL, multilingual normalization and advanced ranking remain separate. No Pagefind parity claim.
- [x] **B222 — Controlled optional UI TextField — bounded increment complete under B155/B217.** Native labeled input with caller-owned bounded text and fn(string) callback through the existing onInput event payload. Required label and disabled behavior, no new DOM event ABI, arbitrary attribute forwarding or full validation library. Add actual Unicode/parent-update/native/Wasm/browser example/provenance and package documentation.


B002/B005 pending-read API assessment: current async-view pending() export reports staged writes, not signal-specific replacement generations. Do not expose it as isPending(asyncSignal). A future read-query must preserve first-readiness Loading, retained refresh and Solid2's explicit-refresh/pending distinction. Canonical prospective class usage is class={{ stale: isPending(reply) }}, never the removed class: syntax. This remains a design question, not an implementation started during away work.

- [x] **B223 — Relocatable local developer tool bundle — local Linux proof complete under B082/B201.** Build an allowlisted local bundle containing compiled Goose Gandr tools, required source/templates/runtime/bridges and pinned Goose/native-Wasm toolchains, launched without Python or Node. Verify relocation into a path containing spaces and actual new/check/build/counter behavior with a sparse consumer PATH. No global install, release upload, network updater or dependency resolver is authorized; contributor packaging may use Python. Exclude private/design/results/test/cache material and record toolchain provenance. This is a local distribution proof, not a shipped public installer.

- [x] **B224 — Native controlled textarea — bounded increment complete under B012.** Reuse the bounded string input event ABI for ordinary textarea value/onInput authoring. Preserve actual SSR body escaping/newlines, browser live value, no-refetch resumption and caller-owned text. Add source-backed example and focused native/Wasm/browser proof. Do not add form-validation/select APIs or new spelling; keep the default synchronous profile bound explicit.

B215 evidence: tests/automatic_async_let.py/.mjs proves both starts precede completion through a pure intermediate; tests/async_argument_readiness.py/.mjs covers helper arguments and flat record readiness. Existing native/Wasm async semantics, multiple arguments and zero arguments pass. No timing claim or universal speculation.

B223 evidence:125 manifested files with exact hashes, upstream/project notices, no symlinks or contributor cache folders; relocated into /tmp paths containing spaces. Sparse-consumer new/check/build/native HTTP passed. Chromium and Firefox prove native SSR, zero-write Wasm resumption and actual counter interaction. Installed doctor reports bundled compiler versions and system C/pkg-config/libuv accurately; Python and Node are not consumer dependencies. See docs/design/tool-distribution.md and build/tool-dist-proof. No public installer/release or global install was performed.

- [x] **B225 — Located component/prop diagnostics with supported-name hints — implemented under B084.** Preserve opening-tag and attribute-name positions through the shared AST and existing original-source map. Unknown components and unknown props remain strict errors, with exact source locations and deterministic bounded supported-name hints. Verify text/JSON output including included-source mapping. No fuzzy suggestions, new syntax, LSP or broad diagnostic rewrite.

- [x] **B226 — CSS-only development replacement — bounded increment complete under B120.** First accepted HMR increment for the existing starter/dev workflow: opt-in trusted development CSS source, Goose-owned revision checks and fresh CSS delivery, generic browser stylesheet replacement preserving live Wasm/signal/DOM state. Normal build/native serving keeps dev endpoints/scripts disabled. Verify an outside-checkout project and installed bundle with actual stylesheet edits, unchanged counter/DOM and no Wasm refetch. Existing app.css convention; no new configuration syntax, GSX watching, server restart, image migration or full HMR claim.

B225 evidence: tests/diagnostic_hints.py verifies exact Unicode-codepoint line/column, text/JSON hints, unknown components/props and included-component use. Focused solid compiler/native checks pass. Parser/AST positions remain diagnostic metadata; no application syntax changed.

- [x] **B227 — Required boolean/integer Markdown frontmatter — bounded increment complete under B098.** Extend existing typed GSX layout metadata to required bool/i64 fields alongside strings. Use canonical bare booleans/signed decimal values and emit actual typed AST constants; preserve missing/wrong-kind source diagnostics and string escaping. Canonical Markdown/template example and native HTML/compiler proof. No YAML framework, null/default/optional fields, arrays, dates or nested metadata.

- [x] **B228 — Controlled native UI Checkbox — bounded increment complete under B092/B155.** Optional typed GSX wrapper for native checkbox/label/disabled behavior with caller-owned bool and fn(bool) change callback using the existing event ABI. Actual package example, source/build provenance and native/Wasm/browser proof. Preserve checkbox semantics as distinct from Switch; no React/runtime event model or broad form-validation layer.

- [x] **B229 — Live GSX generated-message example — completed through B262/B263.** Use the existing optional Goose i18n generator/library in an actual GSX component through an ordinary support adapter. Reactive count and bounded locale selection drive existing English/Spanish messages, shared native/Wasm implementation and completed-state resumption. Keep library Locale/typed message functions authoritative; any adapter restriction must be explicit. No new language syntax, JavaScript translation runtime, Intl expansion or route-locale policy. Add actual package source/build/provenance and live verification.

Historical B229 probe (resolved December16): ordinary generated i18n functions executed natively/Wasm, but the then-current default GSX could not use their returned text in rendered expressions. No surrogate JS/message implementation was added. See i18n-gsx-integration.md for the concrete probe and ordinary-import versus explicit-pure-capability alternatives; B262 subsequently implemented the bounded ordinary-Goose import direction and B263 verified the live locale/plural example.

- [x] **B230 — Selected-entry check through the Goose configuration — bounded increment complete under B045/B082.** Make source/installed check honor the canonical executable build.goose entry selection, rather than hardcoded src/App.gsx. Goose owns actual GSX/generated-model/client validation, without app Wasm/native builds or replacement of prior build output on failure. Verify alternate paths with spaces, absent App.gsx and invalid selected source. No new configuration syntax or consumer Python/Node dependency.

- [x] **B231 — Typed native keydown events — bounded increment complete under B012.** Use ordinary onKeyDown handlers and event.key through the existing bounded UTF-8 event_text ABI. Preserve browser default behavior and strict event-member/profile guards. Canonical small component and actual native/Wasm/browser key payload proof; no keyboard modifier/codes, preventDefault authoring API, keyed/async/collection handlers or broader keyboard-navigation library yet.


December15 away-batch evidence (full suite and benchmarks deferred):

- B210/B211: actual GSX animation plus balanced JS/GSX/Solid2 guidance, exact generated Goose/trace and both-browser sidebar/iframe proof. Streaming scene remains explicitly design; no completed streaming-SSR claim.
- B212/B213/B216/B217/B218/B219/B220/B224/B231:13 core examples now have67 native/Wasm/browser observations;34 canonical publication profiles match actual source/plan/tool/harness/artifact hashes. Text arguments, keyed strings and textarea were existing support made discoverable and verified, not newly invented ABIs.
- B214/B218/B222/B228: eight optional UI primitives with actual native/Chromium/Firefox proof, typed callbacks, disabled/native semantics and exact CSS/Wasm publication.
- B221: Goose-owned canonical public-doc export, article extraction and SEARCH2 token postings, stable prefix/ranking/snippet query library; native/full-index Wasm results agree. No website search widget or general build-plugin ABI is claimed.
- B223/B226/B230: relocated Linux tool bundle, actual installed selected-entry checking, invalid-source rejection, CSS-only dev updates retaining changed counter/DOM with one Wasm load, and normal-mode dev endpoint exclusion. Check directories are process-unique; dev replaces its launcher process. No global install/upload, GSX/Wasm HMR or cross-platform installer.
- B225/B227: original-file component/prop locations with supported-name hints; required string/bool/i64 metadata, actual native static preview and exact two-file browser source checks.

Reports are under build/async-ui-batch, build/core-examples-review, build/tool-dist-proof and build/typed-content. Failed attempts are retained, including the temporary missing textarea initialization, a shared test-port collision and selectors updated for multi-file inline players. B229 remains blocked on B099's ordinary Goose helper/import contract.

- [x] **B232 — Content-verified static search build reuse — complete under B045/B109.** Final away-window pickup at the two-hour mark. Reuse existing native compiler bootstrap checks and preserve unchanged index/manifest/output timestamps when declared rendered-content, builder/query/tool/harness inputs and artifact hashes match. Rebuild changed/removed content and reject corrupted/failed cached outputs. Keep default native builds Node-optional; Wasm verification stays explicit. No new configuration format, general plugin graph or website search widget.

B232 evidence: packages/search/tests/cache.py verifies no-op timestamps for index/manifest/marker/native tools/output, missing-manifest and corrupt-index rejection, changed content, valid page removal and both validation/Goose-builder failure marker preservation. Native tools reuse the shared compiler bootstrap with the query library declared as an input; the whole build rechecks inputs before publication. The actual72-page index passes full ordered native/Wasm query agreement, then reuses unchanged verified outputs. No website search widget or broader plugin graph was added.

- [x] **B233 — Larger static async component graphs — eight-signal slice complete.** Authorized December15 after the balanced Solid2 comparison. Remove the ordinary async-view profile's artificial four-signal ceiling using the existing bounded generated job storage, with actual native/Wasm memory and start-order evidence. The sixteen-signal attempt compiled but exhausted the browser activation stack; the supported ordinary profile is eight signals. Native generation replacement and reverse-order completion, actual Chromium/Firefox source updates and no-refetch resumption pass. Preserve the 63-field limit and separate network admission bounds. Evidence: tests/async_capacity.py, tests/async_capacity_browser.mjs and docs/design/async-capacity.md; failed sixteen-signal artifacts remain in build/async-capacity-16. This does not implement unbounded dynamic graphs.
- [x] **B234 — Compiler-generated typed component output streams — bounded initial-output slice complete under B004/B020.** Compile a small actual static GSX tree into the existing B054 typed output runtime, retaining generated async tasks and eager eligible starts. Verify useful shell output before held results, shared-deadline slots, out-of-order late patches, escaped values and bounded output on native/Wasm. Start with supported static tags/text/components and diagnose unsupported forms. Native incremental HTTP and browser handoff are distinct acceptance gates, not implied by packet parity.
- [x] **B235 — Incremental native HTTP response capability — initial integration complete under B020/B026.** Add bounded HTTP/1.1 chunked response begin/write/end, drain wakeups and disconnect cancellation to the native transport. Preserve ordinary one-shot responses, absolute request deadlines and global/per-connection byte limits. Connect B234 when its generated seam is available; verify actual early network bytes and later completion instead of calling buffered output streaming SSR. No new global/page wait configuration syntax is selected by this increment.
- [x] **B236 — Owned flat-record async arguments — local slice complete under B004/B009.** Extend existing declared shared flat records into local async function arguments without a new spelling or borrowed pointer escape. Preserve readiness/type checks and owned text fields. Server RPC record parameters, nested values/collections and arbitrary parameter counts remain separate. The shared payload store owns records/text through nested calls and actual external suspension. Invalid shape/text/boolean cells reject without traps; server and synchronous-helper record parameters diagnose explicitly. Native/Wasm execution and ASan/UBSan pass through scripts/build-async-record-args.py. See docs/design/async-record-arguments.md.


B234/B235 evidence: actual GSX produces typed intrinsic/value streams using the canonical B054 runtime. Native and Wasm conformance reaches final output EOF after out-of-order completions; the standalone returned-frame fixture uses1024 pages, while the actual page client remains256. Native HTTP checks prove early bytes with pending tasks, correct late DOM placement, two concurrent request identities, Chromium/Firefox completed-state activation without refetch, and disconnect cleanup. The transport-only socket fixture also passes ASan/UBSan. Source-backed live entry: /docs/examples/streaming-output and /demos/compiler-streaming. Scope: read-only initial rendering, six intrinsic tags without attributes, scalar displayed values,128-byte literal nodes and32 output regions. Streaming UI boundaries, dynamic children, partial activation, global/page wait configuration and production error recovery remain open. No full suite or precision benchmarks. Commands: scripts/build-stream-output.py --verify, tests/stream_transport.py --sanitize, tests/streaming_http.mjs. Contracts: compiler-output-streams.md and native-streaming-transport.md.


## Authorized async core and streaming batch — December 15

B150 verification follow-up: audit every legacy runner for historical results/ output defaults and add a central write guard or equivalent before broad test runs. A current async_signals.mjs invocation overwrote its historical top-level report; default now targets build/ and fresh evidence/recovery notes are retained under build/async-core-batch. Do not manufacture historical bytes or weaken receipt validation.

The project explicitly selected the first two outstanding groups (general async components and streaming/boundaries) and requested multiple workers. This batch delivers reviewable increments below; the larger B004/B005/B006/B007/B010/B020/B026 targets remain partial. Preserve current APIs and source-backed examples, use focused native/Wasm/browser evidence, and defer the full suite, precision timings and broad hardening.

- [x] **B237 — Right-size generated async frames and reduce temporary copies — completed bounded increment under B004/B030.** Derive safe program-specific storage bounds from the lowered graph rather than paying all fixed maxima per job. Preserve task/payload ownership, nested calls, cancellation and schema agreement. Measure actual native/Wasm layout and browser execution; do not increase supported capacity based only on smaller files or successful compilation.
- [x] **B238 — Nested conditional async child lifetimes — completed bounded increment under B007/B010/B006.** Extend the existing canonical Show model to a bounded nested normal path, preserving inactive-ancestor suppression, fresh remount generations, dependency-ready starts, cancellation draining and sibling independence. Use real GSX and focused native/Wasm/browser evidence. This does not imply unrestricted dynamic owner allocation, nested async keyed lists or arbitrary component types.
- [x] **B239 — Streaming integration for static async boundaries — completed bounded increment under B005/B020/B026.** Connect existing Loading/Reveal authoring and semantics to generated typed initial-output producers where dependency-ready. Preserve eager dispatch, one shared render deadline, bounded output, parent-before-child patch placement, request isolation and completed-state activation. Deliver and document the precise tested boundary subset; general dynamic streaming, partial activation and production late-error handling remain separate.


B237–B239 implementation evidence: generated fixed layouts reuse generic canonical task/frame operations; the native two-frame/seven-value Program probe is65,210 bytes versus135,374 legacy (Frame582 versus4,458). Native/Wasm repeated-helper regression plus actual eight-signal Chromium/Firefox refresh/resumption pass. Nested unkeyed Show has five native/Wasm lifecycle cases,12 compiler checks and six browser checks; ancestor-covered DOM publication avoids duplicate child insertion and removal through missing anchors. Selectors remain always-live synchronous inputs; keyed nesting and arbitrary dynamic allocation are rejected. Static streaming Loading and direct Reveal support three orders with eager work, shared deadline, visible pending fallbacks and content-order gating. All three generated Reveal modes execute identically native/Wasm with later-slot-first completions. Actual native HTTP/Chromium/Firefox Loading checks prove early fallback, replacement and final no-refetch activation; original streaming HTTP regression remains passing. Nested streaming boundaries, Errored, collapsed, dynamic output, partial activation and render-policy configuration are still open. Sources/examples/docs are registered; integrated publication receipts are being refreshed. Evidence is under build/async-core-batch; full suite and precision benchmarks remain deferred.

## Requested text-processing and serialization optimizations — December 15

Accepted target policy: [text-processing specification](text-processing.md).
Browser Wasm defaults to compact non-SIMD implementations; functionality stays
available and unused/server-only dependencies should be excluded automatically.
Native acceleration keeps compatible baselines. B245 is the measurement gate
before introducing browser SIMD switches; no flag syntax is selected yet.

Recorded at the project's request; queued, not implementation authorization. Goal: competitive JSON/API and streaming HTML throughput without assuming native compilation alone beats Node/Bun. Prefer ordinary Goose when the implementation is reasonably straightforward. Reuse existing standard-library facilities before adding equivalents; consider a maintained C/C++ library through a narrow C ABI when complexity, correctness or measured benefit warrants it. Keep generic algorithms independent of Gandr component/task types so they can be proposed for upstream Goose's SDK/standard library. Gandr-specific compiler integration remains here. For each item, assess upstream suitability and, where appropriate, append a separate stable-ID upstream issue/PR task with implementation, tests, measurements, licenses/attribution and migration plan; do not silently modify the pinned toolchain or assume upstream acceptance. This request does not authorize sending upstream messages or opening PRs yet.

- [x] **B240 — Fast HTML escaping and bulk output assembly — bounded bulk-span implementation complete December16.** Replace per-byte append paths with scanning for the next escapable character and bulk copying unchanged spans; use existing Goose byte-search primitives where appropriate. Preserve context-specific text/quoted-attribute escaping, literal bytes, output bounds, streaming/backpressure and chunk-boundary correctness; JSON, HTML and script embedding have distinct rules. Retain compile-time/pre-escaped static output and avoid rescanning cached immutable fragments. The current pickup replaces unchanged spans in the existing local compiler/emitted SSR/highlighter/stream renderer helpers while preserving their distinct entity mappings; no SIMD or measured speedup is claimed. Begin with straightforward Goose, then evaluate small-input word scanning and SIMD for longer inputs through B243. Integrate into actual generated SSR/streaming output and applicable shared helpers, not just a microbenchmark. Verify representative Unicode, clean/escape-dense inputs, short/long strings and actual streamed output with focused correctness checks; follow B244 for timings/allocation measurements. Generic scanning/escaping/builder improvements are upstream candidates: create scoped Goose follow-up items after establishing the reusable API and evidence. Coordinate B020/B026 and output runtime integration; a general HTML document parser is outside this work.

- [ ] **B241 — Compiler-generated typed JSON serialization.** Generate serializers from canonical supported record/schema types, with pre-escaped constant field names, direct typed field access, efficient number formatting, bulk output and shared string-escaping routines. Inspect/reuse upstream json/std first; preserve explicit field order, numeric/Unicode semantics, supported-type diagnostics and bounded failures. Apply to real JSON response/persistence/ORM paths where relevant; existing RPC wire formats are not JSON and must not be silently replaced. Define compatibility/versioning for any changed persisted or public format. Keep general JSON writing/escaping kernels usable from ordinary Goose; GSX-specific generation remains in Gandr. Prefer Goose and consider native dependencies only with a clear advantage. Use B244 evidence; create separate upstream Goose follow-up tasks for suitable helpers or general typed-codec support after assessing fit. Coordinate B016/B025/B013/B099.

- [ ] **B242 — Fast JSON parsing and direct typed decoding — low priority, deferred December28.** Retain Goose's existing JSON parser/Reader and shared number-conversion algorithms. No external parser adoption, JSON acceleration benchmark or algorithm port is scheduled. Revisit concrete improvements as scoped Goose stdlib/upstream candidates if a real workload demonstrates need. Earlier simdjson/yyjson/fast_float comparisons remain research references, not the next pickup. Preserve validation, numeric semantics, ownership and bounds if reopened; use existing Reader for direct typed decoding where suitable. Coordinate B016/B025/B243/B244; [decision and retained review](native-server-acceleration.md).

- [ ] **B243 — Portable text scanning acceleration and Wasm SIMD feasibility.** Establish what the pinned native and direct-Wasm backends actually emit for reusable byte classification/search/escape kernels; native simd fn and extern-backed SIMD do not prove browser SIMD emission. Reuse native std::find_any/find_pair where applicable. Prefer Goose loops with useful compiler lowering; reserve explicit native intrinsics or a C-ABI helper for justified gaps. Consider ordinary integer-register word scanning for short inputs before SIMD dispatch, and preserve scalar/baseline paths, bounded loads and identical results. Validate emitted instructions and native CPU feature dispatch rather than inferring acceleration from source syntax. Browser SIMD support requires explicit backend evidence; modules containing SIMD need a compatible engine, so specify separate feature-selected artifacts if supporting engines without it. Measure extra versions, code/build size and browser startup against throughput benefits; avoid requiring threads for SIMD. Create separate upstream Goose and/or pinned Wasm-fork follow-up items for useful compiler/runtime changes after feasibility and ownership of the change are clear. Enables B240–B242; no toolchain upgrade or SIMD implementation is started by this entry.

December28 requested native-library review under B242/B243/B247:
[ranked server acceleration evaluation](native-server-acceleration.md) compares
simdjson/yyjson, simdutf, llhttp/picohttpparser, compression libraries, Ada,
fast_float and Base64 alternatives with the actual pinned Goose implementations.
Reuse Goose's existing SIMD-capable Base64 and byte searches as baselines.
The original lemire/fastbase64 is unmaintained; evaluate simdutf instead if needed.
Both Goose directories were consulted; no replacement is adopted or benchmarked.
Choose an actual JSON/API workload before a native parser experiment; generated
typed RPC is not generally JSON. Preserve native CPU fallback, ownership and
validation, data-only installation, build caching and browser dependency exclusion.
This extends existing optimization items rather than creating a duplicate or
changing B007/B010 implementation scope.

Follow-up: assess narrow Goose algorithm ports alongside native adapters, not
wholesale V8 extraction. Current V8 JSON string scanning uses Highway SIMD and
its numbers use fast_float; pinned Goose already has Eisel–Lemire conversion.
Start with reusable scanning primitives and compare code generation/rounding
before duplicating existing number conversion. Details and source references
are in the same review; no parser rewrite or engine embedding is started.

- [ ] **B244 — Serialization/SSR performance evidence and upstream adoption review.** Build focused, reproducible before/after workloads for B240–B243: small/large JSON records and arrays, typed decoding, clean/escaped/Unicode strings, static/dynamic HTML and actual streamed responses. Measure throughput, latency, allocations/copies or owned-buffer use, peak memory, native/Wasm delivery size and build cost; include scalar baseline and supported accelerated paths. Separate kernel wins from complete HTTP/SSR effects and avoid claiming a Node/Bun comparison from native-vs-JS assumptions. Record exact versions, flags, CPU features, source/artifact hashes and failed attempts; any Node/Bun comparison must use equivalent output/validation and representative API workloads. Schedule precision timings only when the project confirms a quiet machine, and keep this evidence separate from immutable browser framework benchmark scores; do not rerun unrelated frameworks. For each completed optimization, review generic SDK/stdlib fit and create the scoped upstream follow-up items described above, retaining attribution and a Gandr integration/migration plan. Record native and browser conclusions separately. Research references: [V8 JSON stringifier](https://v8.dev/blog/json-stringify), [Bun JSON acceleration](https://bun.sh/blog/bun-v1.3.6), [Bun HTML escaping implementation](https://github.com/oven-sh/bun/blob/main/src/jsc/bindings/escapeHTML.cpp). These motivate investigation, not achieved Gandr results or permission to publish upstream.

- [ ] **B245 — Measure browser SIMD size before adding configuration.** Compare equivalent compact non-SIMD and accelerated browser builds after B243 establishes backend feasibility. Record raw/gzip/Brotli Wasm bytes, included kernels/dependencies, startup/build cost and representative small/large-payload throughput; preserve artifact hashes and equal-output checks. Separate dependency selection/dead-code elimination from SIMD-specific size differences. Default browser builds to compact non-SIMD behavior while preserving used functionality; native servers may use compatible acceleration. Decide from evidence whether a single explicit Goose build-policy opt-in is worthwhile, avoiding per-routine switches or invented configuration syntax beforehand. Revisit the default if evidence warrants it. Coordinate B240–B244 and [accepted specification](text-processing.md); precision timing waits for a user-confirmed quiet machine. Queued, not permission to start benchmarking or implement switches.


## Release-stage optimization review — queued December 15

The project requires these during preparation of the release version, after representative functionality exists. They do not interrupt current feature work or authorize performance runs now. B248–B251 are explicitly deferred to the end of the optimization queue; do not pull them into this audit. Coordinate the [release plan](release-plan.md), B004/B030 and existing performance evidence; use user-confirmed quiet conditions for precision timings.

- [ ] **B246 — Review async frame initialization, temporaries and data copies for release — initial source review complete; measurements and implementation pending.** Continue from completed B237 rather than reopening its delivered right-sized layout slice. Profile generated async functions/owners, rich result handoff and streaming/output buffers for unnecessary zeroing, whole-Program/Frame/record copies, temporary construction, repeated payload/state copies and avoidable scans. Goose data-stack allocation does not make initialization/copying free. Inspect actual generated Goose/C and representative execution before changing code; prefer direct destination construction, reusable correctly owned storage and narrow transfers where proven safe. Preserve frame/payload lifetimes, concurrent calls, cancellation draining, stale generations, coherent publication, bounded storage and native/Wasm schema agreement. Implement justified Gandr lowering/runtime improvements with focused equivalent-behavior and memory-lifetime checks; measure CPU cost, peak/frame storage, copy/initialization traffic where observable, generated size and build cost. Keep broad compiler/backend optimization changes separate and create upstream follow-up items where necessary. B237 remains completed; this is the broader release-stage follow-up, not a claimed remaining measured regression.

- [ ] **B247 — Focused release-stage native backend performance audit.** Audit representative end-to-end native API/SSR/async workloads and their hottest generated-code paths, concentrating on Gandr-owned scheduler/dispatch overhead, temporary/result/output construction, repeated work, buffer operations and copying. Reuse B246 and B240–B244 evidence; prioritize a few justified improvements rather than exhaustive microbenchmark tuning. Record exact current compiler/configuration for reproducibility without starting the deferred debug/release, GCC/Clang, bounds-check or PGO experiments. Separate I/O latency from CPU work, kernel improvements from application throughput, and Gandr issues from upstream Goose/C-toolchain limits. Preserve immutable benchmark history; no unrelated framework reruns or unmeasured speedup claims. Report findings, narrowly scoped fixes and remaining opportunities with focused correctness checks and appropriate before/after evidence. Schedule while building the release version, not as a requirement to optimize everything before feature completion.

## Full-stack comparison project — requested research December 15

**B252 priority clarification:** backend response streaming comes first. Compare
the current Gandr native transport with Go net/http, Rust Tokio/Axum and matching
Node/Bun handlers, then framework-generated streams with Go/Datastar, Leptos and
selected JS renderers. Reuse/adapt the existing streaming harness where suitable.
Keep equal-byte transport tests separate from equivalent-content framework tests;
measure useful-shell/section arrival, readiness-to-delivery overhead, complete
responses, CPU/RSS and concurrency/backpressure. Broad browser application
comparisons follow. See the [focused plan](full-stack-benchmarks.md).

- [ ] **B252 — Reproducible Go/Datastar and full-stack framework comparisons.** The project requires evaluating a separate comparison project for Gandr, Go/Datastar, JavaScript full-stack, Rust full-stack and the Laravel family. [Research and proposed profiles](full-stack-benchmarks.md) identify reusable foundations: Proa Labs SSR/HTTP/streaming suites, hypersig server-backed TodoMVC, TechEmpower backend tests and Laravel's small MySQL API. Existing Datastar browser/app benchmarks were found; no single established suite covering the entire requested matrix was established. Evaluate adapting an existing harness first, then a separate versioned comparison project if needed; keep it outside the core Gandr repo and use pinned Gandr artifacts. Start with equivalent supported behavior and correctness gates, then initial SSR/activation/delivery size, server-confirmed interaction, async fan-out/streaming and concurrency/resource profiles. Separate optimistic feedback from confirmed server updates, INP from completion, rendering from transport/DB costs and microbenchmarks from end-to-end results; test representative network latency and disclose unsupported features. Pin actual stacks, licenses, resource/worker limits, databases, compression/cache policies and source/artifact hashes; preserve failures/raw samples. Research completed; implementation remains queued, no separate repo or timings created. No existing performance claims are adopted as independently verified results. Precision timing needs a user-confirmed quiet machine and no unrelated framework runs; future project ports need an approved reservation. Keep existing js-framework-benchmark scores separate. Coordinate B022/B032/B033/B063/B244/B247; this new research does not bring deferred B248–B251 forward.

## Benchmark adapters, upstream contributions and measured publication — requested December 15

The project requires actual comparison implementations and numbers, preferably contributing Gandr adapters to existing projects and publishing the results on our site. These are queued implementation tasks; no clones, PRs or timings were produced by recording them. Backend response streaming/SSR is a priority for assessing Go-backend competitiveness. Respect B248–B251's deferred priority; benchmark harness release-mode use does not authorize those broader toolchain investigations.

- [ ] **B253 — Backend/SSR/streaming benchmark adapters and measurements — in progress December19; upstream PRs deferred until Gandr is live.** Implement the B252 backend-first plan in separately pinned benchmark checkouts outside the core Gandr repo. Start by evaluating/cloning Proa Labs framework-benchmarks, add a reproducible Gandr adapter and suitable Go/Node/Bun comparators, reuse verified Rust/Leptos adapters, and collect actual HTTP/SSR/streaming performance data. Evaluate TechEmpower profiles as a subsequent backend coverage increment rather than silently assuming one suite measures everything. Follow actual upstream workload/contribution requirements, establish output and streaming parity before timing, record supported Gandr limits, and provide clean build/run instructions without local cache dependencies. Keep transport baselines separate from framework renderers; cover successful throughput, useful-shell and complete-response latency, readiness-to-delivery overhead, CPU/RSS and concurrency/backpressure. Run precision comparisons only after quiet-machine confirmation and approved port reservations; preserve source/artifact hashes, versions, failures and raw samples. Prepare and submit scoped upstream adapter/test PRs, addressing review without assuming acceptance; distinguish local/fork, submitted and merged status. Publish through B255. Coordinate B020/B026/B027/B252/B244/B247; [plan and research](full-stack-benchmarks.md).

- [ ] **B254 — Contribute Gandr to js-framework-benchmark and refresh the canonical comparison.** Reconcile the existing generated collection implementation with current upstream entry, build, keyed-behavior and correctness rules; prepare a portable independently reproducible adapter and submit an upstream PR with supported commands and evidence. Explicitly declare the actual bounded/experimental generated backend; do not imply full language/SSR coverage or replace it with a handwritten benchmark-only application model. Preserve archived scores/artifacts and verify current source provenance. After correctness and build checks, schedule a fresh canonical comparison across the chosen framework roster when the project confirms the machine quiet; this planned full publication run is separate from Gandr-only optimization runs and must not be started by merely recording this task. Capture delivery size and actual runtime/build versions with immutable raw evidence, publish via B255 and track upstream review/merge status without claiming approval. Coordinate B062/B063/B067/B252; [browser benchmark design](framework-benchmark.md).

- [ ] **B255 — Publish verified backend, SSR, streaming and browser comparisons on the website.** Use the actual validated run artifacts from B253/B254 to generate separate benchmark sections/tables with per-workload results, latency distributions/successful throughput where applicable, CPU/memory/delivery sizes, method and raw-data/source links, exact framework/runtime/compiler versions and upstream PR status. Keep transport, SSR rendering, streaming, database/API and browser interaction measurements distinct; do not create a misleading combined winner or mix scores across runs/machines. Include failures, unsupported cases, unfavorable measurements, configured resource/worker limits and load-generator constraints. Preserve existing reference evidence and current browser rank/percent-slower presentation where applicable. Require reproducible complete comparable captures before updating public numbers; goals such as Go-backend parity remain goals until measured. Coordinate B064/B079/B252–B254; [publication direction](full-stack-benchmarks.md).

## Async dependency teaching examples — completed December 15

- [x] **B256 — Explain helper calls, independent progress and async dependency joins — completed bounded teaching slice.** The project requires clear source-backed documentation showing that a synchronous helper around an async argument waits for its resolved value without blocking independent later async let declarations. Add real compilable examples for downstream progress before unrelated siblings, independent arguments, explicit await, ordinary branch reachability and unused owned work. Explain compiler-generated saved computations and event-loop completions without implying arbitrary code reordering, early entry into synchronous helpers, extra worker threads, speculation or implicit request caching. Verify controlled startup/completion order native/Wasm, generate displayed source from actual inputs and publish the relevant guide/example entry. No new async semantics or compiler changes are authorized by this teaching request. Coordinate B004/B087/B208/B211. Completed six standalone canonical GSX files under examples/async_dependencies, a six-file source viewer and expanded /docs/concepts/async-dispatch. All six programs compile/execute identically native/Wasm with controlled completions, including downstream-before-sibling, selected branches and unused-owned failure. Site build executes these checks before publishing;197 routes build successfully. Chromium/Firefox verify all six exact source displays in the guide and working source-file selection in the code-only viewer (four observations). Evidence: build/async-dependencies/report.json and site-checks.json; no full suite or benchmarks. Preview refreshed on5575.

## Three-track modules/application/workflow batch — December 15

The project explicitly authorized one agent per track. B099 remains partial: ordinary Goose helper interop, namespace/target visibility, package resolution and the live generated-message i18n probe are not implemented by the local GSX module slice. B009/B011–B017/B019 and B045/B082/B084/B120 also remain broader partial targets. Implementation and integration checks pass:201 site routes,21 focused native/Wasm commands,15 browser harnesses,35 verified receipts and six new Chromium/Firefox publication observations. Evidence is under build/modules-app-workflow. Full suite and precision benchmarks remain deferred.

- [x] **B257 — Actionable stage-cache miss reasons — bounded B045 increment.** Contributor stage reports identify missing/invalid entries, changed declared inputs/context/output sets, modified/missing outputs and format/key differences instead of a generic cache-miss. Preserve conservative invalidation and input-change rejection. scripts/gandr_build_cache.py, focused tests/build_cache.py and the incremental-build design document define the vocabulary. Actual Goose native/Wasm stage-cache checks pass; direct upstream commands require the repository GOOSE_HOME in this sandbox. This does not claim finer dependency analysis or a new consumer CLI reason API.

- [x] **B258 — Stable codes for common structured compiler errors — bounded B084 increment.** JSON diagnostics add GSX001 unknown component, GSX002 unknown property and GANDR-R001/R002/R003 for getter-call, reactive-let and read-only-write repair sites. Other failures emit code:null; existing fail-fast text and format1 remain compatible. Location/hint behavior and imported source attribution remain intact. tests/diagnostics.py and tests/diagnostic_hints.py pass; Learn/Reference describes the five-site coverage, not full source mapping, automatic fixes or an LSP. No equivalent new explain command was added.

- [x] **B259 — Flat-record server-function arguments — bounded B016/B009 increment.** Public server reads accept shared flat records containing up to eight i64/bool/bounded UTF-8 fields within existing argument/payload/request limits. Generated browser code encodes schema-ordered fields; native dispatch validates them into owned payload storage before executing the server function. Full record shape participates in endpoint identity; existing scalar/string semantics retain their wire contract. Actual canonical Component/Functions/Server files under examples/server_functions/RecordParameters* feed tests/server_record_parameters.py, whose native/Wasm fixture checks generated request encoding, registry selection/decoding, real server task execution, result encoding and caller completion, plus representative malformed boolean/UTF-8 rejection. Artifacts: build/server-record-parameters. Source-only website viewer and server-function guide show these exact inputs. A dedicated live HTTP preview, nested/collection arguments and rich error codecs remain unsupported; no production transport claim.

- [x] **B260 — Relative GSX component/type modules and build invalidation — bounded B099/B045 increment.** Canonical import .shared.card follows Goose's file-relative dotted spelling and loads shared/card.gsx. Dependency-first parsing makes imported records usable by components; transitive diamonds load once and cycles/missing/unsupported imports reject. Manifests retain resolved path/raw-source SHA256 pairs, including CRLF authoring, without emitter-time rereads. tests/gsx_modules.py performs actual native execution and Wasm resumption; 33 content checks preserve the Markdown pipeline. Website page caches validate compiled dependency hashes; tests/module_site_cache.py proves warm reuse, unimported-file exclusion and shared transitive invalidation. Consumer CLI conservatively hashes src; extended tests/starter.py proves a normal imported-file edit rebuilds with an unchanged entry. The initial concurrent compiler-edit attempt correctly rejected changed build inputs; the frozen rerun passes. Reusable User/Card sources and a native preview are published through the example catalog. Ordinary Goose function imports, qualified names, remote/package roots, target-aware visibility and live i18n remain outside this slice; native/extern imports reject rather than entering browser builds.

- [ ] **B261 — Revisit dependency scheduling across function boundaries — deferred design review.** The project proposes recognizing pending async arguments and compiling the portions of a called function that can progress independently, analogous to source components wiring a finer-grained executable graph. Separate partial-argument startup from publishing a returned value before other owned work finishes; neither implies adopting the other. December 16: explicitly async functions are the agreed first investigation scope, with a preference for an additional implementation generated only when actual call sites pass pending values; require a meaningful dependency-overlap benefit rather than adding machinery for its own sake. Avoid unnecessary per-call/readiness-mask clones. Preserve current ordinary fn and structured-completion behavior, effect/branch/await ordering, stable frame storage and error/cancellation lifetimes. Consider opaque Goose/C helpers, separate compilation, callbacks/recursion and build/code-size costs; no new syntax or implementation is authorized. Single-owner graph execution needs no graph mutex, but native worker adapters/external databases may use locks and async interleaving still needs stale-result/consistency rules. Keep current Learn examples paired with matching JS dependency wiring. [Discussion](async-function-boundaries.md); coordinate B004/B003/B007 and Par adoption review.

## Authorized two-hour implementation pass — December 16

The project authorizes continuing highest-priority actionable work for two hours,
09:43:15–11:43:15 UTC, then finishing the final picked item/integration. B261
stays queued: checkout, independent downstream chains and nested helper scenarios
are recorded in async-function-boundaries.md, including no-benefit and authorization
controls. Recording them does not start async parameter-specialization work.
Finish the already-started B099/B229 dependency path before unrelated features.
Use focused checks and source-backed documentation, no full suite or precision
benchmarks; preserve results/. Parallel workers own separate source areas.

- [x] **B262 — Ordinary Goose helper and enum imports — completed bounded B099 increment.** Finish automatic supported-signature discovery, typed enum source/props, i64/bool/text helper calls, checked owned UTF-8 results, native/browser imports and explicit package/dependency manifest metadata. Reject unsupported native/compile-time/transitive capabilities and signatures clearly. Integrate actual native root package imports in site and ordinary consumer CLI; retain conservative portable subset rather than claiming arbitrary pure Goose verification. Prove reusable non-i18n helpers and actual generated messages through native/Wasm and ordinary check/build workflow. Broader module visibility/packages and richer types remain partial.

- [x] **B263 — Live generated-message locale example — completed bounded B229 increment.** Use the real Goose i18n generator and B262 imports to drive typed locale selection and integer-plural updates from GSX. Add source-backed Code/Preview and extension/Learn documentation, actual native/Wasm/browser interaction and no-refetch resumption proof. Keep translations single-source; no duplicate JavaScript message engine. Locale routing/request negotiation and richer i18n remain separate.

- [x] **B264 — Typed checkbox events driving async reads — completed bounded B012 increment.** Reuse event.currentTarget.checked for async-view source updates, checked properties, coherent refresh and owner generations. Add canonical source, native/Wasm toggles, HTTP/browser interaction and Learn coverage. Radio/select/keyed/collection controls remain separate.

December16 publication follow-up under **B001**: the new helper/i18n, callback, nested-record, keyed-checkbox and indexed-draft examples run their actual focused proofs in the site build. Their public per-example receipt fields remain empty and correctly show `not-recorded`; add canonical version-2 profile/test/artifact associations when those profiles are registered. Do not downgrade to version-1 receipts merely to obtain a verified badge or substitute compile-only Wasm evidence for browser interaction.

- [x] **B265 — Executable JavaScript counterparts for dependency lessons — completed under B001/B256.** Replace duplicated JS fences with six canonical source files beside exact GSX counterparts. Verify controlled completions and Promise.all failure-policy differences, and publish exact tested source. No compiler scheduling changes or timing claims.

- [x] **B266 — Source provenance for imported modules — completed under B096.** Extend public per-route Source from compiler dependency paths and raw-byte hashes, including generated-message source. Normalize contained paths, reject private/outside candidates, deduplicate snapshots and validate provenance. Generated files remain visibly generated; no HTML reconstruction.

- [x] **B267 — Compatible scalar development replacement — completed bounded B120 increment.** After explicit successful dev rebuild/backend restart, replace a single-root synchronous component browser module/markup, restoring compatible named i64/bool sources and recomputing derivations. Fresh new-module state plus typed logical transfer; never copy an old image. Dev-only compiler/host metadata and exports. Verify count7 survives formula/markup edits, failed replacement retains old UI, no duplicate events, normal builds exclude dev assets/APIs. Automatic watching, nested/keyed/async/effects/rich migration remain separate; no new app config syntax.

- [x] **B268 — Zero-argument typed component callbacks — completed under B011.** Ordinary Goose fn() signatures and local fn reset() bodies let reusable components request parent-owned actions without dummy arguments. Preserve typed argument callbacks, lexical authority, staged writes and owner lifetime guards. Canonical source/native/Wasm/browser reset proof; no async/general effect callbacks or alternate syntax.

- [x] **B269 — Use bare fragments consistently in documentation and teaching examples — implemented.** The project requests a general authoring pass following implemented B198. Prefer return <> ... </>; when sibling markup needs grouping, without unnecessary surrounding parentheses or a wrapper element introduced only for grouping. Audit canonical example/snippet sources and Learn/Reference text; generated displays must continue reading those same real files. Preserve semantically meaningful HTML/layout/styling wrappers, explicit teaching comparisons and unsupported-profile limits (experimental collections still reject fragments). Check formatter/source fidelity and the affected examples; no mechanical DOM rewrite or broad migration started by recording this request. Continue current batch work first.

- [x] **B270 — Nested record values and whole-member draft replacement — completed under B009/B013.** Allow default synchronous records to contain previously declared bounded record values, with chained member reads and live readonly nested props. Preserve whole-object tracking; allow replacing a nested member through the existing update draft syntax. Use acyclic declaration order, conservative depth/expanded payload bounds and recursive owned-text/bool validation. Nested path writes, references, dynamic/recursive graphs, async/RPC/keyed/collection combinations remain outside the slice unless independently implemented. Add canonical source, actual native/Wasm proof and Source/Preview documentation/browser review. No new authoring syntax or field-tracking claim.

- [x] **B271 — Typed keyed-row checkbox events — completed under B012/B010.** Allow a default-profile keyed row to update its own boolean source through checked events, preserving row identity/local state on reorder and rejecting retired generations after removal. Reuse existing scoped checked-event ABI and keyed reconciliation; no direct mutation of readonly item props. Flat row records only; async/keyed combinations and experimental collections remain separate. Actual native/Wasm and live browser proof, minimal source-backed example and current docs required.

- [x] **B272 — Indexed default-list draft edits — completed under B013.** Reuse the existing bounded List_Record storage for owner-controlled draft[index].field edits on flat records. Evaluate each index once, validate bounds and final record/key validity before committing the local draft, retain queued seeds and keyed row/local identity. No append/remove, nested lists, async drafts or field-tracking claim. Invalid indexes retain the prototype checked-index trap contract; generalized typed recovery remains separate. Add canonical source, native/Wasm execution, live readonly row props and browser review. Shared compiler handoff follows B271 freeze.

- [x] **B273 — Consumer build cache reasons — completed, bounded B045 increment.** The Goose executor records `cache-hit`, `no-cache-marker`, `missing-output`, `inputs-changed` and `output-changed` beside each stage status in build-report.json. Existing content-addressed reuse rules remain authoritative; reasons do not claim line-level dependency explanations. External Goose helper edits verify dependent-stage invalidation. Focused evidence: build/away-dec16/consumer-cache-reasons.log; final relocated installation proof includes the updated executor. Optional human-readable verbose reporting remains a follow-up, not implemented.

- [x] **B274 — Controlled select/radio values in async components — completed bounded B012 increment.** Reuse static option/value authoring and the existing text-event ABI for a writable bounded string source in the async-view profile. A normal defined async function accepts the choice and uses existing i64-only external capabilities. Preserve coherent refresh, validated text payloads, generation guards and no-refetch completed-state resumption. General async form submission, dynamic options, keyed/collection controls and external string adapters remain separate. Require actual native/Wasm and Chromium/Firefox proof with canonical source and Learn/Reference coverage. Actual single-owner native/Wasm and Chromium/Firefox control synchronization and no-refetch activation pass; broader form functionality remains separate.

December16 completed-increment evidence and final publication outcome: `build/away-dec16/report.md`, `receipt-integrity.json`, `async-choice-browser.json`, `async-checkbox-browser.json`, `final-freeze4-report.json`, and `publication-first/`. Final docs/source review passes:216 routes,753 exact source observations,10 new example browser observations,20 full nested-error publication observations,8 persistent-navigation and6 site-structure observations. See the report for current publication PID and logs.

## Authorized three-hour implementation pass — December16 afternoon

The project authorizes backlog work for three more hours,13:00:13–16:00:13UTC, then finishing the final selected item and its verification. Continue useful core/workflow development in parallel, with focused proofs and source-backed documentation; defer full-suite/precision runs and keep results/ immutable. Root holds website publication and shared source ownership. Evidence: build/three-hour-dec16.

- [x] **B275 — Canonical verification associations for the new application examples — implemented under B001.** Register version2 source/test/artifact plans for the recently implemented modules, generated-message GSX, zero-argument callbacks, nested records, keyed checkboxes, indexed drafts and async controls. Reuse the actual native/Wasm and Chromium/Firefox harnesses; require current source/generator/capability/import/tool inputs and exact observed mandatory test sets. Link real receipts into the existing website catalog so public verification status reflects actual evidence. Preserve separate runtime bootstrap versus final docs/Source publication checks. No weaker receipts or compilation-only browser claims; broader documentation associations remain open.

- [x] **B276 — Typed flat-record component callbacks — implemented under B011.** Reuse ordinary `fn(Profile)` signatures and local callback bodies to deliver an existing bounded flat record from a child to its owning component. Preserve exact type identity, owned UTF-8 values, staged writes, readonly input props and callback authority. No new syntax; nested/async/keyed/collection callback combinations remain separate. Add a minimal canonical profile-editor source, actual native/Wasm execution, browser interaction and Learn/Reference coverage. Shared compiler representations change only if needed and coordinated.

- [x] **B277 — Import-precise consumer cache with safe graph discovery — implemented under B045.** Reuse the compiler's validated dependency closure rather than rebuilding for unrelated authored files. Keep full package-root/membership fingerprints and conservative fallback before a valid manifest exists. New imports/removals must stabilize on the first successful rebuild; fresh manifest hashes and independent known-input guards must reject mutation during compilation rather than cache old output under a new source/tool key. Test actual dependency edits, unrelated warm reuse, graph changes and failed/concurrently changed compilation. No watcher or incremental C-function promise.

- [x] **B278 — Goose-owned external filesystem-site builds — implemented under B082/B017.** Reuse the existing Goose filesystem router for static GSX pages, named indexes/pathless groups, shared components, per-page Wasm and native SSR in an external project. Keep build.goose as the authoring configuration; extend only the private selection protocol. Implement orchestration and native hosting in Goose, retain normal Goose/C/libuv consumer prerequisites, and verify relocated output. B288 adds synchronous GSX/Markdown layouts to the initial slice; dynamic segments/RPC/streaming still reject; normal consumer hosting does not expose authored Source HTTP by default. Preserve narrowly configured shared-file provenance and exact generated asset allowlists. Incremental route output preservation is a follow-up if not safely included.

- [x] **B279 — Imported enum component callbacks — implemented under B011/B009.** Extend existing typed callbacks with ordinary qualified Goose enum signatures such as fn(messages::Locale), preserving exact type identity and avoiding integer coercion. Use the actual generated-message enum in a minimal canonical child/parent example and prove native/Wasm/browser updates. No async/keyed/collection callback expansion or new language syntax. Reuse the ordinary enum source/readonly-prop representation and document supported callbacks with current source.

- [x] **B280 — Canonical package paths across compiler invocation forms — implemented under B099.** Imported ordinary Goose package identities must agree for relative/absolute source and output combinations, including standalone compiler invocation. Anchor both coordinates consistently, preserve shared capability/source boundaries and test actual native/Wasm compilation. Exposed while adding the generated-message enum callback; environment-dependent fallback must not silently emit incorrect relative imports.

- [x] **B281 — Static export of synchronous filesystem sites — implemented under B100.** Emit the supported route set as URL/index.html files with matched CSS, bootstrap and page Wasm assets. Reuse the same native document renderer and canonical build.goose project; add `gandr export` without a second routing/config language. Verify exact native HTML and real interactive hydration through a plain static host. Preserve safe output staging, no authored-source exposure and explicit unsupported request-only/RPC/dynamic profiles. Matched GSX/Markdown layouts are supported by B288. Mixed per-route SSR/SSG policy and deployment adapters remain separate.

- [x] **B282 — Whole flat-record effect triggers — implemented under B008.** Extend existing effect(record) syntax to owned bounded flat records, retain semantic whole-record equality and allow reads through the effect parameter. Preserve post-DOM publication and cleanup rules; no nested/async effects, record printing or general helper-record ABI. Add actual native/Wasm dispatch and browser-console proof plus a single-source Learn/Reference example.

- [x] **B283 — Unchanged per-page Wasm reuse for external sites — implemented under B045.** Cache only the browser compilation stage against actual generated model/client, validated dependencies/package membership, tool/stdlib identities and fixed flags. Reuse requires the recorded Wasm hash to match; check pre/post inputs before publishing the marker. GSX checks and native linking remain conservative. Prove warm reuse, a one-page edit leaving the sibling module reused, shared-import invalidation and missing-output rebuilds. No new configuration syntax or claim of full incremental site compilation.

- [x] **B284 — Explicit local example bootstrap before browser publication — implemented under B001.** Add an explicit contributor build mode to render current source without asserting per-example receipt verification, so a fresh runtime preview can produce the browser evidence required by the normal strict build. Keep native documentation output checks enabled and default publication fail-closed. Mark bootstrap manifests explicitly, reject them in final publication checks, and finish by rebuilding in strict mode after matching receipts exist. No stale receipt acceptance or weaker proof requirements.

- [ ] **B285 — Upstream Goose reusable HTML escaping review — queued after B240 evidence.** Assess a small ordinary-Goose SDK/stdlib utility that bulk-copies unchanged spans with explicit HTML text/quoted-attribute contexts, preserving required control/Unicode rules and caller ownership. Use B240 byte-equivalence evidence and later B244 measurements; compare existing Goose utilities before proposing an API. Do not conflate JSON/script contexts, silently normalize different entity spellings, change pinned SDKs or publish an upstream PR without authorization. Track license, tests, implementation fit and Gandr migration separately from compiler-specific emitted code.

- [x] **B286 — Ordinary Goose helper record results — implemented under B099/B009.** Accept imported flat i64/bool struct results through existing qualified Goose types and generate an explicit one-call boundary copy into pointer-free GSX record storage. Preserve module-qualified nominal identity and normalize booleans through the existing model representation. Reuse ordinary readonly props, whole-record derivations and staging. Start with a source-backed scalar-to-record helper and actual native/Wasm/browser updates. Strings/nesting, record parameters, native capabilities and transitive package imports remain outside this slice; no new authoring syntax.

- [x] **B287 — Imported-library diagnostics with source locations and repair guidance — implemented under B084.** Use existing token positions and JSON/human diagnostic channels for supported imported Goose scanner/type restrictions. Identify the actual helper-file line/column, emit stable codes and give supported fixes for unsupported field/signature shapes, record parameters, native/transitive dependencies and namespace mismatches. Keep scope narrow; no AST/source-map rewrite, unimplemented suggested APIs or general purity verification. Verify actual multiline source and both diagnostic formats while preserving ordinary compiler failures.

- [x] **B288 — External Markdown pages and matched layouts — implemented under B098/B200/B278.** Forward the existing compiler's ordered layout contract from Goose-owned external site builds and static export, supporting synchronous GSX Children wrappers and typed static Markdown frontmatter. Validate actual route/shared/layout source snapshots around compilation and browser-module caching rather than relying only on manifest dependency lists. Extend the canonical installed-CLI website sample with nested wrappers, a reactive layout/page route and a typed Markdown page. Preserve current dynamic/RPC/stream/CSS limits; no new template or configuration syntax.

- [x] **B289 — Replay supported button clicks during consumer Wasm loading — implemented under B021.** Opt synchronous native consumer/site state into a bounded temporary click buffer after the generic bridge starts and before Wasm activation. Replay plain connected static-button intents through the existing validated event path in arrival order with normal commits between events, retaining identity and disposing on failure/exit. Forms, text/input events, links, keyed/generation targets and events before host JavaScript loads remain unsupported. No new authoring API, separate application model or classic loader dependency. Prove actual delayed-Wasm Chromium/Firefox behavior; deeper overflow/cross-lifecycle stress stays B150 follow-up.

- [x] **B290 — More executable Goose foundations — implemented under B091/B001.** Add original concise Goose examples for records/enums, compile-time function arguments/trailing blocks and owned text returns, using the pinned native compiler and exact stdout assertions. Reuse actual snippet sources and generated Output components in the Goose guide/catalog, with upstream syntax attribution. No copied display code, unsupported lifetime claims or browser-execution implication for these native programs.

- [x] **B291 — Reuse unchanged filesystem-site native hosts — implemented under B045/B278.** Cache the native linking stage after site generation and host staging, using actual generated route/helper bytes, validated package dependencies, staged native/C/routing files and native toolchain/environment fingerprints. Reuse only matching output bytes, verify inputs again after linking and retain fail-closed marker publication. Keep GSX checks conservative, reuse the existing cache report vocabulary and add no configuration or authoring API. Verify warm reuse and representative source/package/toolchain invalidation without claiming measured build-speed gains.

- [x] **B292 — Automatic rebuild coordination for scalar development replacement — implemented under B120.** Extend the existing opt-in `GANDR_DEV_STATE=1` single-root dev session with a Goose-owned input watcher/coordinator. Run builds separately, keep the current backend and browser state when compilation/linking fails, and restart only after a successful build so the existing typed scalar state transfer can apply. Reuse dependency/cache fingerprints, avoid generated-output rebuild loops and clean up owned child processes on exit. C may provide bounded OS process mechanics; consumers still need no Python/Node. Ordinary dev behavior and current CSS refresh remain unchanged. General HMR, rich/keyed/async/effect state and production backend resource migration remain outside this slice.

## Core async/reactivity and values/composition — current pickup

- [x] **B293 — Flat-record arguments for imported Goose helpers — implemented under B099/B009, December16.** Extended the existing portable-helper bridge to accept its supported one-to-eight-field i64/bool records by exact module-qualified nominal type. Generated adapters construct an owned foreign record value for each argument and reuse the result adapter, including mixed parameters and record-to-record calls with one helper invocation. No new syntax, payload handles, borrowed references or structural type coercion. Keep strings/nesting/native capabilities outside this foreign-record slice. Verified actual native/Wasm calls, exact nominal-type rejection, mixed record/enum/text signatures, one call per changed generation and equal-write suppression. The real example is `/docs/examples/record-arguments` with a Learn player under `/docs/building/modules`; native state resumes and controls update in Chromium/Firefox. The refreshed137-file installed tool bundle also checks/builds this source outside the checkout. Evidence: `build/core-top-two`, `scripts/build-record-arguments.py`, `tests/imported_record.py`, and the current v2 record-arguments receipt.

- [x] **B294 — Multiple owned effect cleanup registrations — implemented under B008, December16.** Generalized the accepted explicit cleanup(value) trailing-block form to multiple ordinary helper locals/registrations per supported effect. Use program-specific storage and Goose-defer reverse registration order, clean the old apply before replacing it, retain resources on equal triggers and dispose each registration once. Preserve post-DOM/untracked apply, SSR exclusion and supported owner/generation rules. No escaping functions, arbitrary captures, async cleanup or new failure-recovery API. The canonical `examples/reactivity/EffectCleanup.gsx` registers two real resources and demonstrates equal-trigger retention. Generated native/Wasm and Chromium/Firefox checks verify reverse cleanup, DOM-before-effect ordering, changed apply and exactly-once disposal. Reference `/docs/reference/effect` and explorer `/docs/examples/effect-cleanup` use that source. Evidence: `build/core-top-two`, `tests/effect_cleanup.mjs`, and the refreshed core-examples receipt; broader dynamic effect ownership remains distinct.

## Installable learner preview — queued

- [ ] **B295 — Source-backed project scaffolding and optional extensions — partial: templates implemented; extension selection in progress under B082/B093/B106.** The project requires a blank getting-started app or other project template copied from a canonical repository file tree, with options selecting the extensions to include. Extend the existing Goose-written `gandr new` scaffold rather than adding a separate generator or install-time application model. Keep complete runnable template projects as authored Goose/GSX/CSS/config sources; package those same files with the installed tool so scaffolding requires neither a repository checkout nor contributor tooling. Prefer copying the tree with minimal project-name substitution over assembling large source strings in the CLI. Keep generated build/cache outputs out of templates. Initial candidates are a minimal blank app and the supported filesystem-site starter; existing full sample apps remain distinct from minimal teaching projects. Define one option model for template and optional UI/i18n/ORM/auth/search selection, with deterministic noninteractive flags suitable for agents; interactive selection may expose the same options later. These are proposed template/option names, not an implemented CLI. Selected extensions add only their supported source/dependency wiring, CSS/tokens, required configuration and setup instructions; unselected packages are not dependencies or browser payload. Preserve Goose-native build.goose configuration and the source/pin distribution direction rather than introducing a competing package/config format. Validate supported extension/profile combinations before generating the project and identify native prerequisites or missing async/server build integration explicitly; do not advertise every optional package as scaffold-ready because its demo works. Do not write credentials into browser source or choose production auth/database behavior silently. Prove the installed-bundle blank/new/check/build/dev loop and one supported extension combination from an external project; use those exact template sources and commands in Getting Started, Learn and sample/source views. Update installer/PATH guidance and beginner instructions so users start their own app rather than build Gandr's website. Broader option-combination stress and release/platform testing remain B150/B082 follow-ups. December16 template increment: tools/scaffolding.goose copies canonical templates/minimal and templates/filesystem-site trees through `gandr new PATH [--template minimal|filesystem-site]`. Both are bundled; unknown selections reject before writing, source copies are exact, and the previous default Counter behavior is retained. Contributor/helper and installed new/check/build/dev checks pass; the filesystem-site also exports static files. See tests/scaffolding.py, tests/templates.py and build/community-adoption. B309 now qualifies the optional UI Button overlay and tutorial integration. Other extension choices remain pending; a filesystem-site profile is not itself an extension package.

- [ ] **B296 — Reusable native Goose interactive prompts — partial: native API and interactive scaffolding implemented; broader widgets pending under B082/B106/B295.** The project requires to choose the right modern JS/TS prompt feature/API reference, implement the useful interface in Goose and check existing Goose libraries first. Recommend Clack as the single primary public interaction/API reference, adapted to ordinary Goose owned values and explicit accepted/cancelled/EOF/I/O outcomes; use Inquirer testing ideas internally without adding a parallel API. First candidate scope: text/password, confirm, single-select and multiselect, defaults/validation and consistent intro/outro/status output. Keep the package independent under packages/prompts, with terminal OS mechanics in a small adapter and no consumer Node/Python or Gandr reactive-runtime dependency. Preserve inline terminal scrollback, cancellation/terminal restoration, Unicode text, plain/accessible output and deterministic I/O/headless testing; reuse the scaffold option model for noninteractive flags. Research found Awesome Goose and Goose Index, plus goose-terminal (styled/progress output, no prompts; ASCII-escaped presentation), goose-tui (POSIX widgets/input/Unicode, alternate-screen session and signal-cleanup limits), goosebox2 (Goose terminal core with POSIX/Windows adapter) and flag parsers. No complete Clack/Inquirer-style questionnaire package was found in the reviewed sources. Pinned goose-terminal and goose-tui sources typecheck with our Goose v2026.5; no runtime/PTY or cross-platform qualification or library adoption is claimed. Qualify reusable components before copying/reimplementing lower layers, retain license attribution and source pins, and prove an initial installed scaffolding question flow before broad widget coverage. See [selection and evidence](cli-prompts.md). The original research left public signatures and the backend unproven. B303 now provides the qualified native/buffered API; B310 connects it to installed scaffolding. Password/multiselect, richer validation and wider terminal/platform behavior remain pending.

## Six-worker implementation batch — authorized December16

The project authorizes six workers on the next actionable increments. Keep parent
items partial, use isolated build outputs and focused proofs, then integrate
examples/Learn/Reference and publication after one coordinated source freeze.
Persistent ToDo storage remains1.0; generic database work remains initial.
No deferred investigations, benchmark timings, Git publication or full-suite
run is started by this batch.

- [x] **B303 — Native Goose prompts: initial questionnaire API — completed under B296/B082.** Separate packages/prompts text/confirm/single-select API, owned typed outcomes, buffered fixtures and native flushed line input. Native EOF/I/O/default/cancellation proofs pass in tests/prompts.py; source-backed docs compile/run with exact output. Reuse review found no compatible existing questionnaire package. Interactive CLI integration, password/multiselect and broader terminal/platform work remain pending.
- [x] **B304 — Typed database update/delete operations — completed under B025/B162.** Schema-generated parameterized primary-key writes with typed compile rejection, Changed/Missing/Failed results and actual SQLite execution. The bounded async worker supports update/delete with copied arguments, cancellation/draining and typed delivery. packages/db/check_mutations.py and check_async.py pass; the actual native mutation example has verified website output. CLI finish blocks intentionally; HTTP owners use nonblocking service/read. Persistence, transactions, migrations and broader ORM remain pending.
- [x] **B305 — Typed server-function enum codecs — completed under B016.** Imported fieldless enum arguments/results participate in async lowering and strict RPC membership checks; endpoint identity includes ordered enum membership. tests/server_enums.py executes actual generated request decoding, native result encoding, browser-task completion and Wasm valid/invalid value paths; membership changes invalidate endpoints. Existing record RPC native/Wasm regression passes. This is bounded enum codec support, not general nested/collection codecs or a new live HTTP preview.
- [x] **B306 — Typed URL search-parameter codecs — completed under B017.** Shared native/Wasm i64/bool/bounded UTF-8 read/update primitives with explicit missing/invalid/duplicate outcomes, preserving unrelated parameters. Reuses pinned goose-url and adopted goose-text. tests/router_query.py passes native/Wasm range and encoding proofs; actual Basic.goose source/output is published. URL-bound signals/history and dynamic routes remain pending.
- [x] **B307 — Transitive ordinary Goose helper imports — completed under B099.** Portable relative helper closures record raw-byte dependencies; reject cycles, missing/absolute imports, alias conflicts, native sidecars and unsupported capabilities throughout the closure. tests/module_transitive.py compiles/runs the checked-in reactive example natively and in Wasm and checks invalidation. General packages/exports and visibility remain partial.
- [x] **B308 — Diagnostic source context and offline repair guides — completed under B084.** Trustworthy Unicode-codepoint excerpts and installed code-specific help resources for five stable repair codes; unknown/invalid-source context stays null. Actual reject/correct guide fences compile/run; focused diagnostics, hints, context, guide and installed-resource proofs pass. Fresh tool bundle ships matching resources; no LSP, multi-error recovery or automatic fix-it claimed.
- [x] **B309 — Optional UI Button scaffold overlay — completed under B295/B086.** Installed gandr new PATH --with=ui defaults to minimal and copies exact canonical Button source, CSS and README. Duplicate/unsupported combinations reject without creating projects. Final relocated bundle new/check/build passes with no consumer Python/Node; Chromium/Firefox callbacks update 0 to 1. Evidence: build/six-worker/ui-final. Full UI and other extension scaffold choices remain pending.

## Interactive scaffold integration — December17

- [x] **B310 — Native questionnaire wired to project creation — completed under B296/B295/B082.** `gandr new --interactive` collects destination/template and the supported minimal UI option, then confirms before copying canonical source files. Explicit PATH/template/with flags fill answers; ordinary commands remain noninteractive. Reuses the qualified prompts package and community argparse with shared copier selection validation. Pipe/default/error/cancellation and stepwise PTY checks pass; a fresh relocated 189-file bundle scaffolds/checks/builds without consumer Python/Node. Evidence: tests/interactive_scaffold.py and build/interactive-scaffold. Password/multiselect and broader terminal/platform work remain pending under B296/B150.

## Release milestone update — December16

The project merges the previous connected-application, developer-preview and
production-beta groups into **Initial git push**. **1.0** remains the next
milestone and now includes the persistent ToDo backend (B022). Keep the
milestone/category/item hierarchy and existing post-launch/investigation
queues. This reorganizes work; it does not authorize a Git push, waive release
criteria or implement deferred ToDo persistence. B295 optional scaffold extension
selection is the concurrent implementation pickup; root maintains its status
when the worker's scope/evidence are settled.

## Community library adoption — current pickup

- [x] **B297 — Adopt community UTF-8 validation — completed under B009/B030/B106.** The project authorizes migration of our generic UTF-8 primitives to pinned community goose-text. Preserve owned text layout, size/tail/control-byte policies, exact compiler source diagnostics and native/browser agreement. Record upstream sources, license and hashes; distribute the dependency with installed tools and keep offline consumer builds free of new tooling requirements. Qualify the real runtime/formatter/compiler paths and source/artifact dependency invalidation before publication. Do not change the string representation or migrate SQLite.

- [x] **B298 — Adopt community CLI flag parsing — completed under B082/B106.** The project authorizes migration to pinned goose-argparse for argument parsing. Keep Gandr commands, Goose build configuration, required-position/dispatch rules and installed new/check/build/dev behavior. Route contributor and installed public command paths through the same Goose parser, preserve coherent help/version/error exits and retain the library's borrowed-result lifetime. Package the reviewed source/license and prove normal and rejected invocation paths without adding Node/Python to consumers. Template/extension switches remain B295 work; no new scaffolding options are implied.

December16 B297/B298 completion: vendored byte-exact Apache-2.0 goose-text
2e0081bd24be3f0e913bd709a642e955c43f61cb and goose-argparse
b1f7cfeeacedbfb934d64ab89036129303f73116, with source/license hashes in
third_party/dependencies.json. Owned text, compiler source validation and the
formatter share the upstream UTF-8 primitives; generated scalar models embed
those same function bodies. Owned storage/tail/display rules and malformed-lead
source diagnostics remain unchanged. Native launchers parse public argv through
Goose/argparse before mechanical shell path setup; NUL-delimited forwarding
preserves spaces/newlines and `--`. The installed bundle carries both sources
and licenses, verifies pins before packaging and fingerprints dependency bytes.
Focused native/Wasm text and async-record agreement, text ASan/UBSan, all31
formatter checks (normal and ASan/UBSan;295-file corpus), doctor and consumer
package/plan tests pass. A relocated bundle with neither Python nor Node on PATH
passes new/check/build/export, warm reuse and dependency-edit invalidation.
Installed dev/controls pass in Chromium and Firefox for minimal, UTF-8 and
filesystem-site apps (six observations). Evidence: build/community-adoption,
including focused-checks.json, installed-checks.json and installed-browser-checks.json.
All149 archived result hashes remain unchanged. No full suite, timings or main
website rebuild; the previous preview remains on5575.

## Post-launch community infrastructure reviews — explicitly deferred

- [ ] **B299 — Reevaluate community HTTP hosting after launch — deferred post-launch under B026/B106.** The project requires a later review of replacing our HTTP-host infrastructure with a community Goose backend such as goose-http. Compare compiler/host compatibility, integration effort, streaming/backpressure, request and task ownership, RPC/auth boundaries, disconnect draining, consumer dependencies and measured application behavior. Preserve Gandr's renderer/application APIs and existing evidence. No HTTP migration or compiler pin change before launch is authorized by this item.

- [ ] **B300 — Reevaluate community Markdown library after launch — deferred post-launch under B098/B106.** The project requires a later comparison with community Markdown libraries such as goose-markdown. Evaluate parser/API fit for shared GSX AST lowering, typed frontmatter, layouts, source diagnostics and executable examples; distinguish replacing generic parsing from discarding framework-specific integration. No current content-parser migration is authorized.

- [ ] **B301 — Development source notifications — partial: Linux adoption implemented December18; broader platform review deferred.** Reuse pinned goose-watch directory sets for native development and the contributor website producer. Use a25ms quiet window without a maximum batching delay, serialize builds and retain content checks, periodic recovery scans and polling fallback. Recursive directory/import discovery, new/deleted paths and last-good publication remain Gandr responsibilities. A documented local patch increases directory-set capacity from256 to1024; propose a configurable bound upstream after qualification. Broader platform/watch-loss hardening stays deferred; process-library migration remains B302. [Contract and evidence](native-project-watch.md).

- [ ] **B302 — Reevaluate build subprocess execution after launch — deferred post-launch under B082/B106.** The project parks community process-library adoption for later. Compare current compiler/build subprocess spawning, output/exit handling, cancellation, process-group cleanup and last-good-artifact behavior with libraries such as goose-process. Its direct-child supervision is not equivalent to our current descendant/process-group retirement contract. This concerns build tools, not the HTTP/async application event loop. Keep current process execution; no migration or upstream publication is triggered by recording this review.

## Long-term toolchain optimization investigations — end of queue


Explicitly deferred by the project December 15, excluded from normal pickup and placed after the release-stage reviews. First assess the owning layer and feasibility; these may primarily be Goose/C-toolchain work and need no Gandr implementation. Recording them does not authorize changing build defaults, compiler pins, safety semantics or package requirements.

- [ ] **B248 — Debug versus production native build configuration — deferred.** Later inspect what the supported Goose debug/release modes actually change, compare equivalent representative builds and document suitable development/distribution configurations. Do not assume --debug means an unoptimized C build, remove memory-safety checks, or attribute measured differences without inspecting flags and semantics. Determine whether any action belongs in Gandr build orchestration or upstream Goose. Coordinate B032/B082; end-of-queue evaluation, not part of B247.

- [ ] **B249 — GCC versus Clang evaluation — deferred.** Later compare supported compilers on equivalent generated native code and representative workloads, including execution, build/link cost, delivery size, portability and applicable native SIMD dispatch. Record flags/versions and baseline CPU compatibility; do not infer a universally faster compiler or change defaults without evidence. Respect the fast-build goal and avoid requiring another compiler from users without a justified decision. Route compiler/code-generation gaps upstream where suitable. Coordinate B032/B243/B248; end-of-queue evaluation, not part of B247.

- [ ] **B250 — Broader bounds-check and loop-optimization investigation — deferred.** Later use Goose bounds-check reports and native compiler optimization diagnostics to assess missed redundant-check elimination, array-view/top caching, inlining and vectorization on actual hot paths. Goose already implements relevant optimizations; establish what is missing and which layer owns it before proposing changes. Preserve memory safety, aliasing rules and numeric semantics; no unsafe annotation, blanket check removal or new Gandr optimizer is implied. Create upstream Goose/toolchain follow-up items only where findings warrant them. Coordinate B030/B243; end-of-queue investigation, separate from the earlier Gandr frame/copy review.

- [ ] **B251 — Optional profile-guided native release optimization — deferred long-term.** Evaluate PGO only after simpler improvements and stable representative workloads. Compare trained and ordinary release artifacts, including execution, build/training cost, size, reproducibility and behavior on inputs unlike training. Keep fast development builds and ordinary portable distribution working; no JIT/runtime profiling dependency or public configuration syntax is selected. Assess supported Goose/C-toolchain hooks and upstream fit before adding Gandr orchestration. Link-time optimization may be evaluated only as an explicitly scoped supporting experiment, not a new default. Coordinate B032/B248/B249; last priority in this investigation group.

December16 afternoon implementation evidence: selected fragment native/Wasm cases; callback/effect native/Wasm and Chromium/Firefox controls; consumer_packages.py and consumer_plan.py; installed relocated check/build/export and unchanged-on-failure proof; modules_paths.py generated native/client Wasm across four coordinate combinations; site_build_wasm_cache.py and site_build_layouts.py; module_diagnostics.py plus diagnostics/module regressions; activation_clicks.mjs (both engines, three deferred clicks with committed reads); exact native Goose stdout under build/three-hour-dec16/docs-goose. HTML byte-corpus and region native/Wasm checks are under build/html-escape and build/three-hour-dec16. Final batch source/receipt/website publication is in progress; checked items record bounded implementations, not completion of their broader parent items. No full-suite or timing run was performed.

B291 focused proof: unchanged native reuse, route invalidation, corrupted-output rebuild, changed C compiler wrapper and failed-link preservation of the previous marker/binary pass in `tests/site_native_cache.py`. General cache stress and fixture port-readiness ownership checks stay B150 follow-ups; the dashboard publication retry exposed and cleaned up a leftover B289 sample listener on5590.

B246 initial December16 source review identifies payload-Store assignment in generated begin_arguments, temporary Object construction and full frame-slot reset as candidates for emitted-C inspection. These are hypotheses, not proven retained copies or measured regressions; no compiler/runtime change was made. Keep owned payload lifetime and stale-task reset guarantees. Details: `build/three-hour-dec16/async-copy-review.md`; emitted-C/optimized-code proof remains the next step.

B150 documentation-harness follow-up: legacy `tests/docs_navigation.mjs` still assumes exactly44 docs routes, treats every docs/explorer route as noninteractive and writes screenshots directly to historical results. Its December16 attempt stopped at the count assertion before any writes. Reconcile it with current manifest/profile classification and build-only evidence paths before a future full-suite run. Maintained `persistent_docs_navigation.mjs` and `site_structure.mjs` passed8 and6 browser observations against the228-route publication.

B292 evidence: fresh external project and installed-bundle Chromium proof each passed11 observations, including six successful/three failed source/helper edits, retained count7 and exact derived results, CSS-only refresh without native restart and one final click. Authoring files are canonical under examples/development-reload and exposed in the code-only Tooling catalog; the proof consumes those same files. Compiler/lib/bridge semantics did not change. Final site publication is pending.


## Standalone repository documentation — December17

- [x] **B311 — Standalone Markdown as canonical documentation and preview source — implemented bounded slice under B001/B088/B098/B104.** All96 current Learn/Reference/extension articles now live under docs/learn, docs/reference and docs/extensions with their own headings, prose, actual code/output and repository-relative links. Optional paired HTML-comment annotations generate existing Code/Preview/Output views. The Goose checker extracts Markdown-owned complete synchronous examples into build/, verifies native/Wasm/output and generates preview routes. Reusable examples keep one real authored source: Goose sync derives their Markdown fences and normal builds reject drift before rendering those exact bytes. Full samples remain real projects. Generic route-tree mounts and generated link mapping preserve existing URLs and actual Markdown/layout Source views. Inventory:124 annotated regions,486 valid repository links; six focused source/sync/mount/inline proofs,28 documentation checks, ASan/UBSan and23 route regressions pass. The integration caught and fixed unnecessary GSX cache invalidation from Markdown link-map changes. Full-site generation passes246 routes; focused Chromium/Firefox publication is the final integration check. Evidence: build/standalone-docs. No full suite, benchmark, MDX, general inline async or comprehensive fragment execution claim. See documentation-testing.md and ../reference/documentation.md.


## Compiler-owned editor tooling — December17

- [ ] **B312 — Language-server mode built into the Gandr compiler — partial: synchronous diagnostics, component completion/hover/definition and thin VS Code client implemented; broader editor analysis remains under B084/B107/B045.** The project requires the compiler-owned model used by Goose. Implement the LSP endpoint in the Goose-written compiler/toolchain, sharing GSX parsing, source/import resolution, types, diagnostics and formatter rules rather than a second semantic implementation in the editor. Keep the VS Code extension a thin protocol client; other editors should use the same native executable. Prefer standard stdio LSP, no consumer Node/Python or separate runtime server dependency; the VS Code host's own client code is distinct from requiring a user-installed Node toolchain. Command spelling remains to be chosen (for example gsxc --lsp exposed through Gandr). Start with lifecycle/unsaved-document diagnostics and safe source/version handling, then supported completion, hover, definitions/references/rename, symbols, formatting and semantic tokens as explicit increments. Reuse upstream Goose LSP for ordinary Goose files where practical and evaluate imported-helper/generated-source mapping without duplicating Goose's type checker. Respect LSP position-encoding negotiation (default UTF-16) versus our compiler's Unicode-codepoint diagnostic columns. Do not build native/Wasm outputs merely to provide every editor check; preserve workspace trust, cancellation/stale-response guards and no implicit package fetch. The B314 native stdio foundation now works; completion/navigation/rename, broader profile context and multi-error recovery remain open. This does not change release gates. B311 standalone documentation is complete. Primary reference: https://github.com/aardappel/goose/blob/master/docs/command_line.md#10-the-language-server; both Goose library directories reviewed, and the listed goose-lsp is a client library, not a replacement language-analysis server.

December17 B312 increment: compiler-owned component-name completion (64 results, explicit truncation), typed prop hover and Go to Definition use parsed source metadata. Local declarations/tags and imported unsaved component buffers resolve exact file URIs and UTF-16 ranges; comments, strings and unsupported contexts do not fabricate targets. Fourteen native framed-protocol checks and five thin editor checks pass. Normal compilation and consumer tooling remain unchanged. Async profile context, incremental document edits, general symbols, references/rename and broader language analysis remain pending. The Learn/Reference editor articles and feature list describe the implemented scope.

December20 B312 completion increment in progress: provide autocomplete for all
of the following, not just the current parsed component-name list:

* HTML tag names, filtered to the prefix being typed.
* Local and imported component tag names, plus supported built-in GSX elements.
* HTML attributes and supported event bindings, appropriate to the current tag.
* Component props derived from the actual declaration and types, including
  imported components and unsaved edits; distinguish required/optional props
  and offer context-appropriate value insertion without inventing defaults.
* Matching closing tags for HTML and components, including nested elements;
  respect void elements, self-closing tags and fragment `<>...</>` syntax.

Suggestions must work during ordinary incomplete edits (for example `<`,
`<Car`, an unfinished opening tag or partially written attribute), rather than
requiring the whole document to parse successfully. Filter by the actual tag,
prefix and already supplied attributes/props; do not suggest duplicates or
treat text inside comments/strings as tag context. Share compiler metadata and
type information through the native LSP, with editor insertion/closing behavior
kept thin and covered by real protocol/editor tests. Preserve unsaved imports,
UTF-16 positions, cancellation and stale-edit handling. Verify against the
installed SDK as well as the source checkout and document supported scope.
These are pending requirements, not newly implemented completions.

## Mixed rendering and compiler-owned LSP — December17

- [x] **B313 — Per-route prerender configuration and mixed delivery — completed under B100.** Goose build selection lists discovered prerender URLs or `*`; unselected routes remain SSR. Reuse existing route models, native renderer, Wasm and atomic output publication. Native serving uses checked generated HTML for selected routes; export emits selected files and a host-neutral routing manifest. Verify direct renderer bypass, real static-page activation, policy changes, legacy whole-site export and installed configuration. Dynamic enumeration, platform adapters and arbitrary public assets remain parent follow-ups. Actual source: examples/routing/prerender/build.goose. Evidence: build/ssg-lsp.

- [x] **B314 — Compiler-owned stdio LSP diagnostics and thin VS Code client — completed bounded foundation under B312.** Reuse the actual synchronous GSX parser, imports and lowerer for unsaved local buffers. Full-document versioning, UTF-16 positions, import overlays, close/clear and shutdown; isolate existing fatal compiler checks through bounded native process mechanics without C/Wasm application builds or build-config execution. Ship the native endpoint and trust-gated editor client; preserve normal CLI diagnostics and formatting. Completion/navigation/rename, broader build-profile context and multi-error recovery stay B312. Actual checked sources: examples/tooling/lsp. Evidence: build/ssg-lsp.

B313/B314 verification: nine native/config/export checks and four real-browser
static-host observations; nine framed native LSP conversations and five thin
editor adapter checks; existing compiler diagnostics/context,23 routing checks,
legacy native/export parity,28 documentation checks,31 formatter checks and
ASan/UBSan documentation/formatter proofs pass. The relocated193-file bundle
runs selected-route build/check/export with native warm reuse and public
`gandr lsp` on a PATH without consumer Python/Node. Native LSP uses only standard
native I/O/process capabilities; it does not emit or C/Wasm-build applications
while checking edits. Source-backed configuration and before/after diagnostic
examples are registered with the documentation checker and teaching catalog.
No full suite, precision benchmarks or production deployment claim. Focused
website publication is verified separately; evidence lives in build/ssg-lsp.


## Versioned source-publication roadmap — December17

- [x] **B315 — Initial source-readiness audit and setup close-out — complete December17.** Reviewed source/ignore boundaries, added NOTICE and a provenance guide, clarified supported Linux-x64 prerequisites and experimental limits, and added an explicit contributor bootstrap path for a checkout without current browser receipts. make build BOOTSTRAP_EXAMPLES=1 prepares a local preview; normal publication builds retain strict evidence guards. Private editor downloads, source-backed documentation and194-file installed tool packaging are qualified. The relocated consumer test scaffolds/checks/builds/exports and runs compiler LSP without consumer Python/Node. Historical benchmark volume remains documented for a later actual snapshot decision; evidence is preserved. The newly requested website/application-boundary cleanup is a separate mandatory pre-push0.1 item B319. No Git initialization, commit, push or external publication is performed. Evidence and known boundaries: source-provenance.md and build/initial-closeout.

December17 roadmap refinement:0.1 includes small close-outs that are already near
completion, initially B088 documentation structure, B091 the guided example-led
introduction and B107 private editor downloads/install guidance, plus B315 source
readiness. Their current status is preserved until actually verified; this is
not permission to call incomplete work complete. If the remaining work expands
into new language/runtime functionality or a fresh design decision, its broader
scope stays in a later milestone. The0.1 snapshot can still include partial
features. An unversioned Proposals section below the milestones includes B261
async-parameter function specialization/body rewriting and other deferred design
options; proposals are not implicitly approved implementations.

December17 further milestone split:0.2 is core language/compiler/LSP/reactivity
and async semantics. Routing, rendering/SSG, HTTP/deployment and developer
workflow move to0.3 Framework and Developer Workflow. Batteries Included /
Extensions becomes0.4; Benchmarks and Optimization becomes0.5. 0.1 close-outs,
1.0 stabilization, unversioned Proposals and Later/research stay unchanged.

- [x] **B316 — First-party Goose/GSX formatting for the initial snapshot — complete December17.** Formatted273 valid authored Goose files and355 GSX files;260 changed. The four malformed syntax fixtures, generated outputs, vendored sources and historical results are excluded. Both final format checks pass.31 formatter preservation/equivalence checks pass, source-linked Markdown fences are synchronized, and native/Wasm builds verify the changed sources. Whitespace-sensitive Reveal/nested-error adapter and server-boundary fixture substitutions now tolerate canonical spacing and reject missing matches. Fourteen compiler CLI checks preserve normalized generated code while independently validating raw-source provenance; reports now stay in build/. Broad test-suite/benchmark execution is not claimed. Evidence: build/initial-closeout/formatting, format-final.json and focused logs. Any later0.1 source edits require the same final format check before Git publication.

December17 public-history decision: the website roadmap and detailed burndown show
pending work only. Completed/cancelled implementation records and evidence remain
in this filesystem backlog; public archive routes and completed-detail endpoints
are retired. Material working language/compiler/extension capabilities belong in
the curated Features page. Documentation, design and visual chores disappear from
the public pending list when done rather than becoming feature claims.

Naming discussion: keep `.gsx` for now. Goose/Gandr with markup is a useful
recognizable convention without requiring an acronym expansion. `.gandr` would
be a broader language-identity decision; the project explicitly requested discussion,
not a rename.

- [ ] **B317 — Discuss public editor marketplace distribution — queued, later review.** Reevaluate VS Code Marketplace/Open VSX publication, publisher identity, signing, update/version policy and cross-platform tool discovery after the private0.1 package. B107 covers the completed private versioned download and installation path. Broader semantic editing is B312; this item is a distribution decision, not authorization to publish an extension or install tools globally.

- [x] **B318 — Folder-aware initial multi-file preview layout — implemented December17.** Shared documentation/example players default to Tree when files span parent directories and List when all files share one directory. A common folder prefix does not force Tree; explicit switching and source selection remain available. One Goose generator supplies inline players and full example/sample views. The source-backed generator check covers119 catalog examples, including nested helper folders versus same-folder server enum files, and preserves both controls. New browser checks cover the actual defaults and selection. No separate virtual-file model or preview application runtime is introduced. Evidence: tests/example_file_defaults.py, tests/example_file_defaults.mjs and build/initial-closeout.

- [x] **B319 — Contain website-specific build and server assembly before the initial Git push — complete December17.** The native website/demo composition and its C sidecar now live in `website/host`; website page/nav/benchmark/sample/editor-download assembly lives in `website/buildtools`, with `website/build.py` building the full application. Root contributor commands remain thin compatible entry points. Generic transport and consumer hosts remain in `packages/server`, without website/demo imports. Build provenance follows the relocated implementations and host sidecars. The complete relocated native/Wasm website build and194-file fresh installed-tool bundle pass; an external filesystem app checks/builds/exports with no consumer Python/Node and no website files. Canonical docs/examples remain explicit tracked inputs. This closes the application boundary, not general server extraction or production hosting. Focused evidence: tests/website_boundary.py, tests/website_boundary_browser.mjs and build/overnight-dec17. No Git publication or historical result updates.

- [x] **B320 — Refactor repository into named core and extension packages — completed bounded source-layout increment, December17.** Named core roots now cover compiler, CLI, runtime, generic server, browser, routing, highlighting and formatting. Optional auth/db/i18n/ui/prompts/search source lives under extensions/. Contributor verification is separate from runtime and website navigation stays website-owned. Existing namespaces, public commands, native/Wasm ABI, generated build/packages paths and current URLs remain stable. Imports, C sidecars, launcher/cache inputs, dependency pins, installed-bundle inventories and exact Source provenance follow real owning files. Both groups use current source import/build pathways; this does not implement a new registry, resolver, manifest or full B110 integrations. Focused compiler/LSP/formatter/module/query/extension/installed-app and combined website proofs qualify the source move; historical evidence/vendor bytes and root Git metadata remain unchanged. Evidence: build/overnight-dec17, package-migration-plan.md and repository-layout.md.

- [x] **B321 — Realign documentation with core and first-party extension packages — completed bounded documentation increment, December17.** One Learn/Reference path now exposes first-party extension sections while retaining package-local sidebars, existing cards and /extensions/* guide URLs. Canonical standalone Markdown, current source links, checked code/output and exact Code/Preview/Source views follow the named core/extension layout. Optional replacement boundaries and current bounded capabilities remain explicit; no unsupported package installer or complete dependency framework is claimed. The database mutation guide is included in package navigation. Package READMEs distinguish core tools from application batteries. Native/browser/source-fidelity and installed-tool qualification accompanies B320; no duplicate implementation or documentation source was introduced.

- [ ] **B322 — Managed isolated contributor workspaces — bounded layered trial qualified, wider tooling open; not a0.1 gate.** December28 supersedes the earlier worktree preference. Two actual agents completed an hour-long real-app trial with engine-backed local attempts/renewal, shared immutable source/cache lowers, source-only proposals and combined native/Wasm/Chromium checks. Canonical integration preserved expected-before hashes; unchanged warm output and frozen-source isolation were observed. All attempts/services closed and SDK files stayed unchanged. Full compiler inputs exceed current limits; full-memory creation/proposal work and agent editing ergonomics remain. Larger closures, indexed/compact proposals and structured source tools are producer priorities, with no worker Git or production acceptance claim. [Trial evidence](layered-workspace-trial.md), [scope](../roadmap/B322.md).

- [x] **B323 — Focus and blur DOM handlers — complete bounded B012 increment, December17.** Static input, textarea, select and button elements in the synchronous default profile support no-argument onFocus/onBlur handlers. Generated events reuse staged writes and ordinary microtask commit/DOM publication. The source example is documented in Learn and Reference with a native-hosted live preview, native focus/touched assertions and Chromium/Firefox Wasm interaction; its source-bound v2 receipt verifies. Typed FocusEvent payloads, async/keyed/collection contexts and general validation APIs remain unsupported. No new keyword or JavaScript component library was introduced.

B323 evidence: native committed focus/touched sequences, real Wasm interaction in Chromium/Firefox, source-bound v2 receipt verification, and native-hosted preview/Source/download smoke all pass. Learn and Reference articles contain the actual checked source plus a live preview. This does not add typed FocusEvent payloads or async/keyed/collection handler support. B319/B312/B323 combined proof is under build/overnight-dec17; full suite and precision benchmarks are deferred.

Initial B320/B321 staging note (superseded by the completed entries): exact flat physical map is recorded in package-migration-plan.md. Isolated compiler/LSP/routing/highlighting/consumer-tool proofs pass after the move, with protected vendor/archive path corrections retained. The separate docs/sidebar proposal is captured and awaits combined source/build/browser validation; neither layout nor docs proposal is promoted yet. The next bounded B312 increment wires the native queries into the thin editor client; valid parsed-source scope remains explicit.

December17 B312 editor increment: the thin VS Code client now forwards component completion/hover/definition to the native compiler, with actual VS Code objects, LSP kind conversion, cancellation and stale-version/disposal guards. Private VSIX0.0.8 packages the client. Six native-backed mocked-provider checks,13 lexical grammar checks and17 formatter-adapter checks pass; the temporary-executable formatter fixture needs the unrestricted test environment. Queries require supported compiler analysis; tolerant editing/incomplete-buffer completion and broader symbols remain pending.

December17 B312 query-failure follow-up: analyzer failures now return protocol-correct empty completion/hover/definition results instead of exposing diagnostic JSON as query results. Diagnostics still publish separately; a repaired buffer restores successful queries. Three focused failure/repair checks,14 native LSP checks and six thin editor checks pass in the canonical checkout. This does not implement tolerant incomplete-buffer analysis. Evidence: tests/lsp_query_failures.py and build/overnight-dec17/canonical-refresh-checks.json.

December17 B006 increment: one static component can now hold independent
conditional async signals. Per-field job retirement preserves a pending sibling;
simultaneous selector changes reject retired tickets and publish coherently.
The existing eight-signal cap, source-only selectors/arguments and boundary
exclusions remain. Actual source: examples/branch_dependencies/Independent.gsx.
Five native/five Wasm assertions, six fixture-browser observations and native
HTTP/Code/Markdown publication pass in Chromium/Firefox. B006 remains partial
for nested/general graphs. Canonical evidence: build/overnight-dec17/core-publication.json.

December17 B100 increment: filesystem-site applications capture optional public/
files into immutable build snapshots for native GET serving and static export.
Known MIME types, binary NUL preservation, reserved-path/size bounds, old-executable
restart after failed rebuild and a clean external installed SDK without consumer
Python/Node are verified. hosting.json adds portable asset metadata as format2;
no-asset exports retain format1. Larger/configurable asset support, dynamic
prerender enumeration and deployment adapters remain parent work. Source/contract:
examples/routing/public-assets and public-assets.md. Canonical evidence:
build/overnight-dec17/core-canonical-checks.json and core-publication.json.

B150 follow-up from public assets: review special/nonregular directory entries,
newline-delimited directory enumeration, all host-reserved protocol roots and
untrusted/generated-artifact resource admission. B045/B100 follow-up: prune
unreferenced immutable asset capture directories and fingerprint only the active
capture when improving cache reuse. These are deferred hardening/cache work,
not additional claims of the bounded prototype or a new implementation pickup.

December17 B009/B013 active increment: nested record draft targets reuse the
existing synchronous update block and bounded record storage. Source-only
five-file compiler proposal is frozen; combined native/Wasm checks pass.
Standalone Learn/Reference source and live native-hosted preview publication
are in progress; this increment is not yet canonical or complete. Whole-record
dependencies remain; indexed nested collection paths and async drafts stay out
of scope. Library review: existing Gandr recursive record validation/owned text
and Goose storage are reused; the Awesome Goose/Goose Index review did not
identify a replacement for this compiler-specific lowering.

December17 B008 active increment: bounded declared nested-record triggers reuse
the current split effect computation/application model and recursive semantic
leaf comparison. Field expressions were already accepted; this work does not
introduce finer property subscriptions. Native and executed-Wasm checks isolate
city-only/equal/integer/bool changes and DOM-before-effect observations; real
browser/site publication is pending combined qualification.

Library/API review for B008/B009/B011 (December17): rechecked
[Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://github.com/safdafang/goose-index). No listed drop-in GSX
reactive record lowering/comparison package was identified. Reuse the existing
compiler AST, bounded record validation/storage and already pinned UTF-8 helper;
no new dependency or native requirement. The index's algebraic-effects entry is
a different language model; its source was inaccessible during this review and
no compatibility/license claim or adoption is made. Rechecked the current
[Solid2 migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md):
retain explicit tracked trigger/untracked apply and the accepted cleanup form;
no on/createResource/produce API is added. This is a bounded Gandr extension,
not full Solid2 effects or store conformance.

B011 follow-up observed during nested-record preview: whitespace-only template
segments between adjacent expressions are currently removed, so
`<p>{city} {active} {visits}</p>` renders adjacent values without separators.
The checked examples use explicit comma separators. Revisit intentional inline
spacing versus indentation-only template whitespace with B059 formatting
preservation; retain a small source/rendering regression when that behavior is
chosen. No global whitespace change is included in the nested-record increments.

December17 B009/B013 nested record draft increment completed: declared nested
string/bool/i64 paths read the current queued draft and stage one whole-record
replacement. B008 nested effect increment completed: recursive semantic equality
compares live UTF-8 and scalar leaves; whole-record and scalar-field effects
suppress equal values, with DOM publication before apply. Actual examples:
examples/records/NestedDraft.gsx and examples/reactivity/NestedRecordEffect.gsx.
Both now have native-hosted live demos, exact Code/Preview and standalone
Learn/Reference source on the current5575 website. Native/client-Wasm and
Chromium/Firefox checks, existing cleanup/scheduling/store regressions and clean
installed external app check/build/export without Python/Node pass. Whole-record
dependencies remain; indexed nested collections, async drafts/effects and full
Solid2 conformance remain pending under the parent items. Evidence:
build/overnight-dec17/nested-publication.json. No full suite or benchmarks run.

December17 B011/B009 active increment: typed component callbacks carrying
declared nested records reuse the existing owned snapshot lowering and parent
write queue. Changed nested text/bool/i64 payloads, unflushed committed-state
bytes, repeated no-op and disposal checks pass on native and actual client Wasm;
nominal mismatch still rejects. Existing flat callbacks pass. Standalone docs
and live catalog/host/browser publication are being qualified in an isolated
view. No escaping callback, async/keyed callback or runtime ABI is added.

December17 B084 active increment: unknown binding reads now reuse the parser's
existing node provenance, including imported GSX source snapshots, rather than
discarding their known token location. Direct/imported/CRLF/non-BMP diagnostics
and native LSP failure/repair checks pass in the isolated worker. Codes, messages,
exit behavior and schema1 stay; location/excerpt are populated where trusted,
and ordinary text gains file/line/column. No new guide/code or fabricated span.
The change is compiler-only; canonical combined rebuild/publication is pending.
Existing Goose/Gandr source machinery is reused after the standing library
review; no third-party compiler analysis or dependency is needed.

December17 B011/B009 nested callback increment completed: static typed
fn(Profile) callbacks now carry declared nested string/bool/i64 value snapshots.
Changed child payloads stage into the parent source without changing committed
reads; flush publishes matching native/client-Wasm bytes, live props follow
subsequent changes, and repeated equal payloads avoid DOM writes. Nominal type
mismatch and disposed events still reject. Source: examples/components/NestedRecordCallback.gsx.
Its Code/Preview and standalone Learn/Reference articles are live on5575; native,
Wasm, both browsers and an installed external app without Python/Node pass.
Async/keyed/escaping callbacks and broader composition remain parent work.

December17 B084 diagnostic increment completed: unknown bindings now retain
actual parsed token file/line/codepoint column/excerpt, including imported
components and CRLF/non-BMP lines. Message/code/exit/schema stay; default text
gains available location. Untrustworthy positions remain explicit and no guide
is invented. Focused diagnostics/context/hints,14 native LSP checks,3 LSP query
failure/repair checks and packaged gsxc proof pass. Evidence for both increments:
build/overnight-dec17/callback-publication.json.255 routes/125 examples;275 Goose
and369 GSX formatting checks pass,149 historical files/7pins unchanged. No full
suite or benchmark run is claimed.

December17 B099/B009 bounded increment completed: ordinary Goose record RESULTS may
contain literal limited u8[..N] text fields (N1..256) with the existing i64/bool
fields. The bridge checks live length before one owned UTF-8 conversion, retains
nominal identity and evaluates the helper once. Native/client-Wasm event/flush
committed-byte parity, no-op/disposal and invalid UTF-8/unsupported-shape guards
pass; conformance Wasm is compile-only in the focused pass. Source/helper and
standalone docs and the live preview pass Chromium/Firefox checks. Installed
scaffold/check/build/export also passes without Python/Node after fixing the
filesystem check root to include compiler-resolved Goose package imports.
Canonical publication is complete on5575 (256routes,126examples). The focused
consumer regression is tests/site_helper_check.py; evidence is
build/overnight-dec17/record-text-publication.json. Formatting passes276Goose/
371GSX files;149 historical evidence files and7 dependency pins are unchanged.
No full suite or precision benchmarks were run.
Rawfixed u8[N] buffers, slices/growable/nested fields and text-bearing record
parameters remain unsupported; no NUL convention or new runtime ABI is added.
A community directory review favors reusing the existing compiler metadata,
Goose limited arrays and pinned owned UTF-8 runtime; no new dependency.


## Pre-push installer and project versions — December 17

- [x] **B324 — Linux one-line installer and project SDK selection — bounded implementation complete, required for0.1.** Package the existing native Linux-x64 SDK as immutable checksum-verified download artifacts. Prove an actual one-line shell installation, side-by-side SDKs, project-local selection, explicit updates with older SDKs retained, normal scaffold/check/build/export and no consumer Python/Node. Keep compiler/runtime/browser bridge/Goose-Wasm pairing inside each SDK. Use local download fixtures before a public release host exists; do not claim remote publication or cross-platform support. Parent distribution work remains B082.

December17 B110/B082 direction for discussion: optional extensions may use an
explicit source ref independently of the selected SDK if that extension supports
the SDK's compiler/runtime/capability contracts. Keep the matched core SDK as one
unit, avoid automatic latest upgrades, version-range solving and duplicate
resolvers, and prefer existing Goose source pins. Exact compatibility metadata
and external-extension workflow are design work, not implemented or authorized
by this note. Reevaluate the existing first-party package pipeline before adding
another mechanism.

B324 focused evidence: tests/sdk_install.py passes23 command checks using a real
HTTP fixture and restricted consumer PATH. It verifies native Goose manager
selection, installed scaffold/check/build/export, separate project pins, explicit
upgrade/rollback, nested-directory and target-project selection, missing pins,
failed-update retention and checksum rejection. The two release fixtures share
the current compiler binaries; no historical release compatibility claim is
made. Sources: packages/cli/sdk_manager.goose, scripts/install.sh,
scripts/package-sdk-downloads.py. A fixed native website download adapter adds
chunked octet-stream delivery for the SDK archive using existing write-ready
events. This is local preview distribution; no public release/upload, global
real-user installation, full package solver or extension updater was performed.
Canonical website endpoint publication is verified separately before handoff.
The broader cross-platform/production distribution work remains B082.

B324 website integration exposed the old256 discovered-page ceiling: moving the
contributor guide, keeping its old URL pointer and adding installation docs takes
the site to258 routes. Raised the existing discovery guard to512; storage was
already a growable list, so this does not change the application/runtime ABI.
Retained failure: build/installer-dec17/canonical-build-attempt1.log. The actual
combined site build verifies discovery beyond the previous ceiling.


- [x] **B325 — Linked API and command references in documentation — implemented December17.** Prose references
  to a documented API/function/component/keyword/CLI command should link to its
  canonical reference section. Use readable inline-code links with a compact
  rounded button/pill appearance, inspired by Loading/Errored/Reveal links in
  [Solid's boundaries guide](https://docs.solidjs.com/concepts/boundaries/).
  Preserve ordinary Markdown links in the standalone repository articles;
  style anchors on the website, with keyboard focus/hover states and clear
  contrast. Add/update the contributor authoring rule and check missing or broken
  API-reference links without inventing links for unimplemented APIs. B088/B104
  follow-up. The contributor registry and normal website build check now enforce
  recognized API/command references across Learn, Reference and extension docs.

- [x] **B326 — Bounded parallel website page compilation — bounded B045 increment complete December17.**
  Website builders accept --jobs 1..16 (default up to4), pre-bootstrap and freeze
  tools, and execute independent GSX/Wasm page jobs with private outputs/logs.
  Coordinator publication preserves route order and source/tool/dependency hashes;
  failure cancels queued work and drains owned active processes without emitting
  a new route manifest/success report. Successful page artifacts remain validated
  cache candidates. tests/website_parallel.py proves real serial/parallel parity,
  reuse, failed publication and cancellation; module_site_cache verifies imported
  edits. A full258-page comparison matched947 artifacts: serial7.17s versus four
  workers2.07s for page work; a subsequent build reused all258 pages. Generic
  consumer project scheduling and internal compiler threads are not implemented.
  Evidence: build/example-includes-dec17; [build contract](incremental-builds.md).

- [x] **B327 — Optimized checked compiler executable build — bounded B045 increment complete December17.**
  scripts/gsxc now selects/fingerprints GCC or Clang and appends C-O2 through a
  cached native wrapper while retaining Goose --debug checks, C symbols and
  matched native-sidecar/runtime build provenance. Application build flags stay
  unchanged; other tool profiles stay unchanged. The current Linux SDK is the
  qualified scope. Bootstrap17 checks and all9 wrapper contracts pass, including
  profile/CC-edit invalidation; optimized diagnostics/context/LSP/module/static
  HTML checks pass. Same-input Learn/effect compiler trials improved74–77% with
  exact outputs. Actual installed SDK23-command scaffold/check/build/export/
  selection/update/rollback proof passes without Python/Node on consumer PATH.
  First tool compilation is longer; the cached/shipped binary amortizes it.
  Full-suite qualification remains separate. Evidence: build/compiler-opt-dec17,
  build/sdk-install-proof/report.json; [build contract](incremental-builds.md).

December17 B045 selected-example includes increment complete: the Goose catalog
emits127 modules that reconstruct its aggregate exactly. Website-only Goose AST
planning resolves page/shared/layout references, Markdown annotations and explicit
source-player metadata, then supplies only selected modules per route. Compiler
language parsing stays canonical; Python only orchestrates. Unselected catalog
modules are absent from page cache inputs; aggregate fidelity and global source
snapshots are still checked. tests/website_example_includes.py and all258 real
GSX/Wasm page compilations pass. Combined clean website build160.31s versus283.67s
after the previous optimization, one observed pair without CPU isolation/quiet
confirmation. Main5575 unchanged; private bundle health/browser checks passed.
See [measurement and limitations](website-build-timing.md). Internal compiler
threading/project-wide batched entry remain profiling/design discussions under
B045, not newly authorized implementation work.


- [x] **B328 — Resident page batches and compiler reuse — bounded implementation complete December18.**
  Profile representative ordinary applications before deciding whether Gandr's
  compiler should use multiple workers internally. Compare existing per-route
  processes with a project-wide compiler invocation that reuses shared parsing,
  incremental module caches, and parallel parsing/checking or independent output
  generation. Preserve per-route browser outputs, dependency invalidation,
  diagnostics, deterministic artifacts and bounded memory. Shared mutable parser/
  AST state currently needs an isolation design; do not assume it is thread-safe.
  Measure cold builds and normal edits separately from website example/proof
  overhead, and distinguish Gandr costs from the separate native Goose/C build.
  Recheck community libraries and upstream Goose capabilities during the review.
  Related B032/B045. This initial evaluation was followed by the bounded
  implementation and qualification recorded below; broader reuse is B340.
  The pinned direct-Wasm goosew already exposes --jobs N|auto (default auto);
  include its existing threads and nested-process scheduling in the review.


December17 B045 website prerequisite coordination bounded increment complete.
A worker used an exact-source-seeded Git worktree without task commits; reviewed
source-only changes were qualified in a combined candidate and accepted. A fresh
per-build session and one14-stage contract registry eliminate duplicate exact
example commands across website/build.py and website/buildtools/site.py. Authored
source, selected toolchain, command/cwd/environment digest and private/public
output hashes govern reuse; failed or changed inputs/outputs do not produce new
success records. Standalone inner builds retain their prerequisites. Proof input
metadata includes the helper. Full candidate and final compatibility builds each
executed all14 stages once;14 Chromium/Firefox observations, focused cache/
coordination/parallel tests and258 reused pages pass. Cold candidate149.75s versus
prior160.31s, one observed comparison; final existing-cache integration118.58s
is not a cold comparison. No full suite, strict publication, benchmark-framework
rerun or main-server promotion. Evidence: build/website-coordination-dec17.
Compiler semantics/consumer build commands remain unchanged. B045 stays partial
for broader build-graph and durable stage-cache work.


December17 B045 persistent website prerequisite-cache bounded increment complete.
The existing14 contracts reuse content-verified results across separate builds
through the existing stage cache. Explicit directory/public outputs, source/
tool/environment/command identities and discovered SQLite headers/libraries
govern reuse; --rebuild-prerequisites forces fresh execution. Thirty real-process
checks, existing native/Wasm cache/coordination/module/parallel tests, a complete
258-page build and14 Chromium/Firefox observations pass. The second standalone
repeat reuses all14 prerequisites and258 pages; first packaged public/browser
assets remain byte-identical. Full build156.31s; standalone repeats47.21/50.94s
are different scopes and do not establish a wall-time improvement. Evidence:
build/website-persistent-dec17. Main5575/results/pins unchanged; no full-suite or
strict all-example receipt publication. B045 remains partial for broader
consumer/compiler dependency tracking and other uncached build stages.


December17 B096/B325 completion: Source navigation follows unique captured imported
components and known generated example aliases to embedded authored snapshots,
including registered multi-file groups. Shared/page anchors and ordinary links
preserve keyboard/no-JavaScript/history navigation; ambiguous or unsupported
dynamic names remain unlinked. Definition lookup and anchors reuse one source
lexer, excluding comments/quoted text. No arbitrary runtime source-file lookup.
Reference links remain ordinary repository Markdown, with code-only pill styling
and registry-derived build validation of recognized mentions and real heading
anchors. Existing documentation code fences are unchanged. Focused native source/
CSS tests and link guard checks pass; integrated website/browser qualification is
tracked in build/source-api-dec17. No full suite or benchmarks.

B098/B150 follow-up observed during B325 integration: Markdown table syntax is
currently rendered as ordinary prose. The public API registry uses supported
lists; evaluate table rendering separately, with standalone/source fidelity,
without expanding this Source/reference-link task.


- [x] **B329 — Extract benchmark machinery before the initial Git push — complete local fork and source separation.**
  Keep upstream benchmark checkouts/forks, adapters, runners, build/driver tooling
  and benchmark-specific dependency setup in a separate local workspace rather
  than committing them to Gandr and removing them later. Gandr retains immutable
  published results, run metadata/checksums and the website presentation/import
  layer. Preserve all historical evidence; inventory core correctness tests and
  website build dependencies before moving source. Normal Gandr builds/tests
  must not silently require the sibling workspace or rebuild upstream frameworks.
  Prefer local clones/branches first, with upstream remotes and later optional
  hosted forks/PRs under B253/B254; GitHub fork metadata is not required locally.
  Local workspace: /home/toby/dev/gandr-benchmarks.
  Coordinate B063/B144/B252–B255 and source-readiness B315. Recorded during
  B096/B325 integration; extraction is complete locally, without publication.


B329 qualification: independent local js-framework-benchmark clone at
/home/toby/dev/gandr-benchmarks/js-framework-benchmark, branch gandr at the same
pinned upstream base, with reviewed driver patch, Gandr GSX/support source,
versioned references and adapted build/run/export tools. No commits/pushes.
Gandr entry builds and upstream keyed checks + one smoke case pass; no CPU
comparison or reference rebuild. Root execution scripts/reference sources moved
out after source/hash backups; original tools retained in fork legacy/. Website
keeps saved results, comparison policy and validation/presentation. Fourteen
publication gates, diagnostics and 74 local-only collection checks pass without
any upstream checkout/server dependency. Historical results remain unchanged.
Integration/source inventories and failures are in build/benchmark-extraction.


- [x] **B330 — Align documentation URLs with navigation labels. Complete.**
  Serve Learn at /learn and Reference at /reference, including child pages,
  generated teaching examples, shared navigation and API links. Keep repository
  Markdown under docs/learn and docs/reference. Preserve old published URLs via
  the website alias layer. Verify sidebar selection, article navigation/history,
  Source and generated players, then rebuild/update the local site. Consulted
  Awesome Goose and Goose Index; reuse the existing routing/mounting and Markdown
  link resolver; no new dependency or generic router feature is needed.

  B330 evidence: complete build passed in143.61s (259 pages rebuilt); all213
  Learn/Reference routes,209 linked destinations,6 legacy aliases and3 Source
  views pass HTTP checks. Six native navigation checks,54 JS syntax checks,
  API registry39 entries,8 persistent navigation and12 Source/API observations
  pass across Chromium/Firefox. No full suite or timing benchmarks. Evidence:
  build/docs-paths. Existing documentation-authoring handoff is validated as
  a handoff to /learn/contributing/documentation rather than a full docs shell.


## Pre-push review and release numbering — December17/18

B081 refinement: remove the versioned Initial-git milestone. The first commit is
an unversioned source-readiness checkpoint. Remaining milestones are0.1 Core
Language,0.2 Framework and Developer Workflow,0.3 Batteries Included / Extensions,
0.4 Benchmarks and Optimization, then1.0 Stabilizing. Existing pending feature
placements and IDs retain their scopes; Proposals and Later/research remain.
This supersedes earlier numbering without rewriting historical completion records.

B315/B316 follow-up: review the effective initial source set, backup and exclude
bulky development-batch artifacts while preserving cited reports and benchmark
checksum closure, remove a stray generated root plan, document real contributor
prerequisites separately from consumer requirements, correct stale package/docs
links and protect historical/vendor byte identity in Git attributes. Existing
SQLite discovery also needs common Linux multiarch/lib64 directories. Source
formatting is rechecked before the snapshot; exact filtered-tree and installed
consumer qualification are the remaining audit steps. No Git staging, commit,
push or hosted release is authorized by this review. Evidence: build/prepush-review.

B311/B315 checkout follow-up: generated-Goose documentation excerpts currently
contain absolute runtime import paths. A fresh checkout's bootstrap now performs
the existing explicit source-link synchronization before validation; strict builds
still reject stale source-linked docs. Revisit portable generated import spelling
in the framework/content milestone so generated documentation does not acquire
checkout-specific text. This is not authorization for a broad codegen redesign.

B315/B316 final review qualification: effective source set2286 files/about10.52MiB,
one PNG and no native executables. Historical outputs/SVG studies ignored; only
compact published benchmark JSON and Wasm-size metadata retained. Full results
archive/checksum verified; originals unchanged. Recovered about8GiB from an
obsolete private duplicate. Source-copy documented build, installer/update/project
SDK proof, native consumer/pins/guides/compiler checks, SQLite multiarch smoke,
16 compact-publication gates,278 Goose/373 GSX formatting and28 browser
observations pass. B081 roadmap renumbering published on5575 with no orphaned
pending items. No full suite, Git staging/commit/push or hosted release. Review:
pre-push-review.md; evidence: build/prepush-review/review-summary.json.


- [x] **B331 — Incremental website development watch — complete, bounded contributor website slice.**
  Add make dev for the documentation application: initial preparation once,
  content-based/debounced watching, dependency-aware page rebuilds, CSS refresh
  and browser reload, keeping the last good version on errors. Reuse the existing
  Goose route compiler/page cache and ordinary generated Native/Wasm page code.
  Avoid rebuilding example verification, SDK downloads and the monolithic native
  host for ordinary page/content edits. Shared/layout changes invalidate their
  dependents; compiler/runtime/example changes can require broader preparation.
  Development page snapshots are opt-in and must not weaken production serving,
  resumption or Source provenance. First slice is website contributor tooling;
  existing scalar consumer watcher and broader HMR remain B120/B292. Reviewed
  Awesome Goose + Goose Index; retain current watcher approach and reuse route/
  dependency mechanisms, with community watcher migration still deferred B301.

  Implemented `make dev`: one coordinator, concurrent dependency-selected page
  compiler jobs, per-page native Goose SSR plus matching hashed Wasm, atomic
  publication, current captured Source, CSS replacement and browser reload.
  Initial/broad preparations retain normal checks; production is unchanged when
  development snapshots are disabled. Failed generation retains the previous
  live generation and retries after another source save. General HMR/consumer
  profiles and community watcher migration remain B120/B292/B301. Focused
  Chromium/Firefox proof passed 12 observations, including retained CSS state,
  one-page refresh, current Source, compiler-error recovery, new and removed
  routes. Single Markdown edit reused 258 pages in roughly 6–7 seconds with no
  native relink; route discovery/catalog changes can invalidate more pages.
  Evidence: build/website-watch/browser-report.json and final-browser.log.
  Contract and contributor commands: [website-watch.md](website-watch.md).

B045 completed website follow-up: the user authorized two parallel increments after
B331: cached parser-based example dependency planning and manifest/provenance-only
route output during website watching. Maintain production dispatcher generation,
current Source bytes, complete invalidation and last-good publication. Timing
baseline:6.24s; final warm Markdown edits3.07s/2.99s (~51% less), cold fill5.45s.
Native cache/import/selectivity and route provenance checks plus12 browser
observations pass. Broader B045 remains partial; see website-watch.md. No authorization for
other B045 work or compiler daemon/threading.

Earlier B045 next discussion (the repeated-hashing increment is now complete;
see its evidence below): reduce repeated stable-input hashes/cache checks, and
share the website's selective per-route GSX scheduling with the native consumer
filesystem-site helper. That helper currently revisits GSX per route while
caching Wasm/native outputs. This is queued design/integration work, not part of
the two completed website increments or a claim of consumer watch parity.

Earlier B045 selected increment (completed below): reduce repeated website file hashes/cache checks,
with per-build digest reuse, fresh publication validation and in-memory SDK
planning fingerprint reuse. Installed app watch is separate: the user explicitly
authorizes starting native normal-project watch after this increment finishes.
B292/B045/B120 next: expose `gandr dev --watch` in the Goose CLI for ordinary
routed/minimal apps, retain last-good app on failure and schedule affected builds.
Do not describe the existing scalar-only GANDR_DEV_STATE flag as general routed
watch. No Python/Node consumer dependency is permitted. This is queued behind
finishing current hashing proof, not cancellation of that active work.

B045 repeated website hashing increment complete: shared per-build digest
reuse, in-memory SDK planning fingerprint, selected tool watching and fresh
source/SDK publication checks. Warm one-page edits3.17s→2.60–2.62s; native and
browser proofs pass (build/website-hashing/summary.json). No consumer dependency
or broader consumer cache behavior changed.

- [x] **B332 — Native project watch mode — complete, supported minimal/filesystem-site slice.**
  Public `gandr dev --watch PROJECT` runs a Goose-owned coordinator with authored/
  known-import content fingerprints, debounced serialized rebuilds, no work when
  idle, per-route native GSX and Wasm reuse, stable unchanged generated files,
  browser reload on successful builds and the previous backend on compilation
  failure. Root app.css refresh preserves DOM/scalar values. Route addition and
  deletion are rediscovered. Installed launchers and workspace SDK selection
  support either option order without Python/Node consumer dependencies. Existing
  opt-in B292 scalar state replacement remains compatible; general HMR, async/
  rich state transfer and native-resource migration remain B120.
  Evidence: tests/native_watch.mjs passes11 installed observations across minimal/
  routed projects in Chromium+Firefox with restricted PATH; tests/site_gsx_cache.py
  passes6 actual compiler/cache checks; tests/native_watch_cli.py passes argument/
  SDK selection checks; existing scalar coordinator passes11 observations. Tool
  bundle integrity and existing per-page Wasm cache checks pass. Reports/logs are
  under build/native-watch. Design: [native-project-watch.md](native-project-watch.md).
  Existing community watch/process reevaluation remains B301/B302, as explicitly
  deferred; this increment reuses the native B292 lifecycle foundations.

B045 native build-process optimization increment — completed and verified
December18; evidence is recorded in the shared-watch/build-housekeeping
completion below. The implemented scope covered: one-pass cache status/
reason checks, skip unused prerender execution, preserve identical staged output,
use actual native inputs rather than bookkeeping, then retain validated stable
planning/tool fingerprints and compiled configuration between watch builds.
Keep fresh final input checks, failure isolation and last-good publication.
Frozen docs baseline: unchanged full-app build1.82s; native watch edit→HTML4.3–4.6s;
compiler/page-renderer-only237–263ms. Evidence build/compiler-watch-timing.
Community watcher/process migrations remain deferred. Native host relink removal
is explicitly deferred under new B333 rather than included in this increment.

- [x] **B333 — Reduce native-server relinking during filesystem-site development. Implemented December18.**
  Normal installed watch builds compile changed GSX closures into native modules,
  retain the HTTP host and atomically publish route/source/asset snapshots after
  fresh checks. New/removed routes and transitive Goose helper edits work; invalid
  builds/modules retain last good publication. Goose-owned build orchestration,
  ABI/schema preflight, copied HTML/head/state and a sixteen-image newest-idle
  LIFO cache preserve independent runtime fault handlers. Production remains
  combined SSR/SSG. Minimal single-root replacement and general HMR remain their
  existing/B120 paths; generic async module ABI is not claimed. Fourteen installed
  Chromium/Firefox observations, six real website/browser Source checks,
 22generation/16slot loader proof and nine production SSR/SSG checks pass.
 259route website edit→HTTP7.095s is a diagnostic, not a controlled rank. Source
  and cold-build/cache-policy follow-ups go to the performance milestone after
  B328. [Implementation and scope](native-route-modules.md). Evidence under
  build/b333-integration. No full suite, reference benchmarks or Git publication.

- [ ] **B334 — Measure application release optimization levels — deferred to0.4 Benchmarks and Optimization.**
  Revisit the accepted initial native application release default of checked
  `-O2` and compare it with checked `-O3`. This is application/server output,
  separate from how upstream Goose or Gandr's compiler/build tools are built.
  Use representative SSR, streaming, data/CPU and interactive applications;
  record runtime throughput/latency, compile/link time, native/Wasm size where
  applicable, and correctness/memory-check evidence. Keep Goose runtime-check
  policy fixed so results measure optimization level rather than removed checks.
  Pin actual Goose/C compiler versions and flags, preserve provenance and noisy
  attempts, and use quiet-machine gates for published performance comparisons.
  Choose the release default from evidence; do not assume higher optimization
  is universally faster. Browser size-oriented optimization remains a separate
  measured target decision. Initial development/release policy is recorded in
  build-integrations.md; implementing mode selection is distinct from this study.

B328 clarification December18: explicitly evaluate one GSX compiler process
handling multiple affected page targets and remaining resident across watch
rebuilds, caching parsed module dependencies between requests. Keep per-page
outputs and targeted invalidation. Start with immutable parsed-module/token
snapshots plus isolated per-compilation lowering state; the current mutable
shared AST/text arena cannot simply be retained/reused across pages. Bound and
invalidate caches on source/compiler/profile changes, preserve diagnostic source
provenance and recover after failed requests. Compare cold/warm/no-op/one-page/
shared-dependency/multi-file batches on representative multi-page projects.
This December18 clarification preceded the completed bounded B328 implementation
recorded below. Broader cache/threading investigations now belong to B340. Downstream Goose/C/Wasm
compiler reuse is a separate interface question; resident Gandr does not imply
those external compilers retain their parsed state.


B045 December18 shared-watch/build-housekeeping increment verified; publication
tracked in work-checkpoint.md. Website source
producer exports build/website-source; the ordinary Goose CLI owns route GSX,
Wasm, native linking and reload. No separate website renderer/capsule compile
loop. Source generation guards, custom host/CSS selection and generated native
inputs preserve checked handoff. Stable stage outputs, single cache-status
checks, tool fingerprint reuse, conservative compiled-config reuse and checked-O2
tools reduce observed unchanged build overhead from1.82s to0.35–0.41s. The source
launcher no longer performs an extra whole-project check before build/dev.
Source-project6checks, shared website watch6checks in Chromium/Firefox,
CLI normalization, per-route GSX cache6checks, bootstrap17checks and wrapper
checks pass. Evidence: build/native-build-optimization. Full suite/precision
benchmark work deferred; B045 overall remains partial. The current common
filesystem builder is sequential; earlier website-only --jobs parallel page
scheduling is not used by this shared path. Revisit its batching under B328.

Follow-up evidence: authored Markdown producer->compiler4checks, pending-generation
rejection with native preservation, installed consumer11observations without
Python/Node, and relocated website bundle10HTTP checks/4191file hashes pass.
Website output consumers now reference build/website-source/build/gandr and its
exact source snapshot;27affected harnesses syntax-checked, full suite deferred.


B032/B045 December18 current pickup: profile the completed shared build/watch
path, using separate ordinary routed-app and frozen website-input fixtures.
Measure cold application outputs/private Goose cache, warm no-ops, one-page edits
and shared dependency edits; capture current phase traces, actual output reuse,
rendered behavior, input/tool hashes and repeated samples. Keep source extraction,
SDK setup and example validation outside compiler-only website measurements.
This authorizes Gandr-only diagnostic measurements, not rebuilding reference
frameworks, a compiler daemon, native reload redesign or published timing ranks.


B032/B045 shared baseline complete December18: isolated installed-SDK12-route app
and259-route compiler-ready website snapshot passed cold/warm/page/shared-input
builds, byte/mtime preservation, real native HTTP checks and three watch edits.
App medians: unchanged0.52s, one-page1.17s, served watch update1.52s. Website:
unchanged1.97s, one-page37.99s, watch41.75s; cold48.56s excludes preparation and
verification. Native Goose/C rebuilding dominates at roughly36s; discovery is
only milliseconds. Four sampled rebuilds separate about4.5s before GCC from
31–32s under its driver. One reduced-Goose-inlining pilot took31.34s and passed
8exact HTTP body comparisons with checks retained; no defaults changed, no
runtime-speed claim. All samples are diagnostics without confirmed quiet/CPU
isolation; no reference-framework runs or results/ writes. See
[shared baseline](website-build-timing.md#shared-native-buildwatch-baseline--december18)
and build/shared-build-profile/20261218-baseline. B032 overall remains partial.
Next proposed B045 increment: deduplicate shared input/dependency hashing across
native cache validation and watch scans, retaining fresh final guards. Do not
start B328/B333/B334 implicitly; native rebuild avoidance remains deferred.

B328 December18 pickup: user explicitly authorizes implementation after B333.
A Linux resident native service, isolated per-job copy-on-write compiler children
and a bounded parsed first-include snapshot are being integrated with normal
filesystem builds/watch. Initial real-request byte-parity/failure/transitive
invalidation proof passes; installed/watch evidence pending. This is sequential
reuse, not shared-AST threading. See [resident-compiler.md](resident-compiler.md).

B328 verified completion December18: ordinary filesystem builds use one native
service per batch; watch retains it through initial and subsequent builds. A
single checked transitive GSX first-include snapshot is reused, with private
copy-on-write compilation children; ordinary Goose-prefix/other-profile jobs
stay uncached.12 real-request parity/recovery checks and15 installed browser/
consumer observations pass, including retained compiler/server PIDs;9 production
SSR/SSG/export checks pass. Real43KB website-shared24target diagnostic:0.289s
resident vs0.383s standalone, byte-identical, no quiet-machine or full-build claim.
No internal parallelism/general parsed-module cache is claimed. Further cache,
memory, deadline and threading research is recorded separately below.

## December18 compiler and website-generator performance follow-ups

Recorded after B333/B328 while the build investigation is fresh. All entries below
are queued for **0.4 Benchmarks and Optimization**, not new implementation work
in the current pickup. Preserve historical results and qualify measurements.

- [ ] **B335 — Reduce repeated build fingerprints and output hashing — 0.4 Benchmarks and Optimization.** Remaining native-build scope; the earlier website per-build digest cache and SDK fingerprint reuse are already complete under B045 (build/website-hashing/summary.json), as are native cache-status/tool-fingerprint housekeeping changes (build/native-build-optimization/summary.json). Reuse immutable per-build file/tool fingerprints and validated directory/dependency snapshots across stage keys. Profile the remaining6–7s real-website hot path: repeated model, ELF, Wasm, Source and output hashing, route discovery and cache checks. Use filesystem notifications/stat tuples only as hints; retain exact source/tool/output validation before publication and unchanged-byte writes. Compare no-op, one-page, shared and multi-page changes; separate producer/GSX/native/Wasm/serialization costs. A new inline teaching example currently changes the globally included snippets/signature and can rebuild otherwise unchanged page libraries; select only referenced snippet modules and distinguish proof-input changes from emitted-code/schema changes without losing provenance. Coordinate B045/B331/B332 rather than creating a second build workflow.

- [ ] **B336 — Derive the exact native host dependency closure — 0.4 Benchmarks and Optimization.** Replace the website source producer’s conservative nativeInputs inventory of all authored Goose/build/C/header files (857 in the inspected snapshot) with checked host import/native dependency provenance. Unrelated compiler/example/helper edits should not relink the stable host. Include .build C sources/libraries, generated package dependencies, startup-cached custom-host asset bytes (not only source suffixes), header/library/toolchain/environment inputs and changed membership. Native restart identity must cover those assets even when the executable bytes are unchanged. Missing or opaque inputs must fail closed or conservatively rebuild; do not silently omit native dependencies. Reuse the normal application builder and B099 provenance.

- [ ] **B337 — Keep captured website Source data outside the stable host code — 0.4 Benchmarks and Optimization.** Evaluate immutable content-addressed example aliases, authored source bytes and Source metadata behind the existing source/info API, so changing an inline example does not recompile the host’s embedded Goose source-map module. Preserve compiler/catalog-derived allowlists, exact bytes, hashes, multi-file groups and no arbitrary runtime discovery. Native files, embedded resources and deployment-adapter bundling are packaging choices; do not require remote asset requests for SSR. Coordinate B096/B098/B319 and ordinary project support.

- [ ] **B338 — Reduce cold native page-library build cost — 0.4 Benchmarks and Optimization.** Measure259 self-contained development page libraries (about191s in the B333 diagnostic) separately from hot edits and the earlier combined native link. Evaluate bounded native build parallelism (B326), batching, object/code reuse and upstream Goose PIC/runtime-context improvements. Self-contained Goose runtimes duplicate compilation and process fault-handler state; do not assume --shared permits one runtime to serve arbitrary generated programs. Preserve ABI/schema checks, LIFO-safe runtime lifecycle and installed consumer constraints. Application C optimization flags are measured under B334, not silently changed here.

- [ ] **B339 — Bound retained development artifacts on disk — 0.4 Benchmarks and Optimization.** Design safe collection of obsolete content-addressed native modules, Wasm versions, source captures and snapshots. The16 loaded-runtime bound does not bound accumulated disk bytes. Retain active/current/previous published images and assets needed by old browser pages or live requests; do not delete pending builds, failure logs, receipts or historical results. Measure storage/admission behavior over long watch sessions, and keep candidate publication atomic. Coordinate B333/B120; this is not permission to delete existing archives.

- [ ] **B340 — Extend resident compiler reuse only where measured — 0.4 Benchmarks and Optimization.** Profile the one-prefix copy-on-write service on representative applications and the full website: cold/warm/no-op/page/shared/multi-file batches, actual private/proportional memory and fork/write amplification. Evaluate bounded multiple-prefix or immutable parsed-module/token caches, ordinary Goose summary/package invalidation and additional includes/layout reuse. Internal parallelism/threading remains research: isolate mutable lowering and respect downstream goosew --jobs plus process scheduling. Preserve standalone byte/diagnostic parity, executable identity, source-generation validation and failure recovery. Qualify private IPC cancellation/deadlines and owner/process cleanup before broader production-tooling claims.

- [ ] **B341 — Evaluate persistent modules for the minimal root profile — 0.4 Benchmarks and Optimization.** Measure whether the existing fast single-root native replacement meaningfully benefits from the B333 page-module host or a common module adapter. Keep one public workflow and canonical authoring; avoid introducing a second project configuration. Preserve minimal-profile state/HMR semantics (B120/B292), failed-build retention and matched browser state/Wasm. Generic async page ABI, live task leases and stream disposal belong to B004/B020; the synchronous ABI2 page module must not be described as supporting them.

B004 December18 synchronous text-helper increment complete: permit defined async signal calls
with nonempty constant-only arguments using the existing one-shot ready/refresh
machinery. Verify early dispatch, unrelated source retention, explicit same-input
refresh and completed no-refetch restoration in native/Wasm; no new authoring
API, resource wrapper or general async-parameter suspension is introduced.

B004 December18 fixed-argument increment complete: defined async signal calls can
use nonempty constant inputs without an artificial tracked source. Existing
owned one-shot readiness, read-only async fields, unrelated source retention,
explicit same-input refresh and completed no-refetch restoration are preserved.
Source examples/async_constants has the real Component/Functions/capability files;
four native/Wasm parity assertions and four Chromium/Firefox observations pass.
The source-backed Learn/Reference/catalog preview begins with a build-time native
snapshot and uses the controlled backend on client refresh; no per-request SSR,
general function-parameter suspension or full B004 completion is claimed. Build
and reports: scripts/build-async-constants.py, tests/async_constants_browser.mjs,
build/async-constants. The historical negative test now checks a wrong typed
constant argument instead of rejecting all fixed inputs. Full suite deferred.

B312 December18 component-outline increment complete: the native compiler now
advertises standard textDocument/documentSymbol and returns flat Function
SymbolInformation for components declared in the open document. Reuses compiler
AST/provenance and definition-location UTF-16 conversion; excludes imported
symbols from local outlines, updates unsaved overlays and returns empty on
failed analysis or close. No editor-side parser, framework output build or
consumer runtime dependency is added. Five real stdio checks pass in
tests/lsp_symbols.py (build/lsp-symbols), with existing query-failure and LSP
regression checks retained. Nested local/record/general Goose/workspace symbols,
async project context, references/rename and semantic tokens remain pending.

B312 editor integration also adds a thin DocumentSymbolProvider mapping to VS Code
SymbolInformation (no parser). Private VSIX0.0.9 is packaged with the runtime
adapter. Seven real-native-backed editor adapter checks pass, alongside14 native
LSP regressions,3 query-failure guards and5 outline checks. Current documentation
and curated editor-navigation feature include component outlines; no automatic
user-editor installation or marketplace publication occurred.

- [x] **B342 — Complete the installed compiler runtime source closure — complete December18.** Installed compiler profiles must receive their generated Goose task/frame/value/component/output dependencies and matching browser task/clock bridges, not only the synchronous text runtime. Validate a relocated SDK outside the checkout with ordinary C tools and no consumer Python/Node, then execute native and Wasm generated async code. Keep the selected bounded profiles and server/browser capability limits explicit; this does not complete normal-app async scaffolding or host integration. Related B004/B020/B082/B324. Found while qualifying B312/B328 in the installed bundle.

B342 completion evidence: the bundle now ships packages/runtime (task/frame/value/
component/output/stream/collection sources) and the matching task-bridge.js and
stream-clock.js. A248file SDK manifest was verified after relocation under/tmp;
the compiler emitted and built a real constant-argument async owner with no
checkout imports and no Python/Node in consumer PATH. Native and Wasm execution
agree, including source update retention. Tests/installed_async_runtime.py +.mjs;
report build/core-dec18/runtime-proof-final/report.json. Normal-app async
scaffolding/hosting remains separate B004/B082 work, not silently completed.

B012 December18 async focus/blur increment in progress: reuse existing no-payload
handlers and owner event staging, including the same component-generation bridge
used by clicks. Keep keyed/collection restrictions and typed event-object limits.
Verify real native/Wasm/browser focus, blur and unrelated pending async work;
add a focused source example and document the qualified scope.

B012/B002 December18 bounded async focus increment complete: no-argument focus/
blur handlers reuse compiler events and generic generation-checked click
dispatch. Keyed/collection and typed focus payload restrictions remain. Tests
found and fixed a general single-owner flush problem: unrelated local writes
could retire pending work or lose a local reversion. A conservative transitive
async-input mask plus desired queued-value comparison preserves the request;
changed dependent inputs retain cancellation/stale-result rejection. Six native/
Wasm checks and four Chromium/Firefox observations pass, including an input
through a memo and later local writes during replacement. Existing refresh
native/Wasm/host and synchronous-focus checks pass. Sources examples/async_focus
reuse async_constants Functions/capability files; Learn/Reference/catalog and
build-time native preview are updated. Evidence build/async-focus. Broader B002/
B012 scheduling/forms remain partial; no general dynamic tracking or typed focus
object API is claimed. Deeper nested/lifecycle hardening stays follow-up work.

B312 December18 document-formatting increment complete: expose the existing verified GSX
formatter via standard textDocument/formatting in the native compiler LSP. Reuse
structural formatting and private worker isolation; return whole-document edits
with exact UTF-16 end positions, without file writes/model builds. Keep VS Code's
one existing CLI-backed formatting provider; other LSP clients can request the
same engine directly. Qualify options, idempotence and failed-request recovery.

Eight actual framed-protocol formatting checks pass in the checkout and through
an installed SDK: exact CLI output, unsaved buffers, UTF-16/CRLF ranges, options,
idempotence, failure/repair and no disk/model writes. Existing14 LSP,3 query
failure,5 outline and7 thin editor checks pass. The compiler-owned protocol
invokes the SDK peer gsxfmt in its isolated native worker; this avoids a duplicate
formatter or compiler-package-root refactor. Only native exec/pipe mechanics are
C. The VS Code adapter retains one formatter provider. Evidence build/lsp-formatting
and build/core-dec18/lsp-formatting-final; broader B312 remains partial.

B335 additional observed follow-up: contributor bootstrap input directories are
conservative: changing LSP C/Goose source also rebuilds gsxfmt even though it does
not import the LSP. Evaluate exact tool source/native dependency manifests before
narrowing these hashes; keep fail-closed tool identity and installed byte parity.

B004 December18 synchronous text-helper increment complete: synchronous defined helpers may
return existing bounded owned text, including literal/parameter/conditional
results and helper composition. Async arguments still wait before invocation;
no transparent suspension inside synchronous functions or async-parameter
specialization (B261) is introduced. Reuse the existing owned text/frame runtime
and exact generated result transfer. Both Goose directories were consulted;
this is compiler type/emission policy, not a new string library. No community
dependency or migration is needed.

B004 text-helper evidence: examples/async_helpers exercises a synchronous text
helper called with a defined async text-producing argument, nested pure helper
composition and a derived text signal. Three native/Wasm checks pass, including
owned result independence and UTF-8 bytes, with three typing/barrier rejections
and four Chromium/Firefox observations. No task/string runtime or browser app
model is duplicated. The source-backed three-file Learn/Reference preview and
Features entry are generated from the real sources; publication on5575 passed exact Wasm/doc bytes and both browsers. The preview starts from a build-time native snapshot; no
per-request asyncSSR or canonical v2 receipt is claimed. General loops/recovery,
synchronous record results and B261 remain pending.

Installed text-helper qualification also passes in a248file SDK relocated under
/tmp, with consumer PATH excluding Python/Node. Native and executed Wasm stdout
match the real example conformance. Evidence build/core-dec18/installed-text-helpers.
The prior missing test-host OS import attempt is retained; no filesystem API or
WASI compatibility is claimed by the explicit unused import stubs.

B004 December18 ordered synchronous helper-local increment complete: allow pure local let
bindings before a synchronous helper's single final return. Reuse the async
profile expression/type checker, keep explicit native local values rather than
substituting expressions repeatedly, retain async argument readiness barriers
and diagnose await/control flow/duplicate locals. Both Goose directory reviews
above apply: this is existing compiler lowering, with no additional library.

Helper-local proof: text fallback/selection locals and nested helper returns pass
three actual native/Wasm conformance checks; the real scalar native probe checks
ordered initializer dependencies and repeated local reads. Five typing/await/
duplicate/barrier diagnostics pass. Explicit generated locals preserve one
initializer evaluation per invocation without expression substitution. Existing
bounded limits remain; general synchronous statement control flow is not added.
Source/fences updated under the existing three-file text-helper example. Four real browser observations and a relocated SDK native/Wasm refresh pass
after this source change. Live5575 exact Wasm, Learn/Reference and both browsers
also pass; evidence build/async-helpers and build/core-dec18/installed-helper-locals.

B012 December18 typed async keyboard increment complete: allow existing
onKeyDown/event.key on static async-view text controls, reuse bounded event_text
and owner scheduling, and emit one generation identity when input/key handlers
share a control. Preserve browser defaults; no key prevention/modifier/IME API
or keyed/collection support is added. Existing typed-event/compiler machinery
is the reuse recommendation after both Goose-directory reviews; no separate
UI runtime or third-party library is required for this lowering change.

Keyboard evidence: three native/Wasm conformance checks and four real Chromium/
Firefox observations pass. Combined input/key handlers produce one identity and
retain an existing input request while an unrelated key changes. Existing
synchronous key tests and async select native/Wasm parity pass. A248file SDK
relocated under/tmp compiles/executes the actual keyboard conformance as native
and Wasm with no consumer Python/Node. Evidence build/async-keyboard and
build/core-dec18/installed-async-keyboard. Learn/Reference/catalog and Features
are updated; live263route publication passed exact Wasm/doc bytes and both browsers. General typed events,
modifiers/prevention/IME, keyed/collection handling and full B012 remain pending.

B246 follow-up while compiler work is fresh: profile owned256-byte text values
passed/returned through synchronous helper locals, nested helpers and generated
async result transfer. Check optimized generated C for retained copies/temporary
zeroing and the per-program payload copy after a pure helper. Keep pointer-free
ownership/readiness; do not introduce borrowed values across a task boundary.

B082 local download follow-up: the current website-owned SDK download handler
serves one generated current-version archive/checksum allowlist. Older installed
project-pinned SDKs remain usable, but older remote URLs are not served by this
local handler after its active version changes, even if archive bytes remain on
disk. Public hosting/version retention and multi-version download manifests must
be qualified before advertising remotely reinstallable historical releases.
B336 watch metadata follow-up: the owned native watcher should publish its
current observed server PID/SHA/revision automatically after replacement; manual
server.json snapshots can become stale and must not authorize killing a PID.

B012 December18 async form-submit increment complete: support existing no-argument
onSubmit handlers and native required validation in static async components,
keeping the async serialization/owner profile and ordinary scoped event dispatch.
An explicit submitted source starts the async read; typing alone need not fetch.
No form serialization, domain validation, server mutation API or new syntax is
introduced. Reuse existing form/event/property bridges after the Goose-directory
review; do not add a separate browser form-state library/application model.

Async form evidence: three native/Wasm conformance checks, four real Chromium/
Firefox observations, and the existing synchronous forms native/Wasm checks
pass. Empty required input blocks native submit; editing doesn't fetch; button
and Enter each submit once without navigation. A relocated248file SDK compiles
and executes the exact authored conformance under native and Wasm without
consumer Python/Node. The live264route website passed exact Wasm, source-backed
Learn/Reference pages and both browsers. Evidence build/async-submit and
build/core-dec18/installed-async-submit. No form serialization, files, domain/
server validation, reset synchronization or mutation API is added; B012 stays
partial. The submit adapter reuses normal component-event dispatch.

B331/B045 follow-up from current watch review: website/generate.py advances its
observed snapshot after a failed refresh. A later unrelated edit therefore no
longer includes the rejected broad package/example change in refresh(changed).
Keep a separate last-successfully-published baseline or sticky preparation debt;
clear broad-input debt only after an explicit validated preparation boundary,
not an unrelated Markdown edit. Evaluate a source-generation preparation marker
with before/after source checks so complete prerequisite builds can intentionally
unblock a running producer. Preserve retry suppression, source-generation
transaction checks and last-good serving. This is queued workflow/freshness
work, not a claim of a reproduced corrupted publication; this batch explicitly
built/verified demo assets before export and checked live exact bytes.

B004 December18 synchronous helper branching increment complete: if/else,
branch-local pure let bindings and typed returns on every path. Reuse the shared
expression/type/cycle checker, keep copied lexical scopes and separate lowered
statement nodes, and emit ordinary native Goose control flow. Async argument
barriers remain before the call. No loops, mutation, effects or synchronous-body
suspension is added. Existing Goose-directory compiler/runtime reuse assessment
applies; this adds no dependency or alternate execution runtime.

Helper-branch proof: three actual native/Wasm text/owned-state checks, four real
Chromium/Firefox observations, native scalar early/fallthrough returns, eight
argument/type/scope/return/await diagnostics and six existing call-cycle/DAG
checks pass. Authored AST nodes remain unchanged; lowered statement nodes carry
the checked expressions and private lexical scopes. The existing text-helper
example/fences are synchronized; installed SDK and live publication refresh pass. Broader B004 remains partial.

Helper-branch installed/live qualification passed:248file SDK relocated under/tmp,
actual example native/Wasm stdout, both browsers/live exact Wasm/docs, and the
local one-line installer followed by pinned scaffold/check/build/export. Latest
local SDK0.1.0-dev.1567478b54b5; evidence build/core-dec18/download-branches.json.

B084 December18 async source-location increment complete: use trusted async AST expression,
argument and return positions for errors, rather than always the function header.
Reuse existing source snapshots/codepoint columns/excerpt JSON; retain honest
fallbacks for missing paths/graph checks and existing default-profile source attribution and null fallbacks. Verify Unicode and multi-file functions/capability inputs. No new
parser, diagnostics schema, error codes or native application build is needed.
Both directory reviews above favor the compiler's own AST/provenance over an
external language-analysis implementation.

B084 location evidence: seven actual CLI rejection/repair cases pass, with UTF-8
non-BMP prefixes and originating function-file excerpts. Parser expressions now
retain real token positions before diagnostics consume them. Existing default
diagnostics/context/hints,14 LSP,5 outlines,8 formatting,8 helper negatives/native
branch cases and6 cycle/DAG checks pass. The source-backed invalid/correct pair
and compiler Reference section are added; website preparation runs its focused
proof. No application C/Wasm build is required to report the error. Installed SDK and live code-only publication refresh pass. Broader B084/LSP
context/recovery remain partial.

B084 publication: seven cases pass against the packaged native compiler; the
relocated SDK still executes actual helper native/Wasm conformance, eight LSP
formatting checks and twelve resident-service parity/recovery requests pass.
The native website serves the exact two invalid/correct files with working file
selection and no preview claim (four Chromium/Firefox observations). SDK download
hashes and literal installer ->pinned scaffold/check/build/export pass. Evidence
build/async-diagnostic-locations, build/core-dec18/installed-diagnostic-locations,
installed-diagnostic-runtime, resident-diag and download-diagnostics.json.
A public test-file relative link failed the first website build; it was replaced
with the actual checked example URL. Last-good serving was retained and final
publication passed. Latest local SDK0.1.0-dev.99e70c7c8aaf; no public release.

B084 December18 named type/arity diagnostics increment complete: retain existing diagnostic
message prefixes while naming the called function, public argument number,
expected/actual author-facing types and expected/actual arity. Return mismatches
also name the function and its types. Keep record names authored (not generated
Record_ identifiers), source locations/schema/codes and private-context argument
rules unchanged. Reuse the same typed AST/source snapshots; no new analysis
library or auto-repair syntax.

Named diagnostic proof: nine actual CLI cases pass in checkout and packaged SDK,
including expected bool/actual i64, return types, authored nominal record names
and function arity. No application native/Wasm compilation is required to
produce the error; no new protocol/error code is introduced. Reference prose
and the existing checked example explain the repair. SDK publication refresh
is pending; source-readiness footprint audit also found only the existing682KB
logo PNG above512KiB among2387Git candidates, with generated outputs ignored.
Evidence build/async-diagnostic-locations/type-details.log,
build/core-dec18/installed-type-details and source-footprint.json.

B301 December18 authorized implementation: reuse pinned Apache-2.0 goose-watch
WatchSet with explicit recursive/dependency directories,25ms quiet window and
no maximum batching delay. Serialize builds; retain last-good publication and
queue edits during a build. Native coordinator handles events directly; website
producer shares the same native notification capability via an owned pipe.
Periodic recovery/content checks and polling fallback remain. One documented
capacity-only vendor patch raises256 to1024directories; record a future upstream
configurable-capacity contribution, without external publication authorization.
B302 process migration stays deferred. See native-project-watch.md for scope.

B018 December18 discussion: evaluate a single Wasm bundle containing a group of
related routes before dynamic shared-Wasm linking. Compare per-page, route-group
and whole-app initial download, actual cross-page cache reuse, compressed total
bytes, instantiation/memory and build/invalidation cost. Keep page state/schema
and host capabilities distinct; unrelated pages must not require all app code.
This is discussion/measurement scope, not authorization to implement grouping.
B337 remains queued: static HTML literals and captured Source data are currently
embedded in generated server Goose/native constants; local or adapter-bundled
immutable resources need not imply remote requests during SSR.

B018/B114 December18 discussion follow-up: separate multi-route static linking
into one Wasm module from deferred shared-runtime dynamic linking. Current Goose
Wasm modules do not expose a coordinated data-stack/runtime memory ABI; this is
a toolchain constraint, not a universal Wasm prohibition. For route grouping,
reuse compiler dependency provenance to compare post-pruning overlap, actual
compressed union size, navigation locality, instantiation cost and cache/change
frequency. Avoid automatically grouping every page through a common runtime.
References: [Chrome/Next.js/Gatsby granular chunking study](https://web.dev/articles/granular-chunking-nextjs),
[Webpack splitting constraints](https://webpack.js.org/plugins/split-chunks-plugin/),
[Rollup minimum-chunk merging](https://rollupjs.org/configuration-options/#output-experimentalminchunksize).
These JavaScript results guide a Wasm experiment, not a claim of equal behavior.

Precompression should first compare cached whole-response gzip/br variants and
compressed embedded storage versus direct HTTP passthrough. Fragment composition
is distinct: gzip permits complete concatenated members; nonfinal DEFLATE blocks
need controlled state/alignment/finalization; Brotli RFC7932 sections11.2–11.3
describe specially encoded byte-aligned self-contained parts, not concatenation
of arbitrary complete .br files. Padding HTML with spaces does not repair a
compressed stream, and whitespace can change text/pre/textarea rendering.
Require exact decoded bytes and actual browser/proxy tests, and measure size
loss from dictionary resets/member overhead. Keep existing B114/B337 scope.
Both Goose directories were consulted; kaitk/goose-compress exposes an encoder/
write/flush/finish API with native C helpers, gzip/zlib/raw/zstd but no Brotli
encoder or decoder. Its stated per-encoder fixed storage is about470KB, so
review memory/admission and pinned compiler compatibility before adoption.
Reuse/adapt an established encoder if suitable; do not design a compression
codec here. This is a research candidate, not a dependency migration.

B018/B019/B021/B035 December18 clarification: current supported state resumption
preserves server DOM and avoids replaying initial render/data-fetch work, but
the default route loader fetches/instantiates Wasm eagerly. Qwik-style deferred
code download and independent island activation were deliberately deferred.
Fine-grained signal updates are independent from code-delivery boundaries.
Evaluate whole-page intent activation before island/shared-library machinery,
including keyboard/touch/form intent capture and first-action latency; this is
recorded direction, not implementation authorization from a clarification.
See browser-wasm-delivery.md for current behavior and upstream references.

B045/B020 December18 static-subtree requirement: propagate compile-time static
children through static parent components and serialize the maximal safe
subtree once, appending its bytes rather than walking an object graph. Existing
default literal coalescing already spans nested component boundaries; actual
three-level probe emits the entire HTML in one append and passes native output
(build/static-subtree-review/report.json). The separate streaming profile still
creates per-element regions; coalescing those into bounded trusted static
fragments is pending optimization, preserving escaping, dynamic/async slots,
ordering and backpressure. Runtime input-dependent caching is B034/B114, not
this compile-time optimization. No streaming renderer change made by this review.

B114 December18 clarification — embedded precompressed static segments: the
requested compiler optimization is to serialize proven static HTML runs at build
time, compress them then and store the compressed bytes as constants in the
server executable. Prefer direct transmission of those stored bytes under a
compatible negotiated Content-Encoding, not decompressing and recompressing
every response. This is independent of external resource placement (B337) and
runtime output caching keyed by inputs (B034/B114). Current literal coalescing
is implemented; compressed embedded constants are not.

Evaluate an encoded-fragment writer that composes precompressed static pieces
with runtime-encoded dynamic values, slot IDs, placeholders and later async
patches in one valid decoded HTML order. Streamed holes are real placeholder
markup, not gaps in the compressed byte stream; later patches are additional
encoded body bytes. Never mix raw HTML between compressed segments under a
single gzip/br Content-Encoding or confuse HTTP chunks with codec boundaries.
Keep packet/backpressure bounds and early-flush behavior, exact decoded bytes,
and browser/proxy correctness. Decide identity-client handling: keep raw variants
or decode cached compressed bytes; account for encoder/decoder footprint and
CPU, gzip/br variant storage, binary size and lost cross-fragment compression.
Use existing encoder libraries for feasibility; do not implement a new codec.
This remains research, not authorization to implement compression now.

- [ ] **B343 — Review upstream issues and retire local workarounds — U001 contribution in progress; broader review remains later.** Maintain the contributor ledger [upstream issues and adaptations](upstream-followups.md) with exact dependency owner/version/platform, small reproduction, expected/observed behavior, evidence, local patch, proposed upstream fix and removal gate. Distinguish native Goose from Goose-to-Wasm and community packages, intentional limits from defects, and experimental probes from shipped fixes. Initial entries cover retained unused stdlib tables in direct Wasm, goose-watch directory capacity and native runtime/fault-handler composition constraints. Review at release/optimization milestones, prepare minimal handoffs or patches, and remove compensations after qualifying upstream releases. External submission is not authorized by recording the item. Keep framework-specific features and replaceable extension packages separate from dependency workarounds.

- [ ] **B344 — Evaluate source-built patched upstream toolchains — deferred later, conditional on actual dependency pain.** If fixes are blocking or workarounds accumulate, evaluate pinned native Goose/Goose-to-Wasm source checkouts plus a small versioned patch series, locally built and qualified before SDK distribution. Record source commits, ordered patch hashes/licenses/origins, bootstrap/build flags/dependencies, output identities, affected regressions and rollback; fail on patch drift. Keep separate queues for each compiler and retire patches as upstream releases adopt them. Build tooling belongs in the contributor/Pixi environment; app developers should continue receiving qualified matched binaries without new source-build prerequisites. Preserve SDK/workspace pins and installed consumer behavior. Prefer upstreamable changes over a permanent broad fork. No current binary-download flow change, upstream compiler rebuild, publication or broad patch implementation is authorized now. See [ledger and direction](upstream-followups.md).

B029 December18 baseline evidence: pinned direct-Wasm compiler -O2 yields16915B
for a forced empty GSX client,21156B for a minimal counter and97999B for the
current constant-argument async example. All13Goose/Gandr +6localGo modules
execute successfully. Empty/static pages ordinarily omit Wasm. A11136B exact
stdlib float parsing table remains even after an unused std import; removing
only unused std imports in private empty-client copies yields5017B. This is
confirmed dead-data retention, not intrinsic runtime/GC cost or a production
fix. Track pure-constant reachability with B343/U001 before altering toolchains;
preserve side-effecting initializers and float parser behavior. Raw/gzip/Brotli,
section/data hashes, JS closure and localGo1.22.2 comparisons are recorded under
build/client-baseline-dec18. Research/compression references are in the linked
measurement and B114 design notes. No full suite or timing matrix rerun.

B114 research references now collected in [embedded compressed segment precedents](precompressed-static-segments.md): Rust precompressed assets embedded in executable constants (rust-embed-for-web, memory-serve, include_compressed), and Varnish ESI's actual compressed-fragment delivery/source. Laravel Blade caches PHP templates; inspected Leptos/Askama/Maud rendering documentation does not establish the exact compiler optimization. Reuse these architectural precedents, without adding a Rust/proxy dependency or claiming novelty. No compression implementation or external contribution performed.

B029/B343 baseline and native audit are summarized in [client Wasm baseline](client-wasm-baseline.md). Current upstream docs explicitly describe Goose's own reachable-specialization pruning and constant/branch folding before C emission; its C compiler also optimizes afterward. Pinned native audit confirms an unused function absent from generated C and the full float table absent from the optimized executable despite its static declaration in C. Keep the observed direct-Wasm dead-data issue distinct from the native backend. Nineteen actual Wasm executions pass; no production compiler or toolchain patch applied.

B343/U001 classification December18: track retained unreachable pure stdlib
constants as a **likely compiler defect**, not merely a potential optimization.
Retention is reproduced in the pinned Goose-to-Wasm direct backend; native
Goose's optimized C-backed executable does not retain the complete table in
the same test. Upstream confirmation/fix remains pending. No external issue/PR
submitted; preserve precise ownership and the existing reproduction/evidence.

December18 B226/B120 CSS hot-swap correction: moving an already-loaded link
with replaceWith retriggered its load handler repeatedly in Chromium, causing
continuous requests and unstyled frames. The replacement now loads beside the
old link, clears its handlers, then removes only the old link. Stylesheet order
and live DOM/state are preserved. Focused `node tests/dev_css_swap.mjs` verifies
three revisions in Chromium and Firefox: exactly three requests, one stylesheet
and zero unstyled animation frames. Evidence: build/css-flicker/report.json;
tested script published to the existing dev host asset without relinking it.

December18 B343/U001 qualification after the authorized toolchain upgrade:
native Goose v2026.6 (runtime7dae532b125a) and Goose-to-Wasm v2026.6-10 replace
the active v2026.5/v2026.5-2 pins; both release archives match published SHA-256
digests, and old installations/evidence remain intact. The defect persists:
unused std retains11704data bytes including the exact11136-byte float table.
Native optimized output still excludes that complete table. All13controlled
Goose/Gandr modules execute with current native images; installed async runtime,
resident compilation (12requests), LSP formatting (8checks), community primitives,
typed query codecs, doctor, and installed native watch (18observations across
Chromium/Firefox) pass. Matching upstream JS runtime sources are pinned by
release/commit/hash with their license. No upstream issue/PR or patches sent.
B029 follow-up: same generated async sources produce114213B vs97999B previously
(+16214B; code payload +16221B, identical data/function count); investigate
upstream code generation before interpreting this as framework runtime growth.
Evidence: build/toolchain-upgrade-dec18; historical baseline unchanged.

December18 B343/U001 authorization: the user requests an isolated upstream source checkout, a tested fix for unused constant-data retention and a pull request. Target Goose-to-Wasm, the actual affected direct-Wasm backend; keep native Goose and the running qualified SDK unchanged while developing the fix. Broad patched-toolchain distribution under B344 remains a separate decision.


December18 research-placement direction: standalone upstream checkouts and
size-comparison projects now live under `/home/toby/dev/gandr-research`, outside
the framework checkout. U001 contribution source is `goose-to-wasm/`; B029 probe
scripts, fixtures, before/after evidence and TinyGo tools are in `wasm-size/`.
Original evidence paths resolve through `relocation.json`; historical contents
and `results/` are unchanged. Keep future exploratory projects outside Gandr.

B029 December18 TinyGo comparison completed outside Gandr: TinyGo0.45.0 +
Go1.27.5; nine browser Wasm probes compiled/executed with matching runtime shims.
Empty TinyGo24094B (normal scheduler) /9920B (scheduler disabled), stripped
standard Go1855822B. Raw/compressed bytes, JS costs and capability caveats are
in [client Wasm baseline](client-wasm-baseline.md); exact reports remain under
`/home/toby/dev/gandr-research/wasm-size/tinygo`. No timing score or installed
SDK change. B029's broader optimization scope remains pending.


December19 B144/B254/B255 pickup: the user authorizes a fresh expanded browser
benchmark comparison while away, finishing the separate fork integration and
retaining compact publication JSON in Gandr. Prepare the prior ten-entry group
(Gandr, Solid, Leptos, React, Vue, Svelte, Vanilla JS, Vue Vapor, Dioxus, Marko);
clarification offered for whether “all” means every upstream keyed entry. Run
correctness before timing, use exact tool/build provenance and keep full
archives in `/home/toby/dev/gandr-benchmarks/js-framework-benchmark`. Do not
choose the website subset or publish an upstream PR without completing its
build requirements/account access. This supersedes B144's machine-availability
deferral for this requested run. Ecosystem directories rechecked; reuse the
upstream benchmark/entries and the existing adapter rather than a new runner.

December19 scope confirmed: run the ten planned entries, not every upstream
keyed entry. Benchmark projects must each have their own GitHub fork, separate
from Gandr; local clone/provenance already preserved, hosted fork pending the
user's GitHub browser authorization. Current compiler build and Gandr keyed
smoke pass; expanded reference builds complete. Full ten-entry correctness
preflight is in progress before timing.

December19 benchmark contribution steering: actual benchmark PRs that include
Gandr are deferred until Gandr is live. Keep all suite source/adapters/builds
in their independent forks; published Gandr data should cite exact fork commits
and run manifests once GitHub publishing is configured. B254 remains pending;
this run's scope is local integration, correctness, expanded timings and compact
results storage. B252 review reaffirms Proa streaming/SSR first and full-stack
TodoMVC second; TechEmpower's currently archived upstream lowers its PR priority.


December19 browser refresh complete: run20261219T210807Z-fa5f207d independently
validates90cells,1450samples,311artifact hashes and93source hashes. Focused
benchmark publication checks pass. Compact export has92JSONfiles/308753bytes;
no traces, binaries, toolchains or runner code are imported into Gandr. Full
failed/successful attempts remain separate externally. The same compact bytes
are mirrored under the independent fork's gandr/published directory for future
GitHub references. B255's primary table selection is pending, not silently changed.

B253 explicitly authorized next after this export: separate pinned Proa checkout,
native HTTP/supported SSR first, then assess streaming against actual current
B020 capabilities. Follow workload/parity contracts and distinguish selected
local comparisons from full official publication campaigns. No cloud spending,
deployment or actual benchmark upstream PR is part of this pickup.


December19 B253/B255 concrete increment: selected Proa cards SSR+HTTP comparison
completed with Gandr, current Go1.27.5 html/template and React (Bun renderer,
Node HTTP). Three SSR process rotations and18 HTTP phases pass; exact retained
source/artifact checks pass. Compact paired publication20261219T225134Z-e23fcca6
(148,177bytes / six JSON files) is live at `/benchmarks#server-rendering`, with
runtime versions, raw downloads, local hydration normalization and transport
limits disclosed. Broader streaming/database/full-app comparisons and hosted
forks/PRs remain pending; B253/B255 are not fully closed. B023's existing
keep-alive work is now supported by measured transport evidence: the current
Gandr server closes each response and has higher fixed-rate median latency
than both references despite higher local capacity. Do not change the production
HTTP scope merely to improve this benchmark.

December19 B144/B255 publication follow-up supersedes the earlier pending
selection note: the user requested updating the website; the full validated
ten-entry browser run20261219T210807Z-fa5f207d now supplies the primary table.
All ranks/relative slowdowns use that single cohort. No timing matrix cells
were merged across runs. Compact/publication tests and Chromium/Firefox live
matrix/evidence checks pass; full suites/extra workloads were not run.


- [x] **B345 — Type generated conditional dependency masks as unsigned values — complete December20.** Nested conditional derived signals can emit an i64-valued branch mask used with `dirty:u64`, which Goosev2026.6 rejects with “operands of & have no common type.” Reproducer: a string source plus a derived string chosen through nested ternaries. Normalize generated branch/leaf mask types to u64 while preserving active-branch tracking and conservative async behavior. Add focused native/Wasm compile-and-update regression coverage with the installed toolchains; refresh the consumer compiler distribution when qualified. December19 benchmark-selector dogfooding exposed this in `packages/compiler/lower.goose::dependency_mask`/conditional emission and the settle mask use in `emit.goose`. The website uses the supported controlled-select event to stage its reference and all comparison labels in one atomic batch; no compiler/toolchain patch was applied during the presentation change.


December19 B089/B090 website direction: shift the live site to a dark,
developer-oriented visual design. Landing hero uses descriptive text on the
left over a full-width decorative background; the reaction visualization is
being authored separately and must plug into that area later. Preserve a clean,
readable foreground and reduced-motion behavior. Do not publish/push the previous
source snapshot before reviewing these visual changes.

B090 logo repair renewed: remove the wordmark/ornaments from the mascot while
reconstructing the lower neck hidden by the letters. Cropping or making text
transparent is insufficient because the underlying artwork is missing. Preserve
head/beak/eye/expression, restore a deliberate smooth lower contour on transparent
background, review the clean raster silhouette, then trace a small number of
layered vector shapes. Keep originals/previous SVG studies; no automatic asset
replacement until the repaired silhouette is reviewed. This is the current
proposed process; no new logo asset was generated in the styling discussion.

December19 B089 graphics coordination: the supplying graphics-experiments thread
confirmed distinct current prototype quantum hero and distant-background presets, a
seven-file source/license closure, browser-only WebGL2 lifecycle, and known
fallback/device limitations. See [the handoff](website-animations.md). Animation
integration remains pending; no effect source copied or published. Record the
selected effect source's distribution/license treatment separately from the
Three.js MIT notice before a public release.

December19 B082/B085 public download follow-up: proposed GitHub Release assets
for the SDK archive, checksums and generated installer; keep binaries out of Git
history. Both Bash bootstrap and native SDK updater need release URL resolution
rather than a localhost-only base substitution. Keep the working local install
links until a release exists. See [hosting notes](toolchain-management.md#proposed-public-download-hosting--december-19).

December19 B089 implementation supersedes the earlier handoff-only note: the
selected source closure now runs locally in the native website. The hero uses
the quantum reaction scene; other pages use the distant renderer, with one
background retained across document navigation. The raised large mascot masks
the desktop navbar locally, the compact brand appears after it scrolls past,
and the code panel forms a roughly one-third teaser above the intro section.
Seven Chromium software-WebGL2 integration checks passed, including actual
frame changes, exact asset delivery, reduced motion and no-WebGL fallback.
See [source/license/evidence and delivery follow-ups](website-animations.md).
Selected effect license treatment before public distribution, artistic approval,
real-device validation and website asset transfer optimizations remain pending.

December 19 B045/B328 correctness follow-up: edits during website builds left
generated page manifests with obsolete dependency hashes for the shared
components or generated example-navigation module while their reuse markers
were still accepted. The Wasm dependency guard correctly rejected publication.
Recovery archived the affected generated GSX cache markers and rebuilt; restarting
the whole supervisor also stopped its owned serving process. Audit cache-key
publication against the exact compiled input snapshot, add a focused mid-build
edit regression, and provide recovery that preserves the serving host. The exact
root cause remains unisolated; no guard was weakened. One recovery rebuild of
265 routes took 218.22 seconds from coordinator startup to HTTP readiness, with
other artifacts retained; this is not a clean-build or ordinary page-edit timing.
Evidence: `build/docs-ui-review/cache-recovery.json` and `build-timing.json`.

December19 B082/B085 beta distribution: user authorizes an installable GitHub
Release with the final source commit/push. Keep the repository private for now;
use GitHub CLI authentication for private downloads. SDK0.1.0-beta.1 is packaged
with matched Goosev2026.6/goosew2026.6-10. Bash/bootstrap and Goose SDK manager
resolve beta metadata and immutable version assets, with HTTPS first and gh
fallback. Local transport fixtures and existing installation/update/rollback/app
build proof pass; hosted upload and download verification remain in progress.
CHANGELOG.md is the canonical dated release-note source, with future changes
under Unreleased and the same entry used for GitHub release descriptions.

- [x] **B346 — Optional Pixi environments for application developers — initial Linux workflow complete December20.** Provide a documented, reproducible setup for developers building their own Gandr applications inside Pixi, separate from Gandr contributor tooling. Support initializing a new Pixi workspace or adding Gandr to an existing one, with a pinned matched SDK and environment-managed C compiler/linker, pkg-config and libuv. Evaluate a Conda package/recipe for direct Pixi installation and lock-file coverage versus a small bootstrap task reusing the existing checksum/manifest-verified installer; explicitly document any SDK identity managed outside `pixi.lock`. Preserve `.gandr-version` selection, side-by-side SDKs, explicit upgrades/rollback and agreement between environment-installed and project-selected versions. Cover activation, `pixi run` build/dev/check/export tasks, project-local/cache placement and cleanup, plus editor/LSP discovery. Validate the released installer and actual new/check/build/run/export workflow in a clean Linux x86_64 Pixi environment, including two projects selecting different SDKs and repeat setup from the lock/pin. Keep existing platform limits explicit and retain the ordinary non-Pixi installation; do not add Python or Node requirements to Gandr consumer commands. Existing Pixi toolchain/starter evidence does not establish this complete consumer workflow. Reuse Pixi's package/environment mechanisms and Gandr's installer rather than building another environment manager. See [application environment notes](toolchain-management.md#optional-application-pixi-environment--december-20). Recorded December20; implementation started in an isolated worker.

December20 B089 documentation-navigation implementation: initialize the
Learn and Reference sidebar groups and subgroups expanded, retain individual
disclosure controls, and add compact accessible plus/minus icon buttons beside
Documentation for expanding/collapsing the current topic tree. Preserve retained
sidebar navigation, selected-entry visibility and the existing article layout.

December20 performance-status audit: B240, B326–B333 are already checked off
for their qualified bounded scopes. Earlier B045 repeated-hashing and native
housekeeping pickup notes now point to their recorded completion. B032/B045
remain partial; B334–B341 retain their distinct measurement/dependency/cache
follow-ups rather than reopening those delivered increments. B253/B255 retain
the completed selected SSR/browser publications and their remaining wider
comparison scope. Curated roadmap mappings are filtered by canonical pending
status in tools/capabilities.goose; completed IDs in that mapping are not
published pending tasks. No measurements were rerun for this audit.

December20 B345 qualification: nested owned-text conditional masks now use u64
leaves/tests while retaining conservative schema dependencies. Five native
branch/publication checks and actual Wasm branch updates pass, including an
inactive edit and subsequent branch selection. Existing conditional-memo proof
passes. Separately packaged SDK0.1.0-dev.bc9067dcb930 repeats native/Wasm checks
and ordinary scaffold/check/build/export outside the checkout. Evidence:
build/dec20-batch/{masks-combined.log,conditional-memo-combined.log,installed-mask/proof.json}.
The released beta and user's installed SDK were not replaced.

December20 B346 qualification: the optional templates/pixi-gandr setup manages
Linux x86_64 native dependencies and a project-local verified SDK. Pixi shell
activation, direct executable resolution, explicit version pins, check/build/
export, actual HTTP dev startup, unavailable/stale-pin rejection and isolation
from ambient/global SDKs pass. Two selected versions use the same release
binaries with different test metadata; this proves version selection, not
cross-release compiler compatibility. SDK identity remains outside pixi.lock;
there is no Conda recipe or cross-platform claim. Local installer transport was
executed; GitHub fallback configuration was inspected, not exercised by this
Pixi test. Evidence: build/pixi-consumer/report.json and
build/dec20-batch/{pixi-dev-proof.json,pixi-activation-proof.json}.

December20 B312 completion increment qualified: compiler-owned intrinsic and
component tags, supported attributes/events, typed props/callbacks, supplied-prop
filtering and closing-tag edits work during unfinished local bodies, with
unsaved imported component metadata and UTF-16 cursor positions. Completion-only
body projection retains normal parsed declarations; incomplete signatures do
not invent types. Fifteen real stdio cases, fourteen existing LSP regressions,
three failure guards, helper projection/context proofs and the focused VS Code
suite pass. The same fifteen cases pass against the separately packaged SDK.
VSIX0.0.10 adds GSX on-type defaults and project-local gandr launcher support.
B312 remains partial for async project context, broader recovery and semantic
operations. This does not change the published beta. Evidence:
build/dec20-batch/{lsp-completion-final.log,installed-lsp.log,editor-combined-retry.log}.

December20 authorized category campaign — in progress: the user explicitly asks
for completion of all pending0.1 items in Async and reactivity (B002/B004/B005/
B006/B007/B008/B047/B051/B052), Language safety and tooling (B015/B050), and
Values, collections and composition (B009/B010/B011/B013), using three workers.
Workers use exact seeded uncommitted worktrees; canonical root integrates
reviewed source deltas and checks the combined build. Existing partial parent
scopes stay open until their actual acceptance is met. B050's typed adapter contract direction is accepted; implementation remains
under review while independent catalog/async/values work continues. Deferred B261 and performance work are not included.

- [x] **B347 — Website sitemap and crawler metadata — completed local website slice December20.** Generate a deterministic sitemap from canonical discovered routes for gandr.dev, excluding internal previews/Source and old compatibility aliases. Generate robots.txt with the absolute sitemap URL, serve XML with the correct content type and include both files in the Cloudflare static export. Do not guess modification dates. Reuse existing route provenance and pinned Goose URL encoding rather than adding independent discovery or a new runtime dependency. Verify XML, canonical URL coverage, route additions/removals, stable outputs and actual HTTP delivery. Google Search Console submission and public deployment are separate from local build verification.

December20 B089 Community page: added /community with the requested Discord
invite and a pinned local Tabler Discord SVG/MIT notice, linked from the common
footer. Local HTTP/browser verification is pending final host refresh.

December20 core campaign accepted increments: native/Wasm leading throttle
passes39 shared cases with identical stdout and stable warmed memory; report
build/streams/conformance-report.json. Default synchronous list drafts now
support selected nested record leaves; focused native/Wasm plus existing draft,
mask and completion regressions pass. Named Children props/forwarding and empty
optional defaults preserve markup and lexical state; thirteen existing Children
checks plus actual named-slot native/Wasm interactions and fifteen LSP cases
pass. Parent B009/B011/B013/B047 remain partial. New source-backed catalog and
Learn/Reference previews are being published; B004 saved-loop and B050 contract
analysis remain isolated work under coordinator review, not landed claims.

December20 B050 design decision accepted by the user: typed adapter resource
contracts declare resource identities and consuming operations. Ordinary values
and signals stay unrestricted. Compiler checking of aliases/transfers and real
scope cleanup is required; a runtime-only integer-handle guard/counter prototype
is insufficient and has not been integrated. Gandr-specific contract syntax
belongs in GSX, with ordinary Goose implementations behind validated hooks.

- [ ] **B348 — Generated route destinations and build-time internal-link validation — queued under B017, 0.2 Framework and Developer Workflow.** Derive one typed route registry from canonical filesystem/code route discovery; validate statically known internal href/navigation destinations, required path parameters and declared query schemas against it. Keep ordinary literal anchors readable, and generate typed route helpers/structures for parameterized or computed destinations rather than requiring duplicated handwritten URL constants. Diagnose unknown or moved/removed routes, wrong or missing parameters and invalid declared query values at their authored source locations. Recheck affected consumers when watch builds add/remove/rename routes, preserving the last good served generation after failure. A newly added page does not need an incoming link. Define relative/base-path resolution, explicitly registered custom endpoints/assets/aliases, fragments when statically knowable, external URLs and dynamic/unprovable strings; do not silently exempt arbitrary same-origin strings or claim external HTTP availability is statically verified. Use the same route generation for native/browser/SSG and LSP completion, with atomic source-generation guards and compile/reject/watch examples. Consult current TanStack and Solid2 typed routing, plus SvelteKit generated route definitions/resolve, before choosing helper spelling. This adds a concrete gate to existing B017 requirements, not a second routing engine or implementation authorization during the core category campaign.

- [ ] **B349 — Reevaluate string-based framework contracts for stronger type safety — after bulk implementation, 1.0 Stabilizing.** Audit user-facing and internal strings that encode finite structure or identity: route names/paths and parameters, query keys/schemas, events, configuration options, server/adapter operation names and similar contracts discovered during implementation. Compare generated constants and typed helpers, nominal types, structs/enums and validated boundary values before considering new keywords or language constructs. Derive declarations from canonical source/build metadata instead of asking users or agents to maintain duplicate registries. Reuse relevant current framework approaches (Solid2, TanStack, SvelteKit and Leptos), while retaining Gandr's small authoring surface, ordinary Goose interoperability, quick compiler/LSP diagnostics and explicit external-input validation. Prioritize designs now for active features, then repeat a systematic review after the broad feature set settles, using real source-backed compile/reject examples and migration evidence. Keep genuinely open-ended strings available where required; do not turn every string into a keyword or claim arbitrary runtime content can be proved statically. Coordinate B017/B084/B092/B312/B348, API docs and extension contracts. Recording authorizes ongoing design consideration and the later audit, not a broad rewrite during current implementation.


- [x] **B350 — Consolidated router, configuration and GSX control-flow documentation — completed December20.** Follow the current Solid2 router teaching progression with standalone Markdown for setup, route definitions, nested layouts, navigation, query input and data loading. Preserve existing layout/query URLs, group the articles under Router, and document actual executable Goose selection, server defaults, public assets and static route generation. Audit all use cases in the six requested Solid guides, mapping missing functionality to B017/B014/B018/B027/B034/B100/B348 and B351 rather than presenting hypothetical APIs. Add complete checked Markdown-native conditional/For previews and explicitly explain the existing Show profile instead of inventing an If element. Verify source-linked fences, native/Wasm execution, navigation, exact displayed source and actual previews. Coverage audit: router-coverage.md. No router runtime expansion is authorized by this documentation item.

- [ ] **B351 — Code-defined routes using the canonical router model — queued under B017, 0.2 Framework and Developer Workflow.** Provide a typed ordinary-Goose route-definition path for applications that need code configuration, deriving the same canonical route tree used by filesystem discovery, native/browser matching, layouts, static export, typed destinations and LSP. Determine the minimal API from current Solid2 createRouter/route definitions and TanStack without adding a second routing engine or separate manual registry. Specify static and nested definitions first; coordinate B017 dynamic/optional/catch-all parameters, filters, lazy subtrees and B348 destination validation. Document setup and a complete source-backed app only after the actual API is implemented. Research/design recorded here does not authorize implementation during the core category campaign.

B011 December20 ancestor-context documentation acceptance: the implemented
provider/consumer slice must have a complete GSX example showing an ancestor
supplying a typed value, a descendant requiring it through accepted `from`
syntax, intermediate components and nearest-provider nesting. Show live readonly
updates and compile rejection for missing/incompatible ancestors, and account
for indirect dependencies in cached output. Initial nominal record/scalar
support must not be advertised as general structural interface dictionaries.
Keep displayed source and preview compiled from those actual files. This
requirement is satisfied for the bounded nominal slice by the context source,
native/Wasm resumption proof and Learn/Reference publication; general interfaces
and async context remain open.


December20 core category integration: bounded integer-count async loops now
save their counter/continuation across suspended scalar work, drain iteration
jobs before reusing slots, and reject unsupported loop returns/shadowing.
Native/Wasm proofs cover seventy iterations, zero iterations, a non-first
function, cancellation/late completion and structured CPU-budget exhaustion.
This does not add arbitrary iterators, mutable accumulators or preemption.
The subsequent nested-loop qualification below extends the saved-loop evidence. Shared task observation now exposes queued work,
exact deadlines and cancellation draining without introducing another queue.
B002/B004 remain partial.

B009/B010/B013 now also support synchronous bounded list-draft push and removal
using ordinary Goose idioms. Actual Wasm keyed tests preserve row-local state
through add/remove/move and reject retired-generation events. B011 adds the
bounded default-profile `from` clause for readonly nominal ancestor values,
with nested-provider, forwarded Children, live scalar/record updates and
missing/type/readonly rejection proofs. Structural interfaces, async context,
general variable-sized stores and full property subscriptions remain open.
Evidence is retained under build/dec20-batch; results/ was not modified.

B017 December20 coverage audit: code-defined route trees are B351; dynamic,
optional/catch-all paths and typed filters/metadata remain B017. Generic
imperative/relative navigation, history/scroll/state options, active/pending
bindings, match queries and leave guards remain B017 rather than being inferred
from the documentation host. Route preload-before-component execution,
navigation-intent data loading, query deduplication/cache keys, invalidation and
revalidation coordinate B017/B034. Progressive forms, pending/failed/optimistic
submissions and response-driven redirects coordinate B014/B017. Page/section
lazy loading remains B018. See router-coverage.md for all six requested Solid2
teaching areas, current evidence and source references. B348 adds concrete typed
destination checks; no future router API is shown as usable public code.


B347/B350 completion evidence: tests/website_sitemap.py verifies canonical XML,
Unicode encoding, route addition/removal and unchanged-output preservation.
tests/community_routing_site.mjs passed Chromium and Firefox against the
285-route SDK2 candidate: actual XML/robots HTTP delivery, Discord link/icon,
six router/configuration articles, exact Markdown code, interactive conditional
and keyed-list previews, and nearest/live-record ancestor context. Sidebar
controls passed both browsers. The checked build is now served by the normal
producer/compiler watcher on localhost:5575. Public Cloudflare deployment and
Search Console submission were not performed. The Cloudflare asset export
explicitly includes sitemap.xml and robots.txt; this closeout does not claim a
new public deployment. Source-linked docs and 41 selected documentation compile/
run checks pass, with three explicit skips; the full test suite remains deferred.

B335 follow-up observation during the December20 compiler campaign: repeated
private SDK changes and an initially omitted SQLite environment invalidated
native page-library caches across otherwise similar website candidates. Keep
frontend compiler identity invalidation separate from the downstream generated
Goose/C/native compile identity when safe: identical generated source plus exact
Goose/compiler/header/options/dependency inputs should be eligible for reuse.
Measure reasons and wall time before changing cache keys; preserve snapshot,
expected-before and source-generation guards. This is a performance follow-up,
not authorization to redesign caching during the core category campaign.


B015 December20 catalog increment: solid-example-catalog.md now separates the
three adaptations of official Solid documentation examples from the broader
Gandr capability examples, with precise current limits. New focused
`python3 tests/solid_example_catalog.py` builds those exact three sources afresh
and verifies native initial/event values, actual Wasm resumption without initial
DOM writes, and matching generated event results. The report records source,
native, Wasm and image hashes under build/solid-example-catalog/proof.json and
explicitly states that upstream JavaScript was not executed. No listener,
benchmarks, historical results writes or full suite. B015 broader cross-framework
conformance remains partial and depends on the unfinished language/runtime areas.


December20 continued core integration: saved async loops now have direct native/
Wasm and deferred-Promise JavaScript qualification for bounded nested loops,
including independent inner break/continue targets. Existing compiler lowering
already supported that combination; this is additional conformance evidence.
Ancestor context now resumes an actual native image in Wasm and publishes owned
UTF-8 text and boolean updates, alongside integer/record cases. Imported enums
work in nominal record draft fields, ancestor context, and synchronous keyed
rows; actual scoped row events retain local state through enum updates/reorder.
List insert_at snapshots its value before shifting the tail; clear retires row
generations and same-key repopulation starts fresh state. Public source examples
and standalone Markdown are being synchronized for the next local SDK/site.
B009/B010/B011/B013 and the async parents remain partial.

B050 review correction: an early resource test invoked a stale ad-hoc compiler
binary. Current-source tests are required, and the resource prototype remains
unintegrated while per-acquisition identity and actual acquisition/cleanup order
are corrected. Contract declaration order is not runtime acquisition order;
unused contracts must not start adapter I/O. Do not advertise the prototype as
language safety or close B050 based on isolated numeric-handle fixtures.


December20 continued combined integration (supersedes the unintegrated B050
prototype note above): typed resource contracts now run through the actual AST,
source-resolved adapter imports, native HTTP host and selected SSG path. Handles
stay outside State; aliases share consumption identity, unused handles close in
reverse acquisition order, HTTP cleanup failure returns500 while health remains
available, and adapter-only incremental prerender failure retains exact
last-good bytes. `tests/resource_contracts.py`, `resource_contract_http.py` and
`resource_contract_cli.py` are focused evidence; general borrows/transfers,
async ownership and arbitrary resource results remain open B050 work.

B002 adds bounded event-only latest projections from current-ready async values
with retained settled fallback. Initial missing readiness rejects before event
execution; queued sources project without publishing, and stale generations
remain rejected. `tests/async_latest.py` executes native/Wasm and checks generated
multiowner code. General async suspension/flush scopes remain open.

B004/B009 adds declared nested local async result records (depth2, eight scalar
leaves), recursive owned payload conversion, native-image generated-client
resume without refetch and later UTF-8 refresh. Tests/nested_async_records.py and
nested_async_view.py execute actual native/Wasm; server/action nested codecs,
collection values and unrestricted shapes remain open.

B011 typed callback props now work through keyed rows, including row-declared
handlers, retained state after reorder and retired-generation rejection.
Inherited callback context inside keyed rows is explicitly rejected. B008
cleanup helper arguments can capture registration-time i64/bool values; actual
Wasm verifies reverse release, DOM-before-effects, equality suppression and
exact-once disposal, while native SSR remains inert. Text/record captures,
escaping closures and asynchronous cleanup remain open. All broad campaign
parents remain partial; the normal full suite and benchmarks were not run.


B013 direct-leaf DOM publication increment: transient Writes metadata filters
only supported direct scalar record bindings. Mixed tracked scalars, opaque
helpers, nested fields, token overflow and async views retain conservative
publication. Serialized State and whole-record effects/memos are unchanged.
Actual Wasm host traces, scheduling/default compiler, whole-record effect,
resource-contract and nested async-view regressions pass. See
record-leaf-invalidation.md and tests/leaf_tracking.py. This is a bounded DOM
optimization, not completion of general store subscriptions.

B050 consuming operations now also return a nominally checked bool, converted
to canonical state cells and rendered with true/false semantics; negation and
both outcomes have actual native proofs. Broader results remain unsupported.
B015 adds the existing ConditionalClasses source as a fourth attributed
adaptation, preserving fresh builds/hashes/resumption/events for the earlier
three cases and adding native HTML plus actual Wasm class writes.

December20 combined follow-up increments (parents remain partial): B004 saved
loops now retain integer var accumulators and immutable local snapshots, with
native/Wasm and deferred-Promise JavaScript checks. Independent async lets still
start eagerly. Async-expression mutable initializers and unawaited expressions
reading mutable cells reject before generation; supporting mutable initialization
across suspension remains follow-up work after a generated-Wasm activation-stack
failure was found in that unsupported shape. Current flat/nested record and
async-view native-image resumption regressions pass in the combined root.

B011 adds pure non-escaping fn(i64) -> i64 callback props, specialized in the
original owner's environment with captured reactive dependencies. Helper/resource
calls, resource captures, event projections, returning context callbacks and
other returning signatures remain unsupported. Actual native/Wasm changes to
both an explicit argument and a captured signal pass; void callback, default
compiler, diagnostic and LSP regressions remain green. The docs show the exact
ReturningCallback source. B013 direct-leaf output now has a source-backed Learn
example and live demo; conservative whole-record memo/effect behavior is retained.

B050 native adapter import headers capture relative helper closures, validate
aliases/cycles and reject mixed portable/native package roles even when already
loaded. Namespace aliases and the pinned standard-library header imports are
supported; other import grammar rejects. A helper-only edit changes selected
prerender/export from42 to84 without cache deletion; cleanup failure keeps the
last-good artifact. The existing unused-contract, nominal metadata, public
example, bool result and actual Wasm resource checks remain in the focused suite.

B011 DOM refs still require a public API decision; dom-refs-proposal.md compares
compiler-managed logical slots with callback refs. The user has been asked to
choose the logical-slot direction. No DOM ref syntax is implemented or accepted
by merely recording that proposal. General stores, nested/dynamic lists,
dynamic async ownership and variable-sized state remain open; these increments
do not close the selected broad category parents.

Correction to the December20 async mutable-initializer investigation: a minimal
native/Wasm awaited-var program passes. The activation-stack failure came from
the large fixture and does not establish a lowering or Goose defect. A separate
small regression is qualifying awaited initialization, snapshots and mutation;
the conservative gate will be widened only after that proof. Preserve the
unawaited mutable/dataflow ambiguity check separately.

B011 scalar returning-projection widening accepted in the canonical source:
zero or one i64/bool/string argument and a scalar result, including different
input/result types, owned UTF-8 and zero-argument captures. Native rendered
paragraphs and exact generated-Wasm binding writes pass; native-image resume
performs no initial writes. Ordinary void record/enum callback support is
unchanged; returning record/enum inputs, helper/resource calls, event projections,
async/escaping functions and returning context remain rejected. Independent
review found no additional issue. This still does not close B011.

B004 awaited integer var initialization is now supported and has a durable small
native/Wasm fixture plus executed JavaScript counterpart. An immutable saved
value retains its initial value across the second await and += mutation.
Unawaited async mutable initialization and ambiguous mutable/dataflow reads
remain compile-time diagnostics. Saved-loop, eager dependency and nested
async-view resumption regressions pass; this supersedes the earlier conservative
rejection of explicitly awaited mutable initialization.

B013 nested leaf publication increment accepted: full root-type/member paths
keep repeated nested record types distinct, with scalar string/bool/i64 and
nominal enum comparisons, no State ABI change, and whole-record memo/effect
behavior retained. Composite prefixes consume no token; path emission is
lookup-only. Native/Wasm tests exercise bit63 and conservative token64 overflow.
Actual resident A/B/A requests with prefix reuse match fresh standalone output
bytes. Existing direct leaves, keyed drafts/callbacks, enum records, effects,
scalar returning projections and async-view resumption pass their regressions.
This remains bounded DOM filtering, not general derived-store subscriptions.

B047 internal native wake bridge increment accepted: Goose retains stream state;
libuv callbacks only enqueue bounded owner/generation/time records. Explicit
host loop attachment, clock conversion, cancellation, queue purging, saturation,
generation exhaustion and failure propagation have focused native evidence.
Independent C/Goose ASan/UBSan checks cover2169 stress assertions, real package
linkage,64-timer/128-event limits, wrong-owner/no-loop guards, close/reattach and
native clock arithmetic near i64 limits. LeakSanitizer is disabled under the
existing contributor harness; no leak-freedom claim follows. Automatic HTTP-host
or GSX wiring and stream subscription SSR/resumption remain open B047 work.

B050 conditional-use diagnostic increment: real parsed GSX conditional issuers,
consumers and aliases reject before generation, with exact JSON source locations
and offending-token carets checked. Known resource operations nested in larger
expressions report the direct-synchronous-declaration requirement rather than a
misleading signature mismatch. Raw markup resembling an operation remains valid.
The native/Wasm resource suite still passes; branch-merged ownership, borrowing
and asynchronous resources remain unimplemented.

B011 keyed inherited callbacks accepted: the existing from clause resolves the
nearest public typed callback prop inside synchronous keyed rows. Parent-owned
and row-owned handlers retain their original authority after reorder. Actual
native-image Wasm execution and complete native state-image comparisons reject
retired local and inherited events. Missing/signature mismatches remain compile
errors. Existing callback-prop and non-keyed context regressions pass. See
keyed-context-callbacks.md and tests/keyed_context_callbacks.py; async, escaping
and returning callback context remain unsupported.

B004 saved scalar reassignment accepted: canonical = replacement supports i64
and bool locals across explicit awaits, preserves immutable snapshots, and
keeps loop-local initialization separate from outer saved cells. Actual native
and Wasm execution cover a successful false result, cancellation between waits,
late completion rejection and a fresh invocation; executed JavaScript agrees.
Existing += sequencing-consumer behavior and eager independent lets remain
unchanged. Mutable text replacement and escaping captures remain unsupported.
See tests/async_mutable_assignment.py and async-compiler.md.

## December20 — continued 0.1 implementation

The milestone remains open. Current in-progress work extends B004 saved-loop
control flow with ordinary return, B011 with compiler-managed typed logical DOM
refs, and B099 with bounded text-bearing imported record arguments. The latest
go-ahead continues implementation toward the full0.1 milestone; it does not
close broad parents after bounded slices. DOM refs use the recommended logical
slot direction, with concrete binding operations and failure/lifecycle rules
reviewed before code. The public roadmap descriptions now name outstanding
work rather than repeating implemented source scheduling, callback/Children,
record-leaf and exclusive-resource slices.

### December20 continued core pass — accepted bounded increments

B004 now supports return from saved async loops, including nested function exits
and joining iteration-owned work before storage reuse. Native and executed Wasm
proofs cover pending siblings, cancellation and retry; the JavaScript comparison
uses explicit owned-work joining. Mutable integer/boolean locals additionally
accept bounded owned UTF-8 replacement. Distinct old/new Unicode values prove
immutable snapshots survive replacement; cancellation while the second request
is pending rejects late completion. Payloads remain in the program's bounded
store until disposal, so repeated allocation can fail with structured CAPACITY.
Evidence: tests/async_loop_return.py, tests/async_mutable_text.py and their
executed Wasm/JavaScript counterparts. An initial suspended-string failure was
a test helper passing Program by value; correcting it to Program& resolves the
case without a runtime change.

B099 now copies flat imported record text parameters into the declared bounded
Goose u8[..N] fields before invoking helpers. Exact-capacity six-byte Unicode,
empty values, overcapacity guard-before-call, nominal mismatch and existing
producer validation are checked on native and Wasm. Text is live-length, owned
and untruncated. Overcapacity is an assertion failure, not typed recoverable
input validation. Evidence: tests/imported_record_text_parameters.py. A clean
temporary output directory prevents old fixture packages masking invalid imports.

The new examples and feature descriptions are authored; coherent SDK and website
publication remain pending the current worker integrations. B002 return-valued
flush, B011 logical refs and B312 async profile editor analysis are active. No
broad0.1 parent is closed by these bounded slices.

B312 profile-aware LSP analysis is integrated for standalone async, async-view
and actions/server input configurations. It reuses real function lowering and
GSX checks, consumes unsaved GSX function overlays and leaves temporary authored
inputs byte-identical without emitting application files. Disk-backed Goose
support files are not GSX overlays. Focused tests/lsp_async_profiles.py and
existing tests/lsp.py pass. Editor profile argument forwarding and additional
server-input diagnostic checks are the active follow-up; broader B312 remains
partial.

B312 follow-up is integrated: the installed/contributor Gandr LSP launchers
forward literal profile arguments, and the thin VS Code client exposes a bounded
window-level gsx.languageServer.arguments setting. Native compiler validation
remains authoritative. Actual launcher conversations, unsaved server-body
diagnostics and unchanged authored-file checks pass. The full focused VS Code
checks pass with normal local process permissions; the managed runner's initial
empty output from its shell-syntax executable-path fixture is retained in
build/dec20-next/editor-profiles-integrated.log. The successful retry is
editor-profiles-integrated-retry.log. Reference editor docs explain setup, reload
and the one-profile-per-window limit. This does not close broader LSP/tooling.

B002 adds return-valued synchronous flush scopes in direct event assignments.
The final scalar/owned UTF-8 expression is copied before draining, then the
receiving assignment stages afterward. Tests distinguish committed and latest
reads, nested drains, old text snapshots, boolean false, and per-publication
DOM-before-effects. Native State[1] resumes the unmodified generated Wasm; an
empty subsequent flush performs no extra DOM work and no redundant wakeup is
requested. Wrong result types, missing tails, record targets and unsupported
async-view/action/collection profiles reject. Existing void scopes pass.
Evidence: tests/flush_value.py/.mjs; build/dec20-next/flush-value-public-source.log
and flush-scopes-after-values.log. The example, Reference/Features and pending
roadmap description are updated; broader B002 remains partial.

### Additional parallel0.1 work, December20

The user authorizes more parallel implementation. Three additional isolated
workers now implement B008 bounded owned-text cleanup captures, B004 whole-record
mutable async locals, and B013 mixed record-leaf/scalar DOM invalidation. They
reuse existing cleanup syntax, program-owned async payloads and transient leaf
metadata respectively; no new equivalent API is planned. Their deltas remain
isolated until reviewed, with native/executed Wasm evidence required. Previous
views are archived under build/dec20-parallel and exact seeded baselines drive
collection. No broad parent completion follows from starting these increments.

B011's static typed logical ref slice now passes the complete installed consumer
path: scaffold/check/build/full static export, byte-matched binding assets, and
actual native-host focus/record-text/flush interactions in Chromium and Firefox.
Refs use per-instance slots and matched generated Handle/Outcome bindings,
remain outside State, reject escapes, duplicate/missing attachments and payload
handlers, and retain the sixteen-slot bound. Resident A/B/A output parity passes.
The final per-dispatch diagnostic fix prevents a previous ref failure from
being attributed to a subsequent ordinary event. Root also added normal
filesystem staging/cache identities, native host serving and static export.
SDK8b version0.1.0-dev.d9182a1b770b verifies285 manifest file hashes, leaves the
bundle unchanged and writes no unexpected SDK files. An installed LSP
conversation proves relative paths containing spaces match unsaved overlays,
without generating application artifacts or changing authored bytes. Evidence:
build/dec20-next/sdk8b-consumer/proof.json, sdk8b-native-browser.json and
sdk8b-installed-lsp/proof.json. The327-route SDK8b website passed core feature/source fidelity checks and ten
roadmap observations in Chromium and Firefox, then replaced the owned5575
listener. Both-browser checks also pass after promotion. Broader DOM operations,
dynamic nodes and async composition remain open under B011.


### December20 — additional parallel increments under integration

B004 now permits whole declared-record replacement in mutable async locals.
Immutable aliases retain their previous payload handle and owned Unicode fields;
reassignment requires the same nominal type and explicit await for async results.
Native and executed Wasm cover distinct snapshots, cancellation/late rejection,
retry and structured capacity failure. The bounded append-only payload store is
not reclaimed on each assignment. A handwritten JavaScript semantic comparison
is labeled accordingly. Evidence: tests/async_mutable_record.py/.mjs and
build/dec20-parallel/async-record-integrated.log.

B008 now copies bounded owned UTF-8 cleanup arguments into registration storage.
Changing an ambient label does not re-register the explicit trigger's resources;
the next changed trigger releases old snapshots in reverse order before acquiring
new registrations. Native SSR stays inert; executed Wasm verifies Unicode
replacement, equal-trigger retention, reverse exactly-once disposal and repeated
disposal. Valid async-view/actions/collection inputs fail closed with explicit
profile diagnostics. Evidence: tests/effect_text_cleanup.py/.mjs,
tests/effect_text_cleanup_profiles.py and build/dec20-parallel logs.

B013's proposed mixed leaf/scalar filtering passed an initial composed proof,
but review found two integration hazards before SDK publication: untrack retained
filter metadata, and server-action pending expressions had no new metadata.
The untrack fix and actual native-image Wasm proof are integrated; pending
publication and conservative uncovered-source fallback are being qualified.
No broader B013 completion or new published SDK is claimed for that work yet.

B002 callback-body flush is being qualified for non-keyed synchronous callbacks.
Keyed scopes must reject until post-flush owner generation is checked. B084/B312
next targets navigable included-file LSP diagnostics and retained repair metadata
using standard relatedInformation/data fields; CLI source provenance already
exists and must not be duplicated. All broad0.1 parents remain open.


December20 parallel combined qualification: B004 mutable records, B008 owned
UTF-8 cleanup arguments, B013 mixed field/scalar DOM publication, B002 non-keyed
callback flush and B084/B312 included-file LSP provenance pass14 focused combined
checks with unchanged compiler source during that run. The final additional
cleanup guard keeps registered handles i64/bool and rejects string handles before
output generation; owned UTF-8 remains supported for additional saved arguments.
Relevant positive/negative cleanup regressions are rerun after that guard.

B013 now clears all dependency/root metadata across untrack and conservatively
publishes unclassified source bits. Actual native-image Wasm traces cover mixed
field/scalar expressions, nested/overflow leaf masks, and server-action pending
controls/status/results, including disabled true→false. No serialized State or
public syntax changes. Evidence: build/dec20-parallel/combined/report.json and
tests/untrack_leaf_tracking.py, tests/actions_pending_trace.mjs.

B002 callback flush retains original owner authority and captures scalar/owned
UTF-8 tails before draining. The receiving assignment remains staged; native-image
Wasm traces prove per-publication DOM-before-effects and an empty final drain.
Both void and returning keyed callback scopes reject explicitly until owner
generation rechecks are implemented. Evidence: tests/callback_flush.py/.mjs.

B084/B312 included-file LSP errors now include standard relatedInformation with
actual file URI and UTF-16 range while preserving the primary unknown range.
Diagnostic.data retains existing CLI repair paths and excerpts; this does not
implement repair code actions. CRLF, non-BMP characters, percent-encoded spaced
paths and true null locations pass real CLI/stdio conversations. Evidence:
tests/lsp_diagnostic_provenance.py and lsp-diagnostic-provenance.md.

SDK9b packaging, external-consumer checks and coherent website publication are
active integration gates. Broad0.1 parent acceptance is unchanged.


SDK9b qualification completed: version0.1.0-dev.bbbc6707f856 verifies285
manifest files, a fresh external app's check/build/full static export, native
record execution, packaged effect-cleanup Wasm lifecycle, and installed LSP
provenance. Chromium/Firefox pass ten external native-host observations, then
all source/live checks on the331-route website candidate and ten roadmap
observations. The tested candidate is promoted to5575; a narrow post-promotion
check covers the callback demo and exact multi-file cleanup/record docs.
No user SDK changes, Git mutations, public deployment, results edits, benchmark
runs or full-suite claim. Evidence: build/dec20-parallel/sdk9b-consumer/proof.json,
sdk9b-native-browser.json, core-site-sdk9b.log, roadmap-sdk9b.log and
live-site-smoke-final.log.

The next isolated wave continues B008 enum effect triggers, B011 declared-record
inputs for pure returning projections, and bounded B084/B312 multiple unknown
component diagnostics. Baselines and assignments are in build/dec20-next-wave;
these are not part of SDK9b or its live feature claims until integration.

December23 B084 bounded diagnostic increment qualified: M020/M022
conflicting package identities now carry the trusted importer path and import
token through direct and transitive module scans, restoring that importer only
on failure. Unknown graph provenance retains a null location; no package
admission, API or codec behavior changes. Default and standalone async conflict
locations, transitive/native import order, Unicode columns, source/output
preservation, native/Wasm corrections and guide contexts pass. Evidence:
`build/dec23-release/B084-import-identity/qualification.json`.


December23 B004 owner-continuation increment qualified: action and public
server-function owners reuse the bounded drained `CONTINUE` protocol. Native
and Wasm evidence covers waiting, cancellation, deadline handling, fresh-owner
reuse, positive monotonic RPC timer tags, stale/duplicate wakes, timer denial,
tag-limit protection and native-host cancellation routing. ASan/UBSan probes
for ordinary RPC, native-host RPC and action owners pass with exact stdout
parity. This does not claim general preemption, fairness, iterators, a new
wire/frame ABI or production HTTP/browser transport. Evidence:
`build/dec23-release/B004-adapter/continuation-sanitizers.log` and the
continuation protocol qualification artifacts.


December20 B064 benchmark presentation follow-up: saved comparison sections
now use their actual suite names, js-framework-benchmark and framework-benchmarks
(Proa Labs). The latter groups server-side rendering and HTTP serving under
level-three headings. Only authored templates and their generated display
module changed; the result index bytes remain identical and no workloads ran.
The normal compiler watcher published the reviewed heading-only overlay into
the current SDK9b website on5575 while unpublished core work stayed isolated.
Live heading hierarchy and the complete matrix/comparison controls pass
Chromium/Firefox verification. Evidence: build/dec20-next-wave/
benchmark-headings-publication.json, benchmark-headings-http.json and
benchmark-headings-browser.log.


- [x] **B352 — Individual backlog proposal pages — complete December 20.** Replace the public two-column pending cards and /roadmap/details with one readable page per pending B-number, linked from the milestone/category index. Each item must explain its remaining purpose, intended behavior, practical impact and acceptance criteria. Include proposed code examples where authoring changes, distinguish accepted syntax from undecided illustrations, and state when infrastructure work needs no application syntax change. Keep Markdown descriptions independently readable in the repository; completed/cancelled history stays filesystem-only. Generate only canonical pending entries, preserve stable IDs, validate links/content completeness and remove the obsolete details route. Implemented standalone `docs/roadmap/Bnnn.md` articles, typed generated metadata, pending-only route mounts, finite captured design references and code-preserving link rebasing. The retired details source is archived at `docs/design/archive/roadmap-details-retired.gsx`. [Contract](roadmap-item-pages.md). Generator/status regressions pass; Chromium and Firefox verify article responses, exact code examples, captured reference bytes, mobile layout, no-JavaScript navigation and retired-route rejection. Evidence: `build/roadmap-item-pages/`.

- [ ] **B353 — Cloudflare isolate footprint: Gandr server Wasm versus SolidStart JavaScript — queued, 0.4 Benchmarks and Optimization.** Added December20 at the project request. Compare production-deployable server artifacts for a minimal app and a matched ToDo workload on the same Cloudflare Workers target. Measure all backend JS, Wasm, runtime/glue, chunks and embedded data required to initialize and serve the workload; distinguish uploaded bytes, eagerly loaded versus deferred modules, compiled/shared code and per-instance startup memory rather than equating file size with resident memory. Keep browser assets, SSG-only delivery and compressed transfer sizes separate. Pin Solid/SolidStart and adapters, Gandr/Goose versions, compatibility settings, build flags, dependencies and artifact hashes; validate equivalent HTML/behavior before comparing. Reuse the existing ToDo/browser persistence foundation and label unsupported backend deployment; do not implement its deferred persistent backend merely to obtain a size result. Put harnesses/source applications and bulky artifacts in a separate sibling benchmark/research project; retain only compact validated results and provenance in Gandr. Review existing harnesses and both Goose library directories before adding measurement tooling. [Proposal and report shape](../roadmap/B353.md); [benchmark plan](full-stack-benchmarks.md). Recording does not start comparative runs or authorize a Cloudflare deployment.

- [x] **B354 — Benchmark improvement history and upcoming work — implemented, source qualified.** `/benchmarks` and `/optimizations` now share two improvement sections: what has been done, preserving saved measurements/provenance, and what is planned, generated from canonical pending roadmap statuses and typed benchmark visibility metadata. Pending entries link to individual proposal pages, with release milestones, proposals and later research labeled separately; the obsolete manual pending list is removed. Only the3 changed GSX pages were compiled and rendered; headings, unique IDs, backlog links and byte-identical historical components pass (`build/dec22-core-session/B354/verification.json`). No benchmark runs, clean/full website build, SDK replacement or live-preview restart. Source is ready for the next incremental preview publication batch. This explicit concurrent website request does not start queued benchmark investigations.

December24 B009 bounded increment: standalone async `var` locals may be
replaced with members of their exact declared fieldless enum across immediate
statements, loops and an awaited lookup. Native and executed-Wasm proof covers
warm/cold outcomes, ordinal validation, nominal/type/immutability/compound-
update diagnostics and stale completion rejection. This does not widen the
existing enum-record, RPC/action, collection or dynamic-ownership contracts.
Evidence: `build/dec24-three-hour/B009/enum-locals-proof/` and
`tests/async_mutable_enum.py`.

B011 bounded increment, December24: focusin/focusout raised during a generated
`HTMLElement.focus()` binding call are deferred in a finite FIFO of 64
occurrences until the outer Wasm export returns. The bridge preserves order,
rechecks node/attribute/owner-generation validity, drops stale or disposed work
and exposes deferred/dropped metrics; ordinary focus remains immediate. Two-ref
native/O2 and Chromium/Firefox proof covers queued ordering and disposal.
Mixed ref/write handlers, typed focus payloads, keyed/async refs, ref props and
callback refs remain outside scope. Evidence:
`examples/reactivity/RefFocusReentry.gsx`, `tests/ref_focus_reentry.py`,
`tests/ref_focus_reentry.mjs` and
`build/dec24-three-hour/B011/ref-focus-reentry/`. This does not close B011.

December24 B011 bounded mixed-handler increment: the default synchronous profile
now permits one first-position `ref.focus()` followed by scalar `i64`/`bool`
assignments. Browser focus preflight preserves failure atomicity for staged
writes; deferred focus reentry, queued publication and disposal remain covered
by the existing bridge. Text/record/callback/flush/latest, keyed and async
combinations remain excluded. Evidence: `examples/reactivity/RefFocusWrites.gsx`,
`tests/ref_focus_writes.py`, `tests/ref_focus_writes.mjs` and the Chromium/Firefox
browser-check receipt. This does not close B011.

December24 B012 evidence extension: the existing private async-view number input
now proves exact key capture and browser-owned required/min/max/step validity.
Invalid submissions leave submitted state unchanged and issue no request; valid
correction, coherent completion and disposal pass Chromium/Firefox. No API or
compiler change. Evidence: `build/dec24-three-hour/B012/qualification.json`.

December24 B014 bounded text preparation: owned UTF-8 signal assignments may
precede one final scalar action. Committed typed arguments, independent proposal
copies, newer pending/queued drafts, busy rejection, failure/retry, 256-byte
bounds and disposal pass native and Chromium/Firefox O2 Wasm checks. Reuse the
existing model/actions/B003 path; no ABI or broader concurrent settlement API.
Evidence: `tests/action_text_prefix.py` and `build/dec24-three-hour/B014/`.
The parent item remains partial.

December24 B016 bounded evidence: two independent static server
`Loading`/`Errored` panels now have manifest-derived native/O2 and
Chromium/Firefox proof for isolated failure, simultaneous failure, sibling
retention and independent recovery. This does not close B016 or establish
nested server error trees, rich error policy, auth or production transport.
Evidence: `examples/server_boundaries/TwoErroredServer.gsx`,
`tests/server_two_errored.py` and
`build/dec24-three-hour/B016/two-errored/`.

December24 B084 bounded source-location follow-up: event assignment diagnostics
now retain the authored action token for read-only `GANDR-R003` writes, invalid
setters and writable-signal type mismatches, including an included CRLF/non-BMP
component. The focused check requires exact absolute file/line/Unicode-codepoint
column/excerpt and preserves a prior valid output tree on rejection. Imported
helper-call location coverage is checked separately. This remains diagnostic
provenance work, not broader type recovery or multi-error analysis; the parent
B084 item remains partial.

December24 B017 route-planner capacity increment: the filesystem discovery
planner now bounds its dynamic route list at 1024 pages while retaining the
directory-depth bound of 32. The focused planner-only proof accepts 512, 513
and 1024 routes, rejects 1025 transactionally and emits no page Wasm or
listener. The local 515-route website separately passed native compilation and
all-route HTTP checks, with selected Chromium/Firefox interaction checks; no
1024-page native/browser qualification, dynamic route syntax or navigation API
is claimed. Evidence: `tests/route_capacity.py`.

December24 B017/B306 query-codec boundary evidence: native and optimized Wasm
exercise malformed percent escapes, raw-byte versus typed UTF-8 validity,
1024-pair/65,536-byte parse limits, 256-byte text and transactional failed
updates. The existing pinned `goose-url` implementation remains unchanged;
browser URL/history synchronization and the broader B017 item remain open.
Evidence: `tests/router_query_bounds.py` and [the codec contract](router-query.md).

December24 B004 bounded follow-up qualified: extend existing integer compound async
updates with `-=` for mutable scalar locals and integer record leaves. Reuse
saved RHS readiness, exact types and copy-on-write rollback; retain current
`+=` behavior. The same focused proof will exercise already-admitted nested
boolean/text `=` replacement across waits and immutable snapshots. No string
compound semantics, recovery API, owner/ABI change or overflow guarantee is
added. Native/executed O2 Wasm, exact source-located rejection/output-preservation
checks, seven neighboring regressions and ASan/UBSan pass. The source is
`examples/async_records/MutableUpdates.gsx`; the focused check is
`tests/async_mutable_updates.py`. B004 stays partial.

**B011 checked blur — qualified bounded increment:** Standalone
`HTMLElement.blur()` reuses scoped refs, the selected WebIDL generator and the
existing focusout queue. Native inert SSR/O2 and Chromium/Firefox real blur,
ordered focusout, failure and disposal checks pass; mixed/non-ref rejections
retain prior output. Evidence: `build/ref-blur-browser.log` and
`build/ref-blur/browser-checks.json`. No mixed blur/write or dynamic/async ref
contract, new handle ABI or external adapter is added.

**B084 callback arity feedback — qualified:** reuse source-backed
call nodes to report callback name plus expected/received argument counts,
covering returning and zero/one-argument void callbacks. No callback syntax,
arity admission or runtime closure is added.

**B009 typed component lets — qualified bounded increment:** Ordinary component
let bindings accept existing scalar, string, declared-record and nominal-enum
annotations. The existing TYPED expression checks the initializer without
conversion, subscription or new runtime storage kinds. Native/O2 proof preserves
an untracked seed while its source changes; wrong types, tracked lets and writes
to lets reject with authored locations and unchanged generated output. Evidence:
`build/dec26-three-hour/typed-component-bindings-final.log`. The same test and
client runner cover typed signals and immutable bindings; no duplicate runtime
harness was added. Collections retain their prior annotation gate.

**B045/B335 JSON-check setup — qualified bounded increment:** Contributor
resumable JSON checks no longer bootstrap router, site-build or module-check
commands. Existing compiler/binding checks remain fresh; ordinary text/site
checks and actual builds keep their conservative setup. The existing JSON
proof asserts actual executed command traces. Evidence:
`build/dec26-three-hour/contributor-json-preparation.log`; no timing comparison
or dependency precision claim is made.

**B084 component/context type feedback — qualified:** Preserve existing prop/callback admission while naming the
component, prop and expected/received value or fn signature at the authored
argument; missing props should point to the invocation. Reuse the existing
source/type metadata and diagnostic schema. Focused checks pass in `build/dec26-three-hour/component-context-feedback.log`.

**B001/B085 targeted Learn preparation — qualified bounded increment:** Add contributor-only
identity selection to the existing curriculum exporter, retaining full-topic
numbering and exact source packages. Selected batches must be explicitly
partial and rejected by full-site publication. Reuse current Goose AST/context
metadata and standard orchestration; no new catalog, source snapshots, consumer
SDK dependency or third-party package is introduced. Awesome Goose/Goose Index
supply no compatible replacement for this project-specific source map.
`tests/learn_example_projects.py` passes default/selected package checks, stable
numbering, exact archives, unknown-selector and publication guards. Six current
source groups prepare as three real apps and three source bundles with the
local SDK; new --from copies then pass current-directory JSON check/build.
Evidence: `build/dec26-three-hour/learn-selected.log`, `learn-current/manifest.json`
and `consumer-examples.json` in that same output directory.

**B084 focused-test argument feedback — qualified bounded fix:** Multiple
selectors previously executed the first matching legacy group and ignored
extras. They now reject before spawning work; unknown selectors retain their
existing no-execution behavior with a concise usage error instead of a stack
trace. A lightweight executor spy checks modern/legacy/default dispatch without
running their tests. Evidence: `build/dec26-three-hour/runner/before.json` and
`after.log`; no affected-test inference or new selector catalog is supplied.

**B045/B084 contributor wrapper chatter:** Normal guide-generator counts are
suppressed when gsxc prepares its embedded payload; direct gsguide still reports
its result, and bootstrap/error stderr remains visible. This removes repeated
unrelated status from source repair loops without changing installed compiler
queries or suppressing diagnostics. Warm source-query output is checked under
`build/dec26-three-hour/guide-source-*`. No SDK repackaging is needed for this
unshipped contributor-wrapper adjustment.

**B001/B085 source-bundle context — qualified metadata increment:** Prepared
packages and READMEs now retain their primary teaching source and declared
profile/context. Two selected standalone bundles successfully lower with the
packaged SDK using those exact working files; no host execution is claimed.
Evidence: `build/dec26-three-hour/learn-profile-context/context-checks.json`.
App/native/source-only commands still come from actual qualification, not a
metadata label. ZIP determinism now repacks already-verified workcopies instead
of compiling identical projects a second time.

**B082/B084 native configuration feedback — qualified bounded increment:** Project-root JSON
checks should retain bounded native compilation/execution details for a failing
build.goose rather than only an exit status. Reuse the existing UTF-8-safe
native log reader and unclassified record; preserve null GSX provenance and
normal text/build behavior. Compile/trap cases and the existing UTF-8 truncation, source-rejection and
positive checks pass through the same project-check harness. Evidence:
`build/dec26-three-hour/config-json-final.log`. No new build-definition contract
is added.

**B084 duplicate-binding source repair — qualified:** ordinary duplicate signal
or component-prop-shadowing declarations can reuse their actual initializer
position instead of returning a null location. Ref declarations with no trusted
initializer retain the existing fallback; no position or classification is
invented. The existing feedback lane passes two focused rejection cases, CRLF/Unicode
positions and prior-output preservation. Evidence:
`build/dec26-three-hour/duplicate-binding-feedback.log`.

**B011/B082 resumable ref delivery — qualified bounded fix:** Actual SDK preview found a
404 for bindings.js: the resumable builder staged the compile closure only
inside generated/, while its native host serves fixed top-level binding names.
The source fix stages matched served JS, fingerprints the closure, repairs
cached compile assets and retires the two served files after last-ref removal.
The host's existing allowlist is reused. Failure evidence:
`build/dec26-three-hour/sdk-live-debug.json` and `sdk-live-ref.log`.

The source and packaged SDK cache-lifecycle checks pass. The local candidate
`0.1.0-dev.dba15ad08a16` also passes actual HTTP activation, exact served binding
bytes, SSR no-write resumption and focus/blur/deferred-event checks in Chromium
and Firefox. Evidence: `build/dec26-three-hour/ref-assets-source.log`,
`ref-assets-sdk.log` and `sdk-live-ref-fixed.json` in that same directory. The
owned5590 preview is stopped. Installed defaults, website downloads and main5575
are unchanged; this does not qualify every application profile or a release.

**B335 aggregate test duplication — qualified bounded fix:** The release-core
selector scheduled one identical action-prefix rejection twice. Reuse the
existing default-suite exact-command deduplication for aggregate dispatch,
retaining order and distinct arguments. The existing executor spy checks the
result without running the battery. Evidence:
`build/dec26-three-hour/runner/release-duplicates-before.json` and
`release-deduplication.log`; no dependency inference or coverage removal.

**B009 nominal imported-record annotations — qualified bounded increment:** Reuse the existing
imported record registry for optional signal/component-let annotations, matching
already-admitted imported record values and prop types. Preserve nominal
identity, profile guards and runtime layout; extend the existing typed-binding
proof rather than adding another runner. Awesome Goose and Goose Index were
consulted; reuse Gandr's compiler registry, with no new library or type system.

The existing typed-binding proof passes native/O2 updates, immutable values,
nominal mismatch/output preservation and private async-view matching checks.
Evidence: `build/dec26-three-hour/imported-record-annotations/final-focused.log`.
The broader B009 parent and collection-profile restrictions remain unchanged.

**B045/B084 selected-entry plan accuracy — qualified bounded fix:** Correct the existing
asset-stage description to use build.goose's selected entry and the actual
output root. The previous hard-coded App.gsx/assets paths misdescribed copied
Learn projects. Reuse the existing plan test with one nondefault entry; no new
plan schema, build behavior or dependency selection is introduced.

The existing plan fixture now selects Entry.gsx and passes cold/warm equality,
truthful project-relative artifact paths and no app/Wasm artifact generation.
Evidence: `build/dec26-three-hour/plan-selected-entry-before.log` and
`plan-selected-entry-final.log`. The command's format/version and actual build
execution are unchanged.

**B084 direct-member feedback slice — qualified source increment December26:** A confirmed direct record
member assignment currently receives ref-method guidance. Preserve rejection
and improve its source-backed owner/draft repair wording in the authorized pickup;
see B084 and `build/dec26-three-hour/remaining-feedback/qualification.json`.
No member-write admission or new release requirement is adopted.

The authorized follow-up now reports the direct-member restriction at the
actual target, with a conditional writable-owner/draft repair and readonly
prop/memo reminder. Existing source-position/output-preservation checks and
native/Wasm selected-record regression pass. Focus/blur admission and unsupported
method feedback remain unchanged. Evidence:
`build/dec26-b084-member-writes/qualification.json`. The prior SDK and its
three-hour qualification remain frozen; broader B084 work stays partial.

**B084 prop/context getter-call provenance — qualified source increment:** Retain prop/context getter-call
rejection locations and reuse trusted call-node positions where needed. Preserve
value-read semantics and reuse the existing reactive-diagnostic test lane.

The existing value-call errors now retain their authored call/read positions
without new codes or getter semantics. The reused diagnostic test passes bare
value/callback controls, zero/nonzero-argument rejection, included CRLF/Unicode,
text/JSON parity and source/output preservation. Evidence:
`build/dec26-b084-value-call-locations/qualification.json`. No SDK/site/browser
rebuild was run for this two-guard correction. B084 stays partial. Next proposed
pickup: B085, include both completed diagnostic repairs in the next SDK batch
and verify project-root JSON delivery.

**December26 authorized small batch — qualified bounded increments:** B084 record-initializer
feedback (type/count/duplicate source context), B084 typed-expression locations,
and B085 one SDK package with the completed diagnostic fixes and focused public
JSON checks. Reuse current type/node metadata, existing tests and native package
commands. Awesome Goose and Goose Index were consulted; no new parser, type
system, dependency or broad test/publication campaign is indicated.

Both B084 slices pass existing exact-message/location/output-preservation lanes;
record initializers retain nominal type/count/duplicate validation and typed
expressions retain their prior operator rules. The imported-enum record native/
O2 regression passes. One local SDK batch is being qualified under
`build/dec26-feedback-batch/`; no individual repair triggers a separate package.

B085 delivery now passes one batched SDK archive/manifest, isolated managed
installation, installed project-root JSON feedback/recovery and matched guide
identity. The batch is `0.1.0-dev.b0d16c06de37`; consumer PATH excludes
Python/Node. `build/dec26-feedback-batch/qualification.json` records the exact
scope and hashes. Prior SDKs/defaults, main website and immutable results are
unchanged; B084/B085 remain partial. Next proposed pickup: B084 source feedback
for unknown record-member names, using the same registry and authored member
positions without changing admission.

**December26 B084 — unknown record-member feedback in progress:** use the existing
record registry and trusted member-name tokens to identify the record, missing
field and available fields at authored reads/initializers. Preserve type rules
and generated output on rejection; extend the existing diagnostic test lane.
Rechecked Awesome Goose and Goose Index; reuse Gandr metadata/error helpers,
with no new dependency or spelling-suggestion engine.

**December26 B084 — unknown record-member feedback qualified:** shared record
lookup reports the authored record/field and available names. Member reads
(including nested/async and imported records), initializer names and direct key
members supply trusted source nodes; ordinary expression positions stay intact.
The reused callback diagnostic lane passes positive controls, exact CRLF/Unicode
locations, an included child, text/JSON parity and retained output. Evidence:
`build/dec26-b084-unknown-members/qualification.json`. No SDK/site rebuild or
admission change. B084 remains partial. Next proposed pickup: **B084 draft-path
feedback**, preserve field-token provenance for unknown members in owner update
paths, with one focused output-preserving diagnostic check. Not started.

**December26 B084 authoring batch — in progress (authorized larger pickup):**
prioritize draft source/field/type feedback, indexed access guards (including a
reproduced enum-index compiler bounds error), non-record member feedback, async
mutation types and unknown offline-guide recovery. Independent CLI review found
option guards already covered, so no redundant validation is added. Reuse one
compiler bootstrap and focused table-driven checks per changed family; no
browser/sanitizer/full-suite/site campaign. Existing ecosystem review favors
current parsing/type metadata and error helpers over an added dependency.

The same authorized batch also takes **B004/B009 integer multiplication
assignment**: standard `*=` for staged signal writes, synchronous owner drafts
and mutable async integer locals/leaves. Reuse the existing `+=`/`-=` AST,
readiness and copy-on-write path. No divide/modulo compound assignment or new
overflow/ownership contract. One small sync trace and one async native/O2 trace
will check queued-target reads, awaits and retained snapshots; no broad campaign.

**December26 larger authoring batch — qualified bounded increments:** completed
B084 owner/draft source, path and RHS feedback; list/index/non-record diagnostics
including the enum-index crash repair; mutable async scalar/field expected types;
and offline-guide unknown-topic recovery. Focused compile tables and the reused
offline-guide check pass. B004/B009 `*=` now shares existing staged arithmetic,
await readiness and record COW. One combined sync/async native/executed-O2 trace
checks queued reads, sequential draft writes and snapshots, with simple
noninteger rejection controls. Catalog/source/reference docs are wired for the
next normal site generation; no site refresh, SDK rebuild or full-suite run.
Evidence: `build/dec26-authoring-batch/qualification.json`. Parent backlog items
remain partial. Next proposed pickup: **B085 batched delivery**, package the
completed source increments together at the next SDK checkpoint; not started.

**December26 B085/B045 — delivery and test-cost review in progress:** authorized
pickup packages the completed source increments once into a fresh private SDK,
with focused installed behavior checks. In parallel, inspect runner/companion
duplication and repeated setup in recent diagnostic/arithmetic tests. Remove
only proven redundancy; preserve distinct ownership, codec, source-location and
native/Wasm behavior. Line count alone is not a reason to drop coverage. No
full-suite/browser/publication campaign or global SDK replacement is implied.

**December26 B085/B045 — qualified delivery and test-cost reductions:** private
SDK `0.1.0-dev.b42fc1f44a2f` passes exact inventory/archive, isolated managed
install, public project-root `*=` check/build and new member/index/guide feedback
without consumer Python/Node. Native ELF/Wasm artifacts and source proofs are
retained. The review removes three repeated launcher-preparation calls and one
Wasm build overwritten before use; distinct guards/runtime checks remain and
focused tests pass. Existing runner deduplication needed no new patch. See
`docs/design/test-scope-review.md` and
`build/dec26-delivery-and-test-review/qualification.json`. No global SDK pin,
main site, remote publication or full-suite change. B085/B045 remain partial.
Next proposed pickup: **B084 async mutation path provenance**, carry trusted
member offsets through mutable record writes so missing async fields identify
the exact authored member; keep existing type/ownership rules. Not started.

**December26 continuous development — B084 async path provenance in progress:**
Toby authorized ongoing development until stopped, with proportionate checks and
no per-item approval pause. Preserve each async mutable-path token rather than
reconstructing offsets from concatenated names; reuse record lookup/context.
One extension to the existing async feedback table will cover missing nested
fields and a non-record intermediate. Parallel work investigates bounded editor
completion and direct literal-zero arithmetic feedback before admission.
Both ecosystem directories were rechecked; prefer existing compiler metadata.

**B084 continuous batch — source feedback passed:** precise nested async mutation
member locations, invalid intermediate-field types, duplicate parameter/local
names and unknown mutable targets pass the reused async-feedback table. One
existing multiplication/COW trace checks the altered parsed-path representation.
Next in this same authorized continuous run: bounded local-record constructor
completion (B312), subject to validated parser/metadata boundaries. No per-item
approval pause or package/browser campaign is needed.

**B312 continuous increment — local constructor fields qualified:** existing
field completion now resolves declared local records through fresh parsed
metadata, preserves full-token UTF-16 edits and omits supplied fields. The reused
LSP field-completion test passes the small local addition plus existing imported
controls. Generated/private imported-record names cannot become local candidates;
struct declaration bodies are excluded. Evidence:
`build/dec26-continuous/editor-stage/qualification.json`. Broader editor recovery
and variable-member inference remain open. B084 enum spelling feedback also
names available variants at source in default/async expression checks.

**Continuous B084/B009 source safeguards qualified:** literal-zero division/
remainder feedback now points at the source divisor before the same downstream
Goose failure; dynamic arithmetic is unchanged. Enum spelling errors list
qualified variants. Reproduced duplicate local enum type/member declarations
now reject at the repeated token via the existing enum validator; ordinal order
and imported M008 behavior remain. Existing small diagnostic tables pass; no
new test harness/package/browser campaign. Evidence: continuous `zero-stage`
and `enum-declarations` receipts. Continuing with known imported-enum completion.

**B312 continuous increment — qualified imported-enum completion passed:** source
queries now offer registered variants for exact `alias::Enum.prefix` contexts,
with UTF-16 edits and `EnumMember` kinds. Unknown aliases/private server modules
produce no candidates. Two cases reuse the existing field-completion protocol
fixture; no new protocol harness or SDK/browser work. Unqualified local enum
completion remains open. Continuing with declaration/prop repair and navigation.

**B084 continuous increment — record declaration provenance passed:** duplicate
record/field names and unsupported field types now identify the actual token
and authored names. One case each extends the existing diagnostic table. Local
field nodes keep their declaration positions; no type/layout change. Unknown
component prop/callback feedback was audited and already has GSX002 locations
and supported-prop hints, so no redundant implementation was added. Continuing
with imported-enum hover/definition using validated metadata (B312).

**Continuous B084/B001 repair access — in progress:** anchor an unknown callback
handler at its actual expression (same null code/message). Register four existing
small repair cards (GSX002, R003, M023, M024) in the embedded catalog so the
compiler can answer common emitted codes offline. Reuse existing Markdown and
guide generator; no new guide framework or prose campaign. One callback-table
case plus the existing offline card check will cover the change.

**Continuous B312/B084/B001 increments passed:** imported enum type/variant
hover and definition use validated origins and exact source token ranges;
private/local-untracked origins stay hidden. The existing navigation fixture
covers two added cases. Unknown callback errors have source provenance. Four
existing repair cards are available offline, with eleven topics passing the
standalone compiler query check. Prior SDKs remain immutable; continuing with
enum references and callback declaration provenance without a package campaign.

**Continuous source increments passed:** B312 variant references reuse the
analyzed GSX closure and existing bounds/deduplication; optional imported
declarations work. B084 duplicate callback names retain source positions.
B009/B084 enum-record collisions reject at the second declaration, matching the
pinned Goose namespace rule and existing imported guard. Existing small tests
pass; receipts are under continuous `enum-references-stage`, `prop-feedback-stage`
and `type-collisions`. Continuing with bounded imported-call signature help to
show declared types while authoring; no next-item approval pause is required.

**B312 signature help — in progress:** add standard parameter hints for complete
parsed imported-helper calls using existing signature metadata and native worker
lifecycle. Source scanning counts only top-level argument commas; records,
strings and comments stay nested. Parameter labels use dynamic arity-sized
storage and UTF-16 label ranges, with private/unknown functions returning null.
The existing imported-completion protocol helper is parameterized, not copied.
One five-argument/record-comma positive and one unknown-alias negative will cover
the new method; incomplete-call recovery and variable inference stay open.

**B312 record outlines — in progress:** use authored record declaration origins
to show local structs and fields in the standard document outline, alongside
component functions. Imported structs stay in their own file. Reuse the existing
outline protocol fixture for one populated record and imported exclusion; no
application code or state schema change.

**B312 authored record outlines passed:** struct and field symbols now accompany
component functions with exact source locations and field container names. The
existing framed outline test passes populated/unsaved/imported-exclusion cases.
Continuing with known local enum variants using the same completion metadata;
unknown local names remain empty. No second editor parser or runtime is added.

**B312 parameter hints/local enums qualified; test waste reduced:** imported-call
signature help passes its five-argument/record-comma and unknown-helper checks
after correcting the worker payload classifier. Declared local async enums now
share exact-name variant completion, with existing UTF-16 edits. The native
record outline also passes. Receipts are under continuous `signature-help-stage`,
`local-enum` and `record-outline`. M020/M022 tests now seed one valid baseline
instead of four (three fewer compiler invocations), retaining distinct rejection
and preservation checks. Continuing with local-record constructor navigation.

**B004/B009 authoring punctuation — in progress:** accept an optional final comma
in ordinary call argument lists and async/component parameter declarations,
matching the pinned Goose syntax and existing record/array literals. Reuse the
existing typed-local test to compare emitted code against the no-comma form;
this is parser-only convenience, with no arity/type/runtime rule change.

**B004/B009 optional final commas qualified:** async/local/imported calls and
async/component value parameters now accept a trailing comma. Generated typed-
local code remains identical to the no-comma form; existing native/O2 execution,
component typing and imported signature-help checks pass. Pinned Goose accepts
the same ordinary syntax. No additional runtime or arity policy is introduced.
Continuing with local constructor navigation and scoped signal/let outlines.

**B312 local constructor navigation/scoped outlines — in progress:** constructor
type/field hover and definitions use retained authored-record declarations,
including included GSX files. Initializer keys map by field name, so reordering
does not misidentify the target. Signal and immutable-let outlines retain their
component container and name span. Two existing native LSP fixtures cover the
new behavior; variable-member inference and callback outlines stay open.

**B312 local navigation/scoped outlines passed:** authored constructor types and
reordered initializer fields navigate to the exact retained declaration in an
included GSX file. Component signal/let outlines distinguish variables/constants
and retain container names. Both existing framed protocol fixtures pass; an
incorrect test-only let column was corrected from 9 to its authored UTF-16 8.
No application generation, workspace type inference or separate editor parser.
Continuing with async declaration outlines using the parsed profile metadata.

**B312 async outlines/editor wiring — in progress:** expose same-file declared
async/shared helper functions through the existing outline, using their parsed
name spans instead of a new scanner/table. The thin VS Code adapter now maps
signature hints, enum member completion kinds and struct/field/signal/let symbols
with container names; its native-backed provider test passes. Local async outline
requests reuse the existing profile fixture. Incomplete-call recovery remains a
separate B312 requirement because current signature selection depends on parsed
CALL nodes; no parallel expression parser was introduced.

**B312 thin editor mappings passed:** the existing native-backed adapter test
now covers signature hints, enum completion kind, and component/record outline
kind/container mapping. Source triggers include qualified `.`/`:` contexts.
No new language logic is in the adapter. Editor README scope claims were aligned
with actual references and profile support; installed VSIX/SDKs remain unchanged.
Async function outline checks are running against the updated compiler.

**B312 async function outlines qualified:** exact parsed async/helper/capability
name spans now supply same-file function symbols in standalone/profile inputs.
The existing profile fixture passes, including exclusion from the separate
component document and unchanged overlay/private-code checks. Evidence:
`build/dec26-continuous/async-outline/qualification.json`. Continuing with
call-name hover/definition in async inputs only, avoiding component callback
shadowing or speculative variable/member inference.

**B312 declared async call navigation — in progress:** hover and definition on
known async/helper call names in successfully parsed async function inputs reuse
the actual parameter/type and declaration origin table. Component inputs retain
their existing callback resolution; only function inputs use this new query.
The existing profile fixture adds one async call and a parameter-token negative.

**B312 declared async call navigation passed:** exact async call names expose
parameter/result signatures and retained declaration locations. The existing
profile fixture passes one real `loadPair` hover/definition plus a parameter-
token negative and prior profile/privacy controls. Source evidence: continuous
`async-navigation/qualification.json`. Continuing B084 with deterministic
visible-binding hints for unknown names, reusing current environments and the
existing small diagnostic tables; no fuzzy suggestions or new type checker.

**B084 scope hints/unreachable positions qualified:** unknown binding errors in
default and async values now list up to sixteen actual scope names without
fuzzy guessing or changed error codes. Unreachable async statements use the
statement span. Existing small tables pass exact hints/locations and retained
output checks; the null-code test rule now permits the intended hint for just
that case. The import-identity test also reuses its prepared compiler after one
launcher call (instead of nine), with explicit async runtime-root environment;
all its original location/source/output checks pass. No broad test campaign.

**B312 explicit record annotation navigation — in progress:** retain the final
nominal type token in component signal/let annotations and use existing local/
imported declaration metadata for hover/definition. Qualified aliases and
primitive types do not become record hits. One local let and one imported
signal case reuse the existing CRLF/Unicode navigation session. No variable
inference, async-local annotation expansion or new type representation.

**B312 explicit record annotation navigation qualified:** local lets and imported
signals navigate from their final nominal type token to retained declarations.
The existing source-backed navigation fixture passes qualified whitespace/
Unicode line-comment spans and alias/primitive negatives. Record type IDs are mapped
to import-table indices before using the existing response formatter; no alias
or variable-member inference is invented. Evidence: continuous
`type-annotation-nav/qualification.json`. Continuing priority-ordered core work
with the same focused-check policy; SDK/site publication remains batched.

**B084/B004 shared code block comments — in progress:** match pinned Goose's
ordinary/nested `/* ... */` code trivia, with the formatter's depth-256 bound
and a located unterminated-comment error. Markup text and quoted strings keep
their existing handling. Imported function bodies retain their existing raw
comment scanner/M005 authority through explicit token mode. One model-equivalence
variant and one unfinished-comment case extend existing tables; check the
canonical M005/M006 import fixtures without a full runtime campaign.

**B084/B004 code block comments qualified:** the shared lexer accepts ordinary/
nested comments with a depth-256 bound and opening-delimiter errors. Generated
model bytes match an unmodified control; existing native/O2 execution passes.
Editor trivia and parameter counting skip nested comments, and canonical import
fixtures retain M005/M006 with unchanged prior output. Component names use their
actual token after comment trivia, verified by the existing outline test. The
signature case now has a sixth parameter so clamping cannot mask an inner-comma
bug. Source grammar does not add empty JSX comment containers. No new runtime
API, full-suite, SDK/site publication or benchmark pass. Next bounded B084 work
is actual tag/attribute name spans after trivia, staged separately.

**B084 tag/attribute token provenance — in progress:** capture the actual next
name token after spaces/comments, replacing raw pre-trivia positions. The
existing GSX002 check had asserted the whitespace column before `wrong`; it now
uses the actual identifier. Two existing-fixture additions cover a spaced tag
and a Unicode-comment-separated prop. The table prepares the compiler once
instead of invoking its launcher for every query.

**B084 token provenance and helper-test cost improvements passed:** tag/prop
errors now point at the actual name token after trivia; existing CLI/LSP tests
pass. The B225 table uses one launcher for seven queries. Twelve quoted marker
programs are one helper containing all twelve strings, removing 22 subprocess
calls while retaining malformed/capability, native/Wasm and preservation checks.
The changed feature group passes. Source/evidence: continuous `tag-provenance`
and `helper-test-cost`. Next B084 slice is located unsupported intrinsic attrs
and a direct className-to-class hint; no additional attribute alias is admitted.

**B084 intrinsic attribute feedback qualified:** unsupported names point at the
authored attribute, with included-file Unicode provenance. `className` gets a
plain `class` repair hint while retaining the same error/null code. The existing
feedback fixture passes source and prior-output checks. Evidence: continuous
`attribute-feedback/qualification.json`. Continuing with explicit async operand
types; no new CSS API or spelling alias is admitted.


**B084 async operand feedback qualified:** unary/binary and conditional errors identify their operator and received types. Four existing-table rows pass source/output preservation checks. No type or evaluation rule changes.


**B004 checked division/modulo qualified:** signed native and O2 Wasm values
match pinned Goose, including its nonnegative modulo convention. Dynamic zero
and MIN/-1 pairs fail INVALID before arithmetic; a held sibling token rejects
after failure. Literal-zero diagnostics and helper exclusion preserve generated
output. Evidence: continuous `async-division/qualification.json`. One shared
Wasm stdout runner is reused; no browser/site/SDK campaign. Next B312 increment
is actual async local type-token navigation using retained parser spans.

**Test-cost cleanup retained:** the async compiler table now prepares its compiler
once instead of calling the launcher for each of roughly35 compiles. All34 CLI
checks plus the native/Wasm capacity trace pass; no distinct cases were deleted.
The next editor increments reuse existing LSP conversations rather than adding
a process/session harness per query.


**B312 async record navigation and function hints qualified:** typed local
record names navigate to actual declarations, with primitive/variable negatives.
Same-file declared calls show actual named parameters; ordinary CALL nodes now
retain trusted name spans so the shared scanner can find them. One existing LSP
conversation covers both increments and outside-argument negatives, while the
existing imported signature fixture remains green. Evidence: continuous
`async-type-nav` and `async-signature` qualifications. No new session harness,
runtime build, SDK/VSIX publication, workspace inference or recovery parser.


**B084 declared-call feedback qualified:** unknown calls now list eligible
existing function declarations while retaining message/code/location. The
feedback table and a shared/server privacy case pass; private/current/imported
names stay absent, and previous output is untouched. The privacy group also
prepares its compiler once. Evidence: continuous
`binding-call-hints/qualification.json`. Continuing editor record-signature
navigation and same-file function references using existing AST metadata.


**B312 signature type/navigation and local references qualified:** record
parameter/result names reuse the existing origin lookup; function references
honor declaration inclusion and exclude parameter tokens. The same standalone
LSP conversation passes both increments with no application outputs. B084's
ordered-enum error now names its operator/type; one existing-table row passes.
Evidence: continuous `signature-type-nav`, `async-references` and
`binding-call-hints/ordered-check.log`. Next bounded increment is retaining
inline-enum origins for existing navigation formatters, without changing enum
runtime values or inference.


**B312 standalone inline-enum origins qualified:** type/member hover and exact
member definitions/references pass after a same-line Unicode comment. The enum
declaration keeps its own saved origin rather than the last member's origin;
unqualified NAME spans do not overwrite qualified token spans. Evidence:
continuous `async-enum-origin/qualification.json`.


**B099/B312 inline-enum ownership and visibility qualified:** the accepted-before
shared `Secret.hidden` repro now rejects at its source, retaining all previous
output. A public shared enum and server-local private use still compile. Shared
enum hover/definition works with a server input, and existing imported record/
enum boundaries pass. Evidence: continuous `inline-enum-privacy` and
`inline-enum-visibility` qualifications. The neighboring privacy table prepares
one compiler for its six cases rather than invoking its launcher six times.
No runtime/codec/export API change. Next bounded editor increment recognizes
inline enum declaration tokens as navigation/reference query origins.

The enum declaration query increment also keeps a bare local variable named
like an enum outside type navigation. Expression type hover requires an actual
enum member-base context; one same-session shadowing negative checks that no
variable type inference is invented.


**B312 enum declaration queries and outlines qualified:** enum declarations can
start hover/reference queries; a bare shadowing variable stays outside type
navigation. Same-file Enum/EnumMember outline items preserve names, containers
and UTF-16 ranges, and the real native-backed thin client maps their standard
VS Code kinds. Existing imported/local completion and shared/server public enum
completion pass through the common visibility helper. Evidence: continuous
`enum-declaration-nav` and `enum-outline` qualifications. No new session harness,
SDK/VSIX packaging, browser campaign, workspace index or rename. Next bounded
editor increment is async function let/var outlines using existing name spans.


**B312 function-local declaration outlines qualified:** let constants and var
variables retain function containers and actual source ranges, including nested
branch declarations. The existing profile conversation and native-backed thin
adapter pass; previous two enum uses and variable-shadowing coverage remain.
Evidence: continuous `async-local-outline/qualification.json`. No new session
harness, runtime data, variable inference or SDK/VSIX publication. Next bounded
B312 work is field navigation from real compiler-resolved record members.

**B312 typed member navigation — qualified bounded increment:** actual
compiler-resolved record MEMBER reads provide hover/definition through existing
local/imported field-origin formatters, including included declarations.
Default, standalone and canonical Records sessions pass; bare receiver tokens
remain outside navigation. Evidence: continuous
`typed-member-nav/qualification.json`. No guessed receiver type, field-reference
engine, runtime graph, schema or installed-tool publication change.


**B082 built-in project defaults — qualified bounded increment:** at Toby's request, projects
without `build.goose` or legacy `gandr.json` select the resumable starter entry
`src/App.gsx` and existing `build/gandr/` outputs. Explicit configuration stays
authoritative, including errors. Reuse the Goose CLI's existing selection and
build pipeline. Focused plan checks and a real native/browser-Wasm build plus
source check pass under `build/dec26-continuous/default-build/`. The Learn guide
covers overrides, deployment environments, extension inclusion and author
requirements, distinguishing current features from B027/B110 design work.
No SDK packaging or site publication.


**B084 built-in property locations — qualified bounded increment:** unsupported
bounded string/list properties in default GSX and async string reads now point
to actual member tokens. Existing `.len` semantics and messages stay unchanged.
The existing GSX/async tables pass authored Unicode/CRLF locations, text/JSON
parity where applicable and prior-output preservation; supported `.len` controls
compile. Evidence: continuous `property-locations/qualification.json`.
No runtime change, new syntax, package or separate test harness.


**B084 focused test-cost follow-up:** the ten-case diagnostic context table now
prepares its compiler once before capture. All source, repair-guide, invalid
UTF-8 and included/imported provenance assertions remain and pass. New built-in
build-plan rows also reuse the prepared CLI; the separate cold-launcher trace
retains its preparation coverage. See `test-scope-review.md`; no broad suite.


**B312 function parameter outlines — qualified bounded increment:** exact parser
name positions now support parameter Variable items under their containing
same-document function. The existing native profile checks an actual parameter
range and the thin editor checks its standard kind/container mapping; both pass.
Evidence: continuous `parameter-outline/qualification.json`. No guessed span,
name inference, runtime/frame metadata, schema or SDK/VSIX publication change.


**B312 counted/ranged loop binding outlines — qualified bounded increment:**
actual for-binding tokens now produce function-contained Variable items.
The existing native session passes its exact UTF-16 range after a non-BMP
comment; the bare enum-shadowing variable negative retains its true token.
Evidence: continuous `loop-outline/qualification.json`. No while binding,
separate test harness, runtime loop or frame/schema change is added.


**B082 CLI output styling — review recorded:** Toby asked for a Goose library
that could support Vite-like build output. Actual goose-ansi/goose-terminal
APIs and licenses were inspected after consulting both directories; prefer
assessing goose-ansi for one native presentation layer with plain logs,
NO_COLOR, untouched JSON and deterministic plan stdout. No adoption or toolchain
compatibility claim yet; see the ecosystem review and B082 note.

The subsequent B082 clarification prioritizes in-place progress/spinner frames.
Prefer assessing goose-terminal for that goal; the earlier goose-ansi preference
was color-only. This does not yet adopt either package or request a full-screen
TUI/keyboard framework.


**B312 local record declaration queries — qualified bounded increment:** local
record/field declaration tokens now start hover/definition through existing
origins, alongside constructors, annotations and typed reads. Current-file and
exact-token guards avoid variable-name inference. The existing standalone
conversation passes; evidence: continuous
`record-declaration-nav/qualification.json`. No runtime/schema or new harness.


**B110 project-local tools and non-executing installs — accepted requirement:**
Toby wants project-local bins, with installation restricted to fetch/verification/
unpacking. No dependency lifecycle hooks, auto-builds/generators or version probes;
compile/run are explicit later steps. Goose fetch/build primitives are the
foundation, not an npm-style executable installer. Configuration syntax remains
open. SDK bootstrap installer execution is a separate documented trust boundary.
See B110 and build-integrations; the terminal output implementation is qualified
below.


**B082 goose-terminal progress — qualified bounded implementation:** explicit
adoption pins the unchanged pure-Goose v0.1.0-alpha.1 core with Apache-2.0
LICENSE/NOTICE. Native CLI build/dev stages now drive stderr progress/activity
frames and styled completion, retaining plain redirected/TERM=dumb logs,
NO_COLOR and untouched machine JSON/plan stdout. A real PTY native/Wasm starter
build plus failure/output-retention and machine-mode checks pass alongside the
small renderer probe. Evidence: continuous `terminal-output/`. The distribution
recipe includes the module, but this checkpoint does not package/install a new
SDK or refresh the website. No new installer hooks or full-screen UI engine.


**B312 explicitly typed declaration hover — qualified bounded increment:**
parameter names and annotated let/var names show their already-checked declared
types in supported function inputs. Actual token bytes/positions retain nominal
identity. Two existing-session positives and existing ordinary-read, inferred-
name and primitive-keyword negatives pass without application artifact emission.
Evidence: continuous `declaration-type-hover/qualification.json`. No general
variable inference, value-reference engine or runtime/schema change.

**B001 async illustration clarity — qualified source increment:** placeholders
now carry visible labels, the early shell says Static HTML, and captions explain
the cumulative Sent/Page views. Timing is unchanged. The existing focused
Chromium/Firefox fixture passes; evidence: continuous
`async-dispatch-review/clarity-browser.log`. This is not a live-site refresh.

**B084 control-flow type feedback — qualified bounded increment:** async/pure
helper `if`, async `while`, and counted/ranged `for` checks report expected and
received types. Each bad bound points at its expression. Six added rows reuse
the existing CRLF/source-location/output-preservation table and its valid
control; evidence: continuous `control-flow-feedback/check.log`. No runtime or
admission change. Next proposed B312 slice: completion from explicitly typed
component record props, subject to a bounded scope/recovery audit.

**B312 record-prop field completion — qualified bounded increment:** the
containing component's declared prop type drives existing nominal field
completion. Local/imported records, Unicode edits and scope negatives pass in
the existing native conversation. Closed-body and conservative callback guards
exclude uncertain scopes. The canonical Records example includes the prop form.
Evidence: continuous `record-prop-completion/`. No local-variable inference,
general incomplete-body recovery or installed-tool update.

**B084 missing-return feedback — qualified bounded increment:** the existing
async/pure helper guards now name the function and declared nominal result
type. Two rows in the same type-feedback table pass alongside earlier cases;
evidence: continuous `control-flow-feedback/check-final.log`. The old scalar-only
description is removed; return analysis and accepted programs are unchanged.
Next proposed work is the next bounded B084 source-feedback gap, rather than
general parser/type recovery.

**B312/B084 component parameter tokens — qualified bounded increment:** retained
prop name positions drive component-contained Variable outlines, declaration
hover and duplicate-header diagnostics. Existing outline/diagnostic checks pass
exact Unicode positions, unsaved rename and retained exclusion behavior.
Evidence: continuous `component-parameter-tokens/`. No new syntax, runtime
state, application build or extra test harness.

**B084 default conditional feedback — qualified bounded increment:** separate
boolean-test and branch-type errors name the expected/received types through
the existing formatter. The two existing rejection rows and valid control pass
text/JSON, included-file Unicode locations and prior-output preservation.
Evidence: continuous `default-conditional-feedback/check.log`. No admission,
dependency-mask or runtime change. Next proposed B312 slice: nominal record
navigation from explicit component prop annotations.

**B312 component record annotations — qualified bounded increment:** retained
final type-name tokens for ordinary component props reuse local/imported
record hover and definition targets. Two cases in the existing field session
pass, including qualified comment/CRLF trivia. Record-prop completion still
passes with a generic callback header. Evidence: continuous
`component-record-annotations/` and `record-prop-completion/check-final.log`.
No inference, new syntax, runtime behavior or installed-tool update.

**B084 conditional class feedback — qualified bounded increment:** invalid
class-array items have source locations; non-boolean conditions name the class
and expected/received types. Two rows plus the valid control pass in the existing
source/JSON/text/output-preservation table. Evidence: continuous
`class-feedback/check.log`. Class generation and publication stay unchanged.

**B084 boolean attribute feedback — qualified bounded increment:** errors name
the actual attribute and received type, fixing `required` being reported as
`disabled`. Quoted attribute literals now retain their own token position.
The numeric required and quoted disabled cases pass in the existing diagnostic
table with included-file Unicode/text/JSON and prior-output checks. Evidence:
continuous `boolean-attribute-feedback/check.log`. No HTML coercion or runtime
change. The existing record-field selector now includes its previously
unregistered completion conversation and shares one compiler preparation;
the executor-spy check passes without running an aggregate suite.

**B312 checked record receiver hover — qualified bounded increment:** accepted
MEMBER field identities supply the direct receiver's nominal record type.
Exact current-file NAME spans and a single resolved owner guard the query.
Two local/imported positives pass in the existing session, retaining empty
variable definitions and quoted/comment exclusions. Evidence: continuous
`record-receiver-hover/check.log`. No new inference engine or application build.

**B084 component-side async arguments — qualified bounded increment:** shared
nominal M023/M024 messages now cover known component signal/helper calls with
their own argument/call locations and offline repair links. Two cases pass
against a real valid output baseline; original function-file provenance and
standalone cases remain. The table prepares once and reuses the native compiler.
Evidence: continuous `component-async-feedback/check-final.log`. No conversion,
implicit await or runtime change. Next proposed B084 step is unknown async-view
function names, which still report a misleading argument-count failure.

**B084 unknown component-side function names — qualified bounded increment:**
missing async-view calls identify their name/token and list up to sixteen
available names, excluding capabilities, actions and private server helpers.
Two existing-table rows pass, including public/private server-name filtering
and retained valid outputs. Evidence: continuous
`component-function-hints/check.log`. Calls still reject; no fuzzy repair or
additional call admission is introduced.

**B312 nominal enum annotation navigation — qualified bounded increment:**
retained component/function annotation spans reuse enum origins/visibility for
hover and definition. Imported component-prop and local async result annotations
pass in existing conversations, alongside record receiver hover and the bare
variable negative. The canonical Records example includes an enum-typed prop.
Evidence: continuous `enum-annotation-navigation/`. No new inference or syntax.

**B084 return-valued flush type feedback — qualified bounded increment:** errors
identify the target signal and expected/received types at the final expression.
Two existing-table cases cover numeric and owned-text targets. The existing
native/executed-Wasm return-valued flush trace also passes scalar/text capture
and staging behavior. Evidence: continuous `flush-result-feedback/`. No new
conversion, queue semantics or State ABI is introduced. Next proposed B312
slice is references among checked record field reads in the current document.

**B312 checked record field references — qualified bounded increment:** checked
MEMBER tokens return reads with the same resolved field ID in the current
document, optionally with the declaration. Existing UTF-16, deduplication and
response-limit helpers are reused. Two local/imported cases pass in the existing
session, including same-spelled fields, declaration filtering and a non-BMP
prefix. Evidence: continuous `record-field-references/check.log`. Constructor
keys, drafts, declaration-site queries and workspace field indexing remain open.


**B002 reusable output authority — qualified dependency increment:** B054 output
handles and placement markers carry generations. Explicit bottom-up reclaim
requires drained output, detached host ranges and released renderer readers;
replacements reject old handles and permits. The shared conformance fixture
passes 35 native/O2 Wasm checks through `tests/output_lifetimes.py`. This removes
an append-only output constraint; atomic keyed membership, dynamic lifecycle
and the remaining B002 scheduling/store work are still in progress.


**B002 atomic keyed membership — qualified runtime foundation, December27:**
private persistent scratch commits keyed component/output/typed-task membership
once, preserving retained identities and rolling back partial admission on
failure. Retirees cannot reuse paired slots until cancellation and output
teardown drain. Native and executed O2 Wasm agree via `tests/keyed_membership.py`.
Parent initial EOF keeps lifetime authority; cancellation revokes it. Runtime-
sized GSX integration, dynamic lifecycle and async frames remain open.

**B002 client collection flush scopes — qualified increment, December27:**
void/nested and scalar return-valued trailing scopes reuse committed reads and
staged drafts. Results copy before the drain and queue afterward. Executed O2
Wasm verifies exact publications, bool/i64 capture, retained valid drafts after
duplicate rejection, removed-row tails and disposal. Obsolete parser-profile
rejections were removed from the older flush tests. Evidence:
`tests/collection_flush_scopes.py`. Raw borrowed-draft reentrancy, latest and
async/dynamic lifecycle integration remain open; B002 is still in progress.


**B002 row event lifecycle — qualified synchronous increment, December27:**
direct row events register generation-owned onFlush/onSettled callbacks in global
phase FIFO order. Each flush callback publishes independently before the next;
settled callbacks share committed reads and one continuation. Preflight rejects
a capacity-overflowing event before writes, retaining all earlier registrations.
The existing row-state O2 trace checks cross-row order, DOM/effect snapshots,
15-registration preservation and removal/disposal cancellation. Root collection
lifecycle, owned setup cleanup, async child frames and the remaining full B002
scope remain open. Evidence: `tests/row_state.py`; no native collection renderer
or browser-engine claim.


**B002 captured row task completion — qualified runtime increment, December27:**
keyed membership now resolves through captured child/output/task authority,
validating the live parent and all generation identities. Removed-row and old
same-key completions cannot overwrite a replacement; duplicate/disposed
completion rejects. The existing native/O2 Wasm membership trace checks retained
sibling success, replacement pending/success and result preservation. Compiled
GSX child async frames and reactive refresh remain open; this adds no syntax,
transport or separate scheduler. Evidence: `tests/keyed_membership.py`.


**B002 row setup owns scalar cleanup — qualified synchronous increment, December27:**
component onSettled reuses let-handle/cleanup syntax for generation-owned
resources. Scalar arguments copy from the setup snapshot; retained keys do not
reacquire. Normal removal/disposal releases pairs in reverse order before effect
cleanup, while disposal during acquisition immediately releases the returned
handle and suppresses the remaining body. The evolving row-state O2 trace covers
two handles, copied values, reorder/refresh retention, removal and interrupted
acquisition; event cleanup remains rejected. Wider captures, asynchronous child
frames and full B002 remain open. Evidence: `tests/row_state.py`.


**B002 named row callbacks — qualified synchronous increment, December27:**
void zero-argument local functions expand under the row's scalar/prop environment
into event or component setup actions. Nested/repeated calls retain distinct
lifecycle registrations, ordinary queued writes and event capacity preflight.
Recursion reports at its call token with generated output preserved. The evolving
row-state O2 trace covers two-level calls, repeated registration and setup's
protected flush diagnostic. Function values, typed invocation captures, root
collection lifecycle and full B002 remain open. Existing callback/parser/queue
machinery is reused; no library replacement or new syntax is introduced.


**B002 nested row lifecycle — qualified synchronous increment, December27:**
callbacks can register further flush/settled hooks under the same generation.
Settled descendants retain one prewrite snapshot and continuation; flush children
publish separately afterward. Direct-child capacity reserves before callback
writes or acquisitions; overflow skips the body and drains earlier siblings.
The existing O2 row trace covers a deep 15-site tree and callback-time capacity
rejection, while retaining resource cleanup/disposal checks. Nested callbacks
remain unowned, with cleanup restricted to component setup. Compiled row async
Programs, pending Loading views, wider captures and full B002 remain open.


**B002 compiled async rows — qualified bounded integration, December27:**
client collections can own one generated async i64 Program per keyed row, called
with the stable key. Loading keeps unready text empty; ready zero publishes.
The existing task host supplies continuation, cancellation and clock handling.
The focused O2/Chromium trace checks independent completion, retained DOM/order,
prop replacement without refetch, removal/reinsertion, stale entry rejection,
disposal and unhandled failure reporting/cancellation. No new scheduler or
resource syntax is introduced. Reactive refresh, async-row lifecycle/Errored,
streams, stores/async mutation transactions and full B002 remain open.
Evidence: `tests/async_collection_rows.py`; contract:
[async-collection-rows.md](async-collection-rows.md).


**B002 per-row async refresh — qualified bounded increment, December27:**
row event handlers can call the existing statement `refresh(result)`. Invalidation
waits for the normal collection flush; ready content remains visible while
replacement work runs. Repeated queued requests coalesce and superseded Programs
cancel/drain before reuse. The existing O2/Chromium trace checks retained content,
sibling isolation, supersession, late-response suppression, zero replacement and
stale refresh after reinsertion. Invalid targets reject with source locations
and prior output preserved. The synchronous row-state regression also passes.
This reuses the canonical task scope/cancellation and collection publisher;
Awesome Goose and Goose Index were revisited, with no reactive ownership adapter
selected. Reactive argument refresh, async-row lifecycle/error composition,
store transactions and full B002 remain open.


**B002 closure tracking and row errors — in progress, December27:** the
[current checklist](../roadmap/B002.md#current-closure-checklist--december27)
separates seven implemented foundations from six remaining integration tasks.
Row-scoped Errored/retry is the active next increment: reuse canonical safe
FailureInfo projection and row/task generations, without a second scheduler.
Other closure tasks remain open; the full scope is not reduced to the existing
bounded profiles. Only focused checks for changed behavior are planned.


**B002 row-scoped Errored/retry — qualified bounded increment, December27:**
one lexical Errored boundary in each stable-key async row handles projectable
failures using the canonical safe FailureInfo projection. Unrelated Programs
continue; retry retains its fallback until recovery and binds reset authority to
both the row generation and current failed Program attempt. Plain row events
cannot invoke reset; duplicate, recovered, superseded and remounted caps reject.
The existing generated O2/Chromium fixture checks guarded isolation/retry and
keeps an unguarded failure control, plus source-located fallback rejection and
output preservation. The synchronous row-state regression passes. No new
scheduler, callback values or error codec is introduced. Nested row errors,
escalation, async lifecycle composition and the remaining B002 checklist stay
open. Evidence: `tests/async_collection_rows.py` and `.mjs`.


**B002 per-row reactive arguments — qualified bounded increment, December27:**
one direct i64 item member drives each keyed row Program. A changed argument
cancels superseded work while props/results remain one published row snapshot.
Newer queued arguments cannot flash an old candidate; equal results still
publish changed props. Handled failures invalidate readiness for a different
argument, and input repair retains error output until recovery. Async-only
publication advances cached row reads; same-input refresh does not rewrite
unchanged prop DOM. The existing O2/Chromium fixture and synchronous row-state
regression pass. Source buffers/draft rollback retain their existing roles.
Shared cross-row transactions, wider expressions and remaining B002 closure
work stay open.


**B002 async-row state/effects/setup — bounded composition, December27:**
keyed async rows now retain scalar local state, propagate ready async values
through derived memos, and run scalar helper effects after DOM publication.
Copied cleanup handles release before replacement and on removal/disposal or
unhandled owner failure; pending/handled-failed attempts retain registrations.
Successful-content setup runs once per key generation with committed result
reads and continuation writes. The existing O2/Chromium async-row fixture and
neighboring synchronous row-state trace cover this integration. Source-only
example generation retains exact authored source fidelity. Event lifecycle,
wider captures/streams, transaction lanes, broader latest and mutation/store
work remain in the [B002 closure checklist](../roadmap/B002.md#current-closure-checklist--december27).
The parent remains partial.


**B002 async row event lifecycle — bounded composition, December27:**
named zero-argument row handlers, independent onFlush updates and readiness-gated
onSettled reads now share the async publisher. Held callbacks reserve capacity
and retain row order while ready sibling rows progress. The focused generated
O2/Chromium trace covers capacity rejection before writes, later recovery and
stale callbacks across reinsertion. A refresh token now also retains its source
position for relocated handler diagnostics. This advances the composition
subtask; wider ownership/streams, transaction lanes, latest and mutation/store
work remain in B002.


**B002 direct latest controls — bounded increment, December27:** private static
async-view input values/checked and control disabled bindings can preview a named
scalar signal/memo through readonly component props. A separate equality-checked
publisher leaves ordinary content/effects coherent. Pending replacements retain
usable values; first native rendering still waits for a valid image. The existing
async-latest fixture passes native/O2 owner parity and generated single/multiple
owner clients with a mocked DOM host, including queued text, async-derived boolean
updates, cancellation and disposal. No browser-engine or general suspension claim.
Broader consumers/status queries and mutation/store transactions remain open;
B002 remains partial.


**B002 rendered pending status — bounded increment, December27:** direct
`isPending` queries now inspect scalar async results, derived memos and source
signals across readonly static component props. A pure owner mask follows
unrevealed source changes through existing conservative dependency masks;
manual refresh alone does not set pending. Equality-checked status bindings
leave ordinary content/effects held and preserve independent siblings. The
existing native/O2 and mocked-host single/multiple-owner fixture passes, with
source-located rejection and prior-output preservation. Initial SSR still waits
for a valid image. Event/initializer inspectors, dynamic/boundary status and
async/store transactions remain open; B002 stays partial.

**December27 B045 — example redundancy and website cost review queued:** Toby
requests a review after the current production deployment of examples across
the website and repository, looking for redundant teaching projects, generated
copies and repeated build work. Inventory distinct coverage versus duplication;
rank proposed reductions by compilation, route/asset/download size and
maintenance cost, separating preparation from upload time. Preserve canonical
source fidelity and useful teaching/regression coverage. See the
[queued review scope](../roadmap/B045.md#december27--queued-example-redundancy-and-publication-cost-review).
No example deletion, broad test removal or additional website rebuild starts
as part of recording this request.

**December27 B045 — first redundancy review complete:** the completed website
export contains 538 page Source views totaling 517 MB; 506 MB is repeated
highlighted global CSS/shared components. Link to the existing shared Source
view before removing useful lessons. The review also identifies duplicate
checkbox/branch/i18n builds, unconditional regression and SDK packaging work,
global shared-prerequisite invalidation and whole-inventory Learn preparation.
All 244 catalog entries have distinct primary source paths. See the
[ranked findings and implementation order](website-example-cost-review.md).
Evidence: `build/website-redundancy-review/inventory.json`. No build/test suite,
example deletion or deployment was run; B045 remains partial. Next proposed
increment: remove repeated shared source sections while retaining page-specific
source and a direct link to the shared view.

**December27 B045 — shared Source duplication removed, second review complete:**
static and watched Source pages now link to the existing shared components/CSS
view rather than expanding the two global files. The native Source-navigation
check exercises the actual renderer functions and preserves exact page/layout/
local-CSS bytes, original definition indices and shared bytes. Browser source
expectations still hash the full provenance before filtering inline display.
The follow-up review identifies additional walkthrough, Markdown-preview and
application-publication compile overlap, with SDK relocation checks treated as
distinct evidence. Ranked content candidates are helper/import repairs, static
fallback variants, basic callback types and mutable-async variants. No teaching
content was deleted and no production rebuild/deployment was run. See
[the review](website-example-cost-review.md). Next proposed increment: eliminate
the exact duplicate async-checkbox client compilation and repeated preparation,
then address broader prerequisite reuse. B045 remains partial.

**December27 B045 — build-source overlay proposal recorded:** Toby asks whether
the language compiler/build environment could resolve a frozen base plus agent
overrides/deletions, reducing checkout/copy and cache duplication. The
[workspace review](agent-workspaces.md#december27-proposal-explicit-build-source-views)
now compares this with OS-layered source/cache views. All import/discovery/asset
and native/Wasm build inputs must use one pinned view; cache keys and source
diagnostics must preserve logical identity. This is design discussion only,
with no backend selection, source-overlay implementation or upstream change.

**December27 B045 — exact duplicate preparations removed:** the outer website
build defers checkbox/independent-branch preparation to their existing inner
proofs, and checkbox client Wasm is compiled once then copied to the public
path. Redundant site/helper i18n calls are removed; unchanged generated messages
reuse checked input/generator/output hashes. Focused native/Wasm proofs and a
small generator invalidation/recovery check pass. No whole-site build or
deployment. Evidence: `build/website-exact-repeats/qualification.json`.

**December27 B091/B001 — scope lesson explains a compile-time failure:** the
existing Goose scope example now uses `labels` after its inner block ends.
Both Learn presentations explain why the entire program is rejected and show
`unknown identifier: labels`, replacing the uninformative runtime output.
The same canonical source is registered as a rejection example and its lesson
metadata no longer claims native execution. One documentation rejection and a
control with the invalid line removed pass; source fences match exactly.
Evidence: `build/goose-scope-example/report.json`.

**December27 B085/B091 — project-root commands in teaching material:** Quick
Start now enters the scaffolded directory once and runs pathless check/build/
watch commands. Current Learn/Reference guides, templates, source/example
READMEs and download-instruction generators use the same convention; scaffold
next-step output also says to enter the project first. Internal tooling may
still select an explicit project when that is its actual purpose. The older
local SDKs predate optional project arguments, so one fresh private current-SDK
candidate was used to verify real pathless project checks/builds and extracted
ZIP execution. Watch parsing selects the current directory without starting a
listener. This is not a new installed SDK, release or website deployment.
Evidence: `build/project-root-docs/qualification.json`.

**December27 B045 — selected build reuse implemented:** at Toby's direction,
leave the single counter walkthrough rebuild unchanged. Markdown verification
now supplies the HTML/state/client trio served by the existing checked preview
host; both site preparation paths omit the duplicate GSX preview routes. The
application-publication helper reuses freshly feature-built clients and falls
back to compilation when needed. Successful installed-SDK checks have a
project/recipe/actual-SDK keyed cache with checked proof logs and no failure
caching; the whole-inventory shortcut includes that identity. Focused Markdown,
native preview/client, record-effect publication and Learn project checks pass.
Warm Learn preparation executes zero SDK commands; one edited project executes
only its check/build pair, and corrupt evidence is rejected. No full site build,
SDK replacement or deployment. Evidence:
`build/website-prerequisite-reuse/qualification.json`. Remaining B045 work stays
partial; next proposed increment is the exact checkbox/branch/i18n prerequisite
duplication already identified, without starting content deletion.


**December27 B045 — narrower prerequisites and cached delivery preparation:**
shared website prerequisites now fingerprint declared feature roots and shared
tooling, so unrelated pages/lessons/examples do not invalidate them. Fifteen
formerly unconditional proof programs plus selected documentation verification
reuse successful logs/artifacts with input/output checks. SDK assembly and
archive publication are cached separately; i18n, enum-callback and record-text
installed-SDK previews reuse independently. Cold/warm actual preview checks,
one-preview corruption recovery, native/O2 proof reuse, scoped input checks and
a bounded SDK/archive integration pass. The first run primes the new caches;
explicit prerequisite rebuild remains available. No full site build, full SDK
repackaging for validation or deployment. Evidence:
`build/website-cache-followup/`. B045 remains partial; next proposed work is the
review of teaching-content duplication, with B335/B336 dependency narrowing
tracked separately.


**December27 B045 — Learning content redundancy comparison:** inventoried the
244 catalog entries and compared related sources and their lesson placement.
Recorded ten ranked presentation-consolidation candidates, starting with
repeated overview Goose blocks, duplicate controlled-text/textarea demos,
static fallbacks and cleanup variants. Keep the deliberately different counters,
full apps, async/server/stream profiles and ownership/recovery semantics.
Diagnostic cases and offline repair guides remain important agent-facing
material even when their public catalog entries are grouped. No source/test/
route deletion, build or deployment. Detailed decisions:
`docs/design/learning-example-redundancy-review.md`. Next proposed increment is
the small overview/text-control consolidation, pending Toby's direction.


**December27 B045 — seven approved content consolidations implemented:** the
Meet Gandr/By Example overview no longer repeats full Goose foundation programs.
Six coherent walkthroughs replace 31 peer-level variant presentations; 25 cases
are now supporting sections. Public navigation has 219 entries including the
three apps, while all 244 source/verification identities remain addressable.
Learn associations select the walkthrough owner; old URLs and direct demos are
retained. Lessons now explain the transitions between ownership, callback
payloads, snapshots/COW, static fallback composition and helper profiles.
Focused native source rendering/routing and selected documentation checks pass;
no full site/SDK build or deployment. Evidence:
`build/example-consolidation/qualification.json`. No example fixture was removed.
The outside-site inventory proposes test-fixture relocations and a discussion
of legacy prototype retirement; it does not perform them. See
`docs/design/examples-outside-website-review.md`. B045 remains partial.

**December27 B045 — remaining example caller review:** traced unlisted fixtures,
interop, legacy customer/graph prototypes and SDK references. Found that normal
`make build` still invokes five standalone interop builds, and website preparation
adds two legacy client builds. The legacy customer handler also serves shared
CSS/vendor JS used by current demos; extract those assets before retirement.
Recommended six test-fixture relocations, prototype retirement and canonical
Learning sources for the SDK's four delivery cases, retaining its smoke harness.
Other app support stays with its app; pure conformance controls belong under
tests. Concrete source/caller plan is in
`docs/design/examples-outside-website-review.md`. No source deletion/move,
build, test execution or deployment; implementation awaits the removal discussion.


**December27 B045 — approved example retirement implemented:** moved the six
DB/module test fixtures; removed standalone interop and handwritten customer/
graph applications, their bridges and prototype-only suites/build tools. Normal
`make build` omits seven prototype build commands and setup omits goose-net.
Shared active assets and CSS/vendor handlers now belong to the current website
host; a small native/Wasm layout fixture replaces the old interop application.
SDK delivery checks use the canonical Learning sources, with tests-only probes
instead of a shipped source fork. Four native/O2 delivery cases pass with the
new 344-file private SDK, along with moved-fixture, asset and layout checks.
Raw flat-host checking hits a cached route/helper `messages` identity conflict;
retain that log and require normal regeneration before a site publication.
No full site/Docker/browser campaign, deployment, installed-SDK replacement or
results mutation. Evidence: `build/example-retirement/qualification.json`.
B045 remains partial for broader dependency/content organization follow-ups.

**December27 B045 — follow-up cleanup:** removed ten unassociated installed
Learn workcopies and the obsolete teaching-style test. Replaced the unused
action-host placeholder/fixed-name template pair with one ordinary Goose
module. Retired the standalone Solid comparison menu; Learn groups the
comparisons and executing previews link back to the matching walkthrough.
Focused native response and action adapter/input-plan checks pass. No full
site rebuild or deployment; evidence: `build/example-retirement/followup.json`.

**December27 B045 — remaining website producer work:** all 31 outer demo
producer stages now use the validated prerequisite cache. Website preparation
omits test binaries, which are prepared by their consuming test suites. Recipe
and canonical profile dependencies replace all-tests/all-scripts/all-host cache
inputs. Focused cache and real task/stream client checks pass. Added total/stage
timing metadata; the requested clean website integration build follows.

**December28 B045 — clean website integration:** the local bootstrap-preview
build passes 535 routes in 259.42s after clearing website output/prerequisite
caches, retaining independent SDK/toolchain caches. Native website compilation
takes 95.14s; fresh Learn delivery validation measured 230.12s on an earlier
preserved attempt. Guide/reference links found by integration are corrected.
Affected HTTP/source checks pass, local 5575 is refreshed with normal watchers,
and staging is stopped. Separate watch-library startup is outside the timing;
the exact measured native is retained. No full suite/browser campaign or remote
deployment. Evidence: `build/dec27-clean-site/qualification.json`.

**December28 B007/B010/B011/B013 — qualified bounded increments:** reused
existing ownership, output, binding and collection machinery without a new
scheduler or dependency. All four parent items remain partial.

- B007: component keys are parent-scoped; nested task/output membership preserves
  exact generation authority and reader-pinned bottom-up reclamation.
- B010: computed keys accept nested record paths; static empty fallbacks and
  readonly list forwarding compose with two-level default keyed rendering,
  bounded to two rows per participating list and the existing 63-field page.
  Reorder retains local state/input identity; remount renews descendant authority.
- B011: static borrowed refs, leading blur plus scalar writes, captured scalar
  row callbacks and generation-checked keyed focus/blur events are qualified.
  DOM moves reuse the deferred-focus FIFO without keyed ref slots.
- B013: synchronous collection record/scalar/owned-text selection forwards through
  pure props and integer/boolean row memos. Default named selection guards cover
  whole-record and direct field memos, nested paths and text length while
  preserving queued/flushed work. Inline/composed indexed formulas retain the
  existing bounds assertion.

Focused native/executed-O2 fixtures and changed ref/nested DOM browser traces
pass; experimental collections remain client-only. Rejection tables reuse the
prepared compiler. General dynamic ownership, deeper/runtime-sized resumable
nesting, async callbacks/projections and general store graphs remain open.
Evidence: `build/dec28-core-development/qualification.json`. No website/SDK
publication, commit, push or deployment is included in this window.

**December28 B013 — eager indexed expression recovery:** the default static
profile now carries named source/index bounds through eager unary/binary
formulas, record/list construction and imported helper arguments. Inline view
bindings and effect triggers activate deduplicated guards; compiler-only shared
metadata adds no runtime graph or State copy. Existing selected-record evidence
now includes independent operand/property/helper/effect indices, one-time helper
evaluation, untracked snapshots and inactive lazy reads, in native and executed
O2 Wasm. The real SSR/resumed-client trace remains green. Lazy/computed-index
recovery and general stores remain open; B013 is partial. Evidence:
`build/dec28-b013-expression-bounds/qualification.json`.

**December28 roadmap/feature synchronization:** current summaries for B007,
B010, B011 and B013 distinguish qualified work from remaining general contracts.
The website Features catalog now includes nested keyed limits, computed keys and
empty views, forwarded refs, keyed focus events, synchronous collection callbacks
and readonly selection/bounds recovery. The later eager-expression B013 evidence
supersedes the earlier inline-expression limit. All four parent statuses remain
partial; private capacity experiments are excluded. This is a documentation and
local website refresh, not another implementation or release qualification.

**December28 B084/B033 — agent-focused hero claim:** the landing highlight now
names compiler-bundled offline guide cards, source-located errors and repair
guidance, with Blood and Solid 2 diagnostic references. This describes the
implemented authoring tools and design focus; measured agent productivity
remains B033. Toby also requested useful warning feedback alongside errors:
broader structured warning classification and repair guidance remain B084 work,
rather than a claim that Gandr already implements Solid 2's diagnostics channel.
B007/B010 implementation continues independently of this copy change.

**December28 agent authoring and feedback:** the repository skill
`docs/guide/goose-gandr-authoring/SKILL.md` is the canonical source of the new
offline `goose-authoring` card. SDK-source packaging includes the skill and its
focused reference; repository/SDK agent instructions route to it. The current
compiler exposes twelve cards. Skill validation and exact authored/embedded
body checks pass; no SDK repack or productivity claim. Error guidance remains
source-located/fail-fast with seven selected repair classifications, type/hint
details where available, and partial warning/classification coverage under B084.

**December28 concurrent continuation:** the original Ada C-API versus Goose
URL benchmark is frozen in the sibling research workspace with matching
canonical outputs and five sequential user-confirmed-idle samples. [Results](url-parser-comparison.md).
A dedicated B359 scanner prototype lane continues without another timing run
or library migration. A separate B007 lane investigates the unqualified
async-row stream-provider activation-stack defect using SDK layout/copy
patterns. Both remain isolated; parent completion and broad release checks are
not inferred from these increments.

The scanner continuation now passes full component/error parity on the frozen
corpus and a short/long byte sweep; it remains unmeasured. The B007 provider
experiment is parked: full inline Scope storage fails direct-Wasm startup,
while smaller capacities work but change the contract. No reduced-capacity or
lifetime-only replacement was merged. The runnable async-row example retains
its established trace adapter; real provider composition remains B007 work.

**December28 native host codecs and HTTP syntax:** user-authorized integration
uses `kaitk/goose-compress` for gzip and zlib-wrapped HTTP deflate, official C
Brotli via public ABI, and picohttpparser with Gandr's strict framing policy.
Focused socket round trips cover complete/streamed bodies and negotiation;
native source closure and separate cached gzip module are included in consumer
builds. B114's precompressed cache remains deferred; on-demand encoding is not
cached fragment composition. [Contract](native-server-compression.md).

- [ ] **B356 — Evaluate Zstandard HTTP compression — 0.4 Benchmarks and Optimization.** Compare actual delivery/CPU/build costs with the supported gzip, br and deflate paths when deployment/client support warrants it. Reuse `goose-compress`'s existing encoder before adding another dependency; preserve content negotiation, output bounds and cancellation. No Zstandard negotiation or implementation is authorized by this entry. [Scope](../roadmap/B356.md).
- [ ] **B357 — Compare native HTTP parser implementations — 0.4 Benchmarks and Optimization.** Keep pico now; compare it with the preserved original Gandr C parser, a focused native Goose implementation, a reusable Goose-library parser where suitable, and llhttp/other justified C alternatives. Match strict framing policy, split requests and actual server workloads. Separate parser and ABI/event-loop costs; retain libuv/task ownership and do not widen acceptance merely for a score. The original source is retained in Git with exact commit/hash in the [scope](../roadmap/B357.md); no duplicate production copy is needed.
- [ ] **B358 — Evaluate simdutf at native server boundaries — 0.4 Benchmarks and Optimization.** Compare actual UTF-8 validation/transcoding/Base64 work with pinned Goose text/Base64/search primitives, short and large inputs, repeated-validation costs, native code dispatch, startup/build/size and matching errors. Preserve browser fallback and bounded text semantics. Evaluate, do not adopt or port now. [Scope](../roadmap/B358.md).
- [ ] **B359 — Evaluate an Ada-derived Goose port against goose-url — deferred to the optimization release; code retained.** The adaptive scalar/SDK scanner plus SDK delimiter searches passes focused value/error parity. A user-confirmed-idle native microbenchmark measures borrowed long-path/query-heavy parsing about 7.8x/6.8x faster than unchanged goose-url, and percent-heavy 1.9x; short/address medians remain 3–6% slower with overlapping ranges. No server/WHATWG/Wasm/universal-win claim or production pin change. Original timing evidence is preserved separately. Next proposed increment: minimal upstream patch/portability review, not a full parser port. [Results](url-parser-comparison.md); [source review](native-library-ports.md); [scope](../roadmap/B359.md).
- [ ] **B360 — Evaluate FTLC for native C build latency — Goose/Gandr native prototypes passed.** The shared source-linked compiler core builds standalone Goose and one synchronous GSX application without external compiler tools. The Gandr extension builds the actual core native host from libuv/Brotli/goose-compress source; HTTP SSR/health, gzip/br/deflate round trips and source-diagnostic/output preservation pass. Generated Goose/application C stays in memory; a versioned dependency source bundle is materialized and verified. Optional SQLite passes a separate source-only control, not bundled database integration. Browser Wasm remains separate; optional auth, all-profile compatibility and full-pipeline performance remain open. The requested standalone-Goose cache checkpoint now passes: opt-in memory-content/dependency identity, whole-result hits, verified and ordinary unchanged-application-function reuse after small edits, and same-C header invalidation/output preservation. The later three-case benchmark now qualifies selected server cache reuse: cold/unchanged/edit medians are 0.826/0.225/0.469s for the actual formatter and 5.256/0.255/2.852s for the full native host with a small GSX app. The subsequent user-authorized -O2 compiler rebuild measures 0.166/0.039/0.095s for the formatter and 1.201/0.039/0.822s for the native server, with application flags unchanged and focused cache/lifetime/native checks passing. Baseline binaries remain retained; no full-site or general compiler comparison is claimed. No runtime/module split was started. Initial hello timings are exploratory, not a server speedup. No production toolchain/Git/publication change; coordinate B082/B248/B249. [Findings](ftlc-evaluation.md); [scope](../roadmap/B360.md).

**December29 B359 wrap-up:** Retained measured source rebuilt; the original
parser and candidate match on 310 corpus and 7,680 byte/threshold cases in native
and executed direct-Wasm. A local minimal patch applies to the pinned source;
address parsing is unchanged. Wasm requires the SDK's scalar search host import,
not browser SIMD; Gandr bridge wiring and production adoption remain pending.
Original timings/pins remain unchanged. [Evidence](url-parser-comparison.md#wrap-up-retained-source-patch-and-wasm-host-contract).

**December29 B360 comparison:** Three idle-machine samples now compare the
original Goose/GCC native stages with optimized combined FTLC. Server
cold/unchanged/edit medians are **5.027/0.383/1.368s versus
1.348/0.040/0.777s**. The original baseline retains actual CLI output caches
and Goose runtime/native-object reuse; unchanged builds invoke no GCC. The
formatter measures **2.412/1.327/1.311s versus 0.182/0.044/0.094s**, with its
ordinary Goose command lacking FTLC's whole-output cache. Flags/checks match;
shared versus source-built native dependencies differ. Formatter and native
HTTP/SSR checks pass. Browser/full-site and generated-program runtime
performance remain unmeasured; see the [comparison](ftlc-evaluation.md#original-goosegcc-workflow-versus-combined-ftlc--measured).

**December29 B360 bootstrap:** Optimized contributor builds now reuse unchanged
objects/links using source/header/tool/flag/output identities. Focused checks
confirm all 16 stages reused unchanged, only the driver object and its link
rebuilt after a content edit with restored mtime, backend reuse, and working
output preservation after a failed compile. Restoring source reproduces the
prior qualified compiler hashes; valid/lifetime and Gandr checks pass. This is
contributor tooling, not a new SDK selection or application timing claim. FTLC
source-unit objects still reparse at link time; parsed dependency reuse remains
deferred. [Evidence](ftlc-evaluation.md#incremental-contributor-bootstrap--passed).

- [x] **B361 — Clearly delimit live component previews — implemented December30.** Landing Try it/WASM sit above the lighter Counter-only surface. Generated Learn and Markdown players now keep context, Live component labels and runtime Output/Clear outside the iframe-only component boundary. Existing source/lazy activation/tab machinery is preserved. Focused generated/native markup and Chromium desktop/narrow layout checks pass; landing Chromium/Firefox evidence is retained. Learn changes await the next normal website generation/build; no full-site rebuild or publication here. [Scope/evidence](../roadmap/B361.md).

**December28 B322 trial preparation:** Toby requested checkpointing, a real
Slipstream layered workspace trial and an hour of multi-agent development with
performance/tooling notes. The producer confirms the bounded app CLI exists,
but the full compiler repository exceeds its current source limits and no local
attempt-issuer adapter is available in this host session. The trial clock has
not started; no fixture identity or archived Git adapter is used as a bypass.

**December29 B099/B018 shared-owner increment qualified:** private async-view
entries reuse the GSX component loader. The actual `examples/async_app_state`
project passes native and optimized-Wasm Chromium checks: both views update
retained root state, remount resets locals, stale events reject, SSR requests
remain isolated, and switching uses one Wasm instance without refetch. Missing
and cyclic dotted imports now report the authored importer through M018/M019;
the same repair cards are embedded for binary-only lookup. Existing default/
async import checks, guide queries/generation, and the focused Learn wrapper's
six exact source blocks pass. Evidence: `build/shared-app-state/session.json`;
focused application command: `npm test -- --shared-app-state-only`. Broader
B007/B018/B099 remain partial: URL navigation, route grouping and job-free
synchronous ownership are open. The zero-job prototype is not integrated,
and no full-site build, SDK publication or deployment is claimed.
A final source repro caught imported child resource contracts bypassing the
resumable-page gate; private component imports now reject those server-only
contracts before emission, with previous-output preservation checked.

**December29 B355 status review:** the current 0.1 summary now separates the
remaining full-scope scheduling/ownership/store work from a fresh release
candidate and later native/browser factoring. The older bounded-cut proposal
is labeled historical rather than an agreed scope reduction. Features and
roadmap descriptions now include shared view ownership, pending optimistic
policy, current stream/resource foundations and the qualified-but-unadopted
URL/FTLC experiments. Existing milestones, partial parents and deferrals remain.
[Current summary](core-0.1-status.md).

**December29 B355 split direction:** Toby requests dividing current 0.1 into
supported Core Language/SDK and a second reactive ownership/transaction release,
then renumbering later pre-1.0 phases. The concrete dividing line and narrow
pull-ins are [proposed for review](core-release-split.md); no B-ID is renumbered,
partial parent closed or milestone assignment changed yet. Existing CLI/guide/
example work is distinguished from genuinely new small work such as B361.

**December29 B355 reader comparison:** `/features` now separates working and
pending portions of the partial core areas under review for the first two
releases. Profile-labeled working examples come from canonical files; rejected
code and API-unselected scenarios are distinguished. Later-release partial work
is omitted. This is a release-understanding aid, not an applied milestone
renumbering or completion of the wider core parents.

**December29 B045/B335 active pickup:** Toby prioritizes the actual one-line
website-edit loop: source save → producer export → selected Gandr build →
visible local HTTP/browser update. Measure the stages on the running website,
fix unnecessary work or blocked handoffs, and retain exact dependencies,
source-fidelity checks and last-good publication. This is a focused development
latency pass, not authorization for the rest of the optimization milestone.

**December29 B045/B335 website review items1,2,4 — qualified increment:**
Three isolated lanes removed25 separately compiled supporting-case wrappers
(397→372 pages), retained50 native/static Learn/Source aliases, narrowed snippet
includes to18 actual consumers, memoized repeated dependency checks with fresh
final file/package validation, and reused22,059,606 bytes of validated immutable
SDK copies without full-payload rereads on an unchanged export. Focused helper,
cache, mutation, exact-source and Chromium preview/copy/link checks pass.
Non-quiet actual edit/restore observations were8.97/7.68s before and6.57/5.68s
after; not a precision benchmark. Evidence:
`build/website-opt-batch/qualification.json`. B335 remains partial; review
items3/5 are still proposals. No clean/full-suite/SDK/deployment run.

**December29 server-performance candidates — queued, no implementation:**
Toby requests compile-time template flattening, scatter-gather serving and
precomputed static HTTP chunk framing. Ordinary generated HTML literal
coalescing is already qualified under B045; extend the existing B020 streaming
static-run review rather than creating a duplicate implementation. Preserve
dynamic/async/capture boundaries and distinguish append counts from syscalls.
See [B020's pending streaming portion](../roadmap/B020.md#queued-performance-review--compile-time-chunk-coalescing).

- [ ] **B362 — Scatter-gather native response serving — partial; native gathered-write increment implemented.** December30: Toby resumed one immediate libuv write over header/body or prefix/body/suffix, with only the unsent suffix copied into C-owned asynchronous storage. Full sends defer completion through an owner-local pinned-connection queue, preserving backpressure, keep-alive cleanup and stop/drain behavior. The actual TCP proof observes zero retained copy for small full sends, real partial output surviving complete Goose-buffer overwrite, and disconnect/queued-stop cleanup. Existing stream/compression and keep-alive regressions pass. Evidence: build/gathered-output/checks.json. Compiler fragment arrays, TLS/platform validation and throughput measurements remain planned under the existing0.4 placement. [Current contract and remaining work](../roadmap/B362.md).
- [ ] **B363 — Precomputed HTTP framing for static output — 0.4 Benchmarks and Optimization.** Evaluate storing hexadecimal chunk lengths and CRLF framing for compile-time-known transmitted segments. Preserve runtime framing for dynamic, compressed-to-unknown-length or split output; distinguish HTTP/1.1 chunking from HTTP/2/3 framing. Compare real formatting/CPU savings against descriptor/static-data costs, retaining partial-write, final-chunk and cancellation correctness. [Proposal](../roadmap/B363.md). Recording only.


**December29 B338 accepted direction — on-demand development compilation:**
Toby prioritizes demand-driven server renderer/browser artifact builds ahead of
multi-route native grouping. Source generation still discovers/exports route
inputs; file changes invalidate outputs and notify browsers. The dev client
automatically requests its current route, and that request selects any required
compilation. Changed generated inputs may remain unbuilt until requested; no
server-side open-page registry or eager filesystem-triggered compilation is
required. Reuse the development protocol with invalidation distinct from
per-route readiness, deduplicated builds and last-good retention. Switch only
after matching artifacts are published, without manual reload or compiling in
the HTTP event loop. First uncached visits need loading/error
feedback and automatic transition to actual SSR. CSS replacement remains.
Production build/check/export stay complete. The four-route planner is retained
for later evaluation. The normal Linux filesystem-site watcher now implements
request-driven per-route compilation. [Accepted contract](../roadmap/B338.md#accepted-priority--on-demand-development-compilation-december29).
The focused Chromium/native production control passes: zero initially compiled
routes (including an invalid unopened page), deduplicated two-tab demand,
unopened invalidation, unaffected state, reload/error repair and later navigation.
Partial snapshots use format3 with complete format2/C ABI2 compatibility; exact
source/tool/package/batch checks remain. Requested builds omit repeated host
preparation. Evidence: `build/on-demand-dev/proof/checks.json`;
`npm test -- --on-demand-dev-only`. Broader B338 grouping/performance and fresh
installed-SDK/platform qualification remain open. No full suite or deployment.


**December29 B338/B335 local integration:** the372-route website now runs the
request-driven watcher on5575. Real authored edit/restore observations were
5.54/5.57s (non-quiet), with source restored and no page compilation in the
invalidation stage. Requested helper work is separate from source generation,
watcher scanning and discovery/host validation; subsecond iteration is not
achieved. B335's next proposed increment is profiling/reducing that remaining
coordinator work. Focused native/Chromium/full-route production control and
selected local website checks are recorded under
`build/on-demand-dev/qualification.json`. No new SDK, full-suite or remote
publication claim; earlier qualified artifacts and failed attempts retained.

**December29 B335 direct compiler-input increment:** with the website producer
paused, edit/restore of one existing page in the372-route project fell from
5.80/4.87s to2.09/1.55s (non-quiet diagnostic observations). Per-observation
content memoization and live-path deduplication avoid repeated reads; private
request events no longer dirty sources; known page-only changes invalidate
without repeated host preparation. Route membership/configuration/shared/native
changes retain the full fallback, and exact requested-build checks remain.
Focused demand/reload/error/repair/route-membership and notification tests pass.
The input was restored and normal5575 operation resumed. Evidence:
`build/gandr-input-loop/qualification.json`. B335 stays partial; next proposed
pickup is repeated tool fingerprinting inside the selected-page helper.

**December29 B335 native hashing / route observation follow-up:** direct
compiler-input edit/restore now measures1.31/0.84s on the372-route project,
versus2.09/1.55s before this pickup (producer paused, non-quiet diagnostic scope).
Native tooling reuses pinned goose-hash CPU dispatch/portable fallback with
identical SHA-256 output and both content-validation passes retained. Route
emission observes shared dependencies once, compares each manifest expectation,
then rereads distinct content before publication. Requested helper work is
0.66/0.15s; native compilation remains about0.51s fresh. Hash parity/fallback,
production mutation rejection, and the extended demand/shared-source Chromium
proof pass. Source restored; normal5575 producer/watcher resumed. Evidence:
`build/gandr-input-hash/qualification.json`. B335 remains partial; next proposed
pickup is stable-work reuse inside the page's native compilation step.

**December29 B335 private native runtime object:** eligible package-free watch
pages reuse upstream Goose's separately emitted checked PIC runtime object;
hidden symbols preserve private runtime state per library and ABI2 lifetime.
Packages/refs/custom-toolchain cases retain the complete Goose shared driver.
Runtime source/object/cache checks and module validation remain; the focused
proof covers reuse, hidden exports, corruption repair and ordinary-package
fallback along with reload/error/source/production controls. In the same
generator-paused372-route diagnostic, native work falls507→118ms, selected
helper658→277ms and edit visibility1.31→1.02s; cached restore0.83s. Runtime cold
creation is462ms once, with a modest development-library size increase; neither
is a production/browser delivery change. Input restored and normal5575 resumed.
Evidence: `build/gandr-native-profile/qualification.json`. B335 stays partial;
next proposed increment is coordinator settling/dispatch waits, preserving
source consistency and publication authority. No full suite/SDK/site build or
Git/remote publication.

**December30 B335 declared dependencies:** the example generator emits primary
symbols and per-symbol module requirements; handwritten page/layout providers
are declared in `website/buildtools/page_dependencies.py`, and Markdown directives
supply embedded references. Python/doit consumes these declarations directly.
The separate native include planner/bootstrap/cache and two obsolete cache tests
are removed. All372 route selections match, with unchanged generated GSX hashes;
focused partition and source-export checks pass. One local selection is144ms,
excluding export/compiler/browser work. Evidence:
`build/declared-page-dependencies/`. B335 stays partial; the earlier proposed
native-planner optimization is superseded by this simpler design.

**December30 B335 generator closeout:** the illustration no longer displays the
global stylesheet as a project source, removing its CSS→example/source-map
cascade without changing runtime CSS. Include-cache paths use per-invocation
stdlib memoization with fresh final resolution/content checks; module hashing
and aggregate reconstruction reuse one read. Focused cache checks pass, including
symlink retarget rejection and preserved outputs. Actual372-route selection is
unchanged (1 built/371 reused); instrumented profiles1.141→0.804s are not visible
page timing. Live CSS is279/380ms to export; Markdown986/887ms, non-quiet and
excluding compiler/browser. Evidence:
`build/native-build-optimization/include-profile/{qualification,live}.json`.
This generator pass is complete; B335 remains partial for native planner work
and browser reload handoff. Native definition-loading reuse is the next proposed
pickup, retaining canonical AST/provenance authority.

**December30 B335 expanded doit reuse:** example displays, feature/roadmap data,
Source navbar, include-planner bootstrap, sitemap and include selection now use
declared inputs/targets alongside documentation. Existing manifest/cache/receipt
data provides dependencies; real generators and checksum validators run when
invalidated, and normal exports remain complete. Output identity changes trigger
repair. Focused docs/preparation/source-project checks pass; actual preparation
reproduced496 output hashes. An unchanged372-route generation observed204ms
expanded versus482ms prior warm path with file reuse on both; stage-only,
non-quiet evidence: `build/native-build-optimization/doit-expanded-observation.json`.
B335 stays partial; changed-page include planning and reload handoff remain.

**December30 B335 doit documentation stage:** website watch uses pinned
doit0.37.0 for registered extraction inputs/targets instead of a broad docs-path
trigger. Input identity fences retain concurrent-edit rejection; missing previews
regenerate and removed registry previews retire. One focused real-extractor test
passes skips, atomic saves, missing targets, registry removal and race recovery.
Actual44-case extraction observed258ms unconditional versus4ms warm skip (286ms
cold registration), with identical snippets; stage-only/non-quiet evidence:
`build/native-build-optimization/doit-documentation-{proof,observation}.json`.
Website-only wheel setup is explicit and hash-pinned, with no package execution
during installation. B335 remains partial; unchanged planning-helper reuse is
the next proposed pickup.

**December30 B335 incremental watch export:** process-local verified source/copy
identities and exported hashes avoid rereading unchanged ordinary files. Changed
inputs/copies still read/transform/hash/compare; final identity checks and
success-only cache advancement retain publication fences. Deletions clear cache
entries; CSS remains independent; normal exports validate ordinary files afresh.
Existing source-project coverage passes reuse, edit/add/delete, copy repair,
CSS generation and concurrent mutation rejection. An unchanged372-route export
observed1172→551ms and3346 files reused; parent-process reads76.1→0.62MB exclude
helper I/O and compiler/browser work, with no quiet-machine claim. Evidence:
`build/native-build-optimization/incremental-export-observation.json`. B335 stays
partial; registered-input-only documentation extraction is the next proposed
pickup.

**December30 B335 producer inventory reuse:** mounted Markdown, website CSS and
ordinary GSX route edits reuse the discovered input inventory. Atomic saves
compare cached directory membership before rediscovery; real membership changes,
generated additions/removals and structural/import edits retain full discovery.
Export still reads/hashes selected source bytes. The existing source-project
check covers reuse, generated additions, renames/removals and structural fallback;
evidence: `build/native-build-optimization/source-project-proof.json`. B335 stays
partial; incremental changed-file export is the next proposed pickup.

**December29 B335 coordinator settling/dispatch:** reuse existing goose-watch
with deadline-aware25ms settling instead of100ms tick rounding, source-pending
queue deferral and10ms active-build completion polling. Old-generation queued
demand is rejected after observation; idle/safety scans are unchanged. The
focused demand proof adds this stale-request control and passes existing
reload/error/cache/package/production controls. Generator-paused372-route
observations show source readiness171/192→100/100ms and wrapper/completion
overhead66–68→25–35ms. Fresh visible time remains near1.05s, cached restore0.60s;
browser poll/reload and native variation are separate, with no precision or
isolated overall speedup claim. Input restored; normal5575 resumed. Evidence:
`build/gandr-dispatch/qualification.json`. B335 remains partial; next proposed
pickup is browser polling/reload handoff within the existing native transport.

**December30 B335 dirty graph:** website watch selects existing doit nodes from
changed-file edges, propagates only changed output bytes, keeps route discovery
behind membership changes, and projects Markdown references separately from
prose. Export processes dirty/new copies with periodic repair/startup validation.
The existing preparation/source-project checks pass traversal, equality stopping,
one-file export, reference changes, deletion and repair. Evidence:
`build/dirty-website-graph/`. B335 stays partial; compiler/browser phases and
explicit specialized-demo prerequisite preparation remain separate.

**December30 B335 example nodes:** generator-recorded reads now declare245
per-example display nodes plus navigation/assembly. Dirty subsets use one native
invocation; actual one-display edit/repair preserves unrelated bytes/mtimes and
restores prior hashes. Preview/source wiring derives from the catalog, removing
19 duplicate mappings with372-route parity. Remaining manual graph choices and
reasons are reviewed in `website-watch.md`. Evidence:
`build/example-display-nodes/`. B335 remains partial.

B335 measured follow-up: prose edit0.165s to compiler inputs and1.195s to ready;
one-example edit2.493s to inputs and26.634s to ready, despite a0.499s requested
route build. Its generated Source index triggers22.277s native host preparation.
Separating mutable Source-view data from the host executable is the next proposed
increment; this display-node split does not claim subsecond example iteration.
See `build/example-display-nodes/stage-timings.json`; sources/hashes restored.

**December30 B335 Source data:** captured example sources/aliases/redirects now
live in checked JSON plus revision data; the native reader code is stable.
Actual Source/Learn edit+restore keeps the host executable unchanged. Example
iteration is2.051s (1.374s producer +0.677s to ready), with0.203s requested build
and0.214s reused-host preparation; the earlier22s host rebuild is removed for
this path. Reader fidelity/last-good/relocation and checked bundle proof pass.
Evidence: `build/source-index-data/`. Remaining provider metadata and repeated
declaration materialization keep B335 partial.

December30 B335 increment complete: reuse example declaration/path validation
within each preparation pass, refreshing after the generator action. Focused
preparation and one-example/repair checks pass. Warm example save-to-inputs
is now 0.701s and inputs-to-output 0.710s (1.411s total, previously 2.051s).
Source and Learn update, unrelated modules and host executable stay unchanged.
Evidence: build/example-declaration-reuse/qualification.json. B335 remains
partial; next proposed increment is projecting example include-selection inputs
to provider/declaration changes, so source-only edits avoid needless selection.

December30 B335 three-lane follow-up complete: metadata-only include selection,
reuse of the fresh compiler inventory for its immediate pre-build fence, and
per-example Source payloads. Warm example edit measured 0.662s to inputs plus
0.659s to output = 1.321s total (previous observation 1.411s); prose 0.853s.
Selection stays clean for source-only edits; compiler authored scans fall from
four to three, retaining the post-build fence. Source manifest is 134,777 bytes
(previous combined snapshot 1,238,070); only the selected payload is rewritten.
Focused graph/Source/on-demand watch checks pass. No isolated timing or broad
conformance claim. Evidence: build/three-watch-optimizations/qualification.json.
B335 remains partial. Next proposed pickup is profiling the remaining producer
and export work within the ~0.66s save-to-input path; no next item started.

## December30 — deferred async authoring and editor cues

- [ ] **B364 — Infer suspension effects for internal functions — deferred review.** Retain the current explicit async model while evaluating whether the compiler can infer may-suspend behavior through supported internal call chains, reducing mechanical async annotation propagation. This concerns function effects, separately from B261's pending-argument startup and early-result/lifetime proposals. Decide public/foreign/callback contracts, ordering, higher-order composition, ownership diagnostics and incremental build costs before changing syntax or runtime. No inference, colorless runtime or prototype is authorized. [Proposal](../roadmap/B364.md); [discussion](par-design-discussion.md).
- [ ] **B365 — Async function semantic highlighting — deferred editor review under B312.** Evaluate Toby's two shades of one function-color family at declarations and resolved calls, driven by compiler-known may-suspend effects, including inferred effects only if B364 is adopted. A subtle scan cue must remain optional/themeable and readable in light/dark/high-contrast themes, with hover/signature/diagnostic text conveying the same information. Color means a function may suspend, not that this call is currently pending, and unsupported/incomplete analysis must stay neutral. Reuse standard LSP function/async semantic tokens through the thin editor client; no inference from names/regex, runtime recoloring or independent editor type checker. This can cover explicit async independently of B364. [Proposal](../roadmap/B365.md).

December30 B261 clarification: pending-argument execution remains deferred and
is distinct from B364's inferred function annotations. Record both for later
review; current functions still enter with ready arguments and keep their
existing structured completion, cancellation and ownership rules.

December30 B365 follow-up: also discuss an optional compiler-derived async
inlay hint in subdued editor text, without inserting a keyword into the file.
Coordinate shade versus hint to avoid clutter, and retain plain-text/hover
access for agents. All B261/B364/B365 proposals remain deferred. Toby favors
retaining today's readable explicit-color model rather than removing colors
immediately; no effect inference or runtime rewrite is authorized.

December30 B020 discussion: evaluate memory-aware ready-output draining and
producer/frame admission under shared budgets for out-of-order streaming.
Reclaim reusable slots at last use; fixed slabs do not shrink on flush. Account
for serialization/compression and in-flight write copies, stop upstream work on
slow consumers, and preserve progress credits/coherence/cancellation. Details in
B020 and Par discussion; no implementation or thresholds selected.

December30 B004/B020 bounded native experiments complete: a core Goose
caller-owned coroutine borrows a growable workspace across yields, and a
separate socketpair proof sends call-scoped borrowed slices. Positive short
writes/would-block, suffix retry, byte-count/checksum and two contexts pass;
two live coroutine frames interleave. No libuv/Wasm/throughput/stack-transfer or
production backend claim. Sources/evidence live in the sibling research folder
caller-owned-streaming; see caller-owned-streaming-review.md. B357 keeps adapter
versus library/OS scaling review separate. Next proposed experiment is one
libuv/coroutine readiness/cancellation path; no runtime rewrite authorized.

## December30 — server execution and build-tool reviews

- [ ] **B366 — Server execution, memory and CPU scaling — implementation in progress.** Consolidate event-loop blocking, large frame/copy costs and worker/process isolation after the caller-owned coroutine/borrowed-I/O discussion. December30 clarification: Toby meant one process with roughly one owning event-loop thread per CPU budget. The independent-owner-loop path is accepted; retain process-per-worker deployment as an alternative. Start review with round robin across healthy/capable workers, retaining bounded queues and sticky connections/graphs; least-active requests is a later measured candidate, not a CPU-load proxy. A live request graph remains with its owner; external I/O and bounded CPU/legacy jobs may execute elsewhere and return typed/token-checked completions. New request/job distribution is distinct from stealing a live graph containing borrowed buffers, sockets or reactive state. Review fairness/long synchronous calls, specialized/live-only frame storage, memory-aware stream admission/draining and C transport/codec/DB/auth state. Attribute costs to adapter/library/OS before proposing replacements. No new scheduler, live migration, process supervisor, affinity policy or multicore performance claim is accepted. [Review scope](../roadmap/B366.md); coordinate B004/B020/B247/B357/B362 and Par discussion.
- [x] **B367 — Audit Python build tooling and Goose rewrite candidates — audit and targeted cleanup complete.** At Toby's request, inventory first-party Python and actual callers, distinguish contributor build/site orchestration, tests, packaging/install/deploy and legacy utilities, identify deprecated/redundant candidates, and rank justified Goose rewrites by value. Retain intentional Python/doit orchestration and Goose-owned language parsing/codegen; do not rewrite merely for language purity or assume an unreferenced filename is dead. Preserve installed SDK no-Python/Node consumer contracts. December30 follow-up explicitly authorized removing the superseded builder; no broader rewrite or build/test campaign. [Review scope](../roadmap/B367.md).

December30 B367 findings:565 tracked Python files,401 tests; current website/doit
orchestration remains justified. No wholesale Goose migration recommended.
The unused scripts/gandr_build.py was removed after Toby authorized cleanup
and the worker rechecked callers. Its cache module and both site entrypoints
remain active. Python also supports contributor bootstrap, packaging, extension
tooling, repository utilities, profiling and tests outside website generation. See python-build-audit.md for counts, callers and limits.

December30 B089 increment complete: replaced the landing carousel with eight
scroll-revealed feature sections; integrated the request-memory illustration with a
source-backed scope/output-lifetime explanation. Preserve source-backed snippets,
no-JS reading and reduced motion. B089 retains final visual/performance review;
future signal/async/publication visualizations are proposals only. See
website-animations.md and roadmap/B089.md. Focused Chromium/Firefox source/Counter/SVG/reduced-motion/mobile/no-JS checks
pass (build/landing-scroll/browser-proof.json). No Git or remote publication.

- [ ] **B368 — GitHub recognition and highlighting for GSX — review complete; upstream adoption gate deferred.** Reuse the editor TextMate grammar for a later Linguist contribution with real samples, metadata/tests and independent public usage evidence. Repository attributes cannot register a new language; do not relabel GSX as JSX for statistics. No submission or source grammar change. [Findings](github-gsx-language.md); [follow-up](../roadmap/B368.md).

December30 B367 dogfooding clarification: prefer Goose/Gandr for new first-party
behavior and suitable small scripts over time; remove unused code. Keep useful
Python/doit website orchestration and established dependency functionality.
The rule is in AGENTS.md; improving language proportions is not justification
for duplicating libraries or undertaking a wholesale rewrite.

January 1 **B089 landing async illustration:** ported the scene and timing to
Goose/Wasm and its interactive controls to GSX. The browser bridge handles SVG,
frame callbacks and visibility. Chromium/Firefox and executed timing checks
pass. Coherent publication, diagnostic repair and SSR resumption are proposed
visual follow-ups.

December30 B366 first increment complete: explicit C-owned transport contexts,
owner-bearing connections/operations/callbacks, thread-checked compatibility
binding, unique request identities and explicit shared-provider lease. DB/auth
jobs capture their owner wake callback; incompatible rebinding and busy release
fail. Independent two-thread socket/shutdown proof and existing native streaming/
compression, DB shared-loop and auth checks pass. See transport-contexts.md and
build/transport-contexts/ logs. Broader B366/provider/Goose policy/multicore work
remains open; no full site/SDK rebuild, benchmark, commit or publication.

December30 B366 second increment complete: protected RPC/auth marker,
Host/Origin, content-type, fetch-site and duplicate-header policy now runs in
ordinary Goose after the native event pump returns. All first-party hosts use
the wrapper; handlers receive only admitted complete requests. C retains
framing, method/body bounds, socket/retained-buffer ownership, responses and
encoding negotiation. No callback reentry or second Goose runtime is introduced.
Pure policy/real socket checks, Chromium/Firefox actual RPC regression and
independent context regression pass (build/http-policy/). Existing generated
RPC model/Wasm were reused; no full website/SDK rebuild. B366 remains open for
provider isolation, execution/memory review and separately agreed future work.
Parallel B361 preview-boundary work is complete above.

December30 B366 implementation direction accepted: independent owner loops with
sticky request graphs, bounded auxiliary work, caller-owned reusable workspaces
and a small native I/O bridge. The B366 ranked grid now records all identified
efficiency gaps: provider isolation, loop fairness, saved-frame sizes/copies,
output/backpressure, allocation churn, repeated header parsing/policy scans,
HTTP connection reuse and response/compression assembly. Reuse B020/B026/B362
for overlapping output work rather than duplicate implementations. Start with
actual Goose-owned identity loops over the existing contexts; keep the default
host and shared-provider lease until provider/data-sharing decisions are ready.
No throughput improvement, same-port ingress or broad scheduler rewrite claimed.

December30 B366 Goose-owner increment complete: internal owner_loop lifecycle
starts identity-only contexts from actual Goose thread_fn workers without
passing native pointers. Each worker retains its typed request/task state and
a caller-owned root workspace for reusable event/response buffers. The focused
two-worker integration passes local task/counter isolation, finite auxiliary
admission, timer/sibling progress, cancellation/late suppression and shutdown
with outstanding work. Existing C context regression remains separate. Evidence:
build/owner-loops/; contract: transport-contexts.md. No default-host change,
provider parallelism, same-port ingress or throughput claim. Next proposed B366
slice: isolate codec/provider ownership and decide shared application/database
semantics before enabling a multicore application launcher.

December30 B335 website efficiency pickup: reuse existing curriculum extraction,
avoid unchanged source-inventory writes, and profile repeated prerequisite/SDK
checks from the clean-build timing. Continue with focused improvements while
Toby is away; keep the running dev site and exact publication validation.

December30 B335 prerequisite increment complete: reuse digests within each
coordinator check with fresh closing byte checks; skip unneeded output scans.
The real-input warm fixture improved0.276s→0.200s median; cache and33 process
checks pass. Learn now reuses the extracted curriculum, avoids unchanged registry
writes and packages each ZIP once. Exact SDK/project source diagnostics may
reuse source-only evidence; host/link/runtime failures are excluded. The real
SDK packaging fixture passes classification, deterministic archives and corrupt
evidence rejection. SDK script/tool dependencies now follow recipe/launcher
references, so unrelated website scripts do not force SDK repackaging. See
website-build-timing.md and build/website-efficiency/. B335 remains partial;
full warm Learn regeneration improved26.36s→4.33s with all161 archives and
classifications unchanged. The separate cold recipe refresh took222.92s. The
validated warm candidate is adopted locally; no site rebuild or publication.

December30 B335 verification-policy factoring complete: scripts/learn_sdk_checks.py
owns the check commands/qualification/receipt identity independently of Learn
ZIP/README assembly. The real fixture republishes changed README bytes with zero
SDK compiler calls; source/flags/SDK changes still invalidate checks. Final warm
full regeneration is4.85s versus26.36s before, with161 identical archives and
unchanged classifications. A reversible live prose edit reached Gandr input in
0.264s and served HTML in1.861s (restore0.269s/0.416s); sources are restored and
5575 remains running. Evidence: build/website-efficiency/qualification.json.
B335 remains partial for further profile-led work, not a full-site speedup claim.

December30 B335 prerequisite input narrowing complete: website catalog/host and
generator inputs follow actual recipe imports/launcher declarations rather than
invalidating every compiler proof. Documentation verification declares its own
recipe closure. Real subprocess checks cover both unused metadata reuse and
consumed-catalog invalidation; actual auth/stream/choice recipe coverage is saved
in build/website-efficiency/. SDK cache/coordinator code is no longer treated as
a bundled compiler input. Broad framework/compiler roots remain conservative.

December30 B335 verification-plan batching complete: one native query supplies
the13 core-demo profiles instead of13 launcher/bootstrap invocations. Canonical
bytes and159 source inputs match, failures emit no partial plan, and the focused
warm observation improves0.991s→0.209s. Reuses the existing Goose plan emitter;
no new cache or application build. Evidence: build/website-efficiency/.

December31 priority decision: finish B100/B027 SSG/export and deployment
configuration before additional B034/B114 component caches, cached shells/late
slots, compressed-fragment composition or KV/R2 cache backends. Preserve current
complete-page identity/gzip/Brotli caching and the deferred research. This records
sequencing, not authorization to start another implementation task.

December30 B034/B114 component-aware server proposal: cache compiler-proven static
runs and eligible input/dependency-keyed render artifacts with encoded variants;
review partial prerendered shells carrying symbolic request-local slots and typed
resumption metadata. Preserve lifecycle/cleanup, context/data freshness and
code/schema identities; cached bytes are not shared live owners. Components need
not each force a compression reset. Gzip members can concatenate; Brotli requires
prepared self-contained parts, not arbitrary completed files. Pinned STREAM_OFFSET
and Varnish ESI are relevant precedents. Current B366 Goose-owned whole-response
gzip proceeds; caching/fragment composition remains a recorded proposal under
the existing IDs, not another immediate implementation task. See roadmap/B114.md.

December30 B366 background gzip review: the remaining sharing is the exported
Goose image/runtime, not goose-compress's Encoder API. Keep the lease; evaluate
ordinary per-worker Goose encoding plus a native already-encoded send seam
before selecting a new ABI. Static/dynamic parity, retained streaming state,
cleanup and shim globals remain feasibility checks. Parallel server discussion
now separates provider/launcher ownership from per-request connection reuse,
copies, scratch and loop-delay measurements. No parallel gzip or speedup is
claimed by this review; see roadmap/B366.md and transport-contexts.md.

B001/B015 follow-up found during profiling: seven native-Goose Learn source
bundles lack their imported/generated helper closure and therefore correctly
remain labeled source-only by delivery checks. Before attempting to make them
standalone, derive the missing source/build dependencies and separate generated
extensions/native adapters; do not cache them as successful apps or copy broad
repository snapshots. Examples include failure-runtime, routing-query, auth,
i18n and prompts. This is a packaging/source-closure review, not implementation
authorization for new native profiles; the current161 archive bytes are retained.

December30 B366 per-owner Brotli increment complete: opt-in independent Goose
loops own their Brotli loader references, function tables, encoder counts and
budgets. Gzip/auth/SQLite keep the exclusive lease. The focused two-owner proof
passes retained streams, real round trips, budget release, sibling survival and
the prior task/workspace/cancellation trace; its native companion checks capacity
rejection and live-owner release guards. Existing gzip/br/deflate streaming
checks pass. Evidence: build/owner-loops/; limits: transport-contexts.md. Budgets
are per owner, so aggregate launcher budgeting remains open. Next proposed B366
slice: gzip image/workspace isolation, followed by explicit DB/auth sharing; no
new slice started.

December30 B366 Goose-owned complete-response gzip increment complete:
packages/server/native/gzip_response supplies an optional caller-owned Workspace
with one reusable goose-compress Encoder and output buffer per Goose worker.
The native seam validates metadata/negotiation and copies accepted encoded bytes
into transport-owned output before returning. Independent owners need no shared
gzip image/provider lease for this path. The two-worker socket proof checks exact
round trips, repeated workspace reuse, identity fallback/exclusion, invalid
metadata rejection and sibling shutdown; the existing gzip/br/deflate streaming,
drain/disconnect and admission regression also passes. Evidence:
build/owner-gzip/checks.json and
build/website-efficiency/gzip-legacy-stream-regression.log. Streaming gzip and
the normal application launcher still use the existing path. No throughput,
aggregate-memory, static FTLC or full application-worker claim. B366 remains
partial; B369/B362/B370/B371 remain intentionally deferred.

**B002 — Static async refresh retention:** a staged downstream refresh and
local scalar write keep pending upstream work and publish the resulting values
together. The dependent-signal conformance fixture covers this case. B002 stays
partial. See [B002](../roadmap/B002.md#retain-upstream-work-during-a-downstream-refresh).

**B001/B089 — Learn and source presentation:** typed Markdown renders pipe
tables and groups adjacent source and Output blocks into one card. Project
previews use compact file trees with branch lines and reduced-motion-aware
folder transitions. Project file pickers, code and any verified output share
one card with distinct panel backgrounds. Source views have definition links
and a separate line-number gutter. See [Markdown templates](../reference/markdown.md).

**B001/B089 — Reading and preview polish:** numbered Markdown lessons render as
ordered lists, including indented item continuations. Example panes soft-wrap
long lines at the available width and preserve the copied source. Preview tabs
open directly to the running component. Single- and multi-file Code tabs use
the same rounded card. The ancestor-context lesson starts with one provider
and one consumer before introducing nearest-provider lookup and callbacks. The
introductory Counter now runs in Learn’s Preview tab from the same source as
the landing page. Standalone code panels omit redundant path labels. Reactivity
introduces writable signals, derived values and effects before Ancestor context.
The locale-effect example lives in the Internationalization guide. The
Reactivity lesson pilots animated transitions between three compile-checked
Counter revisions. See [Website animations](website-animations.md#reactivity-code-revisions).

**B338 — Event-driven open-tab refresh:** filesystem-site development holds
a browser request for input and publication notifications. The host queues
its route when inputs change. The tab retains the last successful page on build errors,
and reloads only after a new revision is ready. Unopened routes remain on
demand. See [B338](../roadmap/B338.md#wake-open-tabs-on-file-notifications).

**B059 — Mixed-content formatting:** multiline children get their own line
at an existing whitespace boundary; tight inline text remains adjacent to
the child. The text-inputs lesson places each control under its label text.

**B089 — Learn structure:** the ownership article explains who owns writable
state and when dependent values appear together. The text-field and textarea
walkthrough lives with form controls. The existing ownership lesson URL stays
available.

**B082/B296 — Terminal styling:** native scaffold questions and the default
template use ANSI styling on interactive terminals. Build progress frames use
cyan with the existing capability detection and plain-output fallbacks.
