# Gandr — a signal-native full-stack language

**An experimental full-stack language designed for LLM coding agents and the people directing them, with native servers and WebAssembly clients.** Gandr is built on Goose; GSX is the current JSX-style component format.

**Beta:** Gandr is under active development. APIs and supported features may change between SDK versions.

The prepared 0.1 SDK includes a compact [offline authoring pack](docs/sdk/index.md)
with agent guidance, profile limits, editor setup and recovery/reporting
instructions. [SDK delivery checks](docs/design/sdk-delivery-checks.md) compile the same
canonical Learning sources with the matching installed tools. See the [release-readiness record](docs/design/core-0.1-readiness-pack.md)
for exact local qualification; final release version/channel remain separate.

See [release notes](CHANGELOG.md) for SDK versions and installation changes.

Our goal is a full-stack language and framework that:

1. **Makes full-stack code simple, concise and reliable for LLMs to author.** Avoid repeated compiler repair cycles to work through Rust lifetime issues; keep language conventions and feedback clear.
2. **Builds faster than Rust.** Keep the edit, compile and test cycle short.
3. **Runs faster than SolidJS, Svelte and Vue.** Target fast reactive browser applications through Goose-compiled Wasm.
4. **Is memory safe without a large runtime or garbage collector.** Build on Goose's compiler-managed memory model.

These are the project's targets, not achieved performance or safety guarantees. The current examples and stored benchmarks show where we stand.

The central goal is to make fast full-stack applications simple and concise enough for LLM coding agents to author reliably. This repository contains a compiler written in Goose, working native/Wasm experiments, and an evolving language design. It is not yet a production framework or a complete language implementation.

Design/specification documents and the durable backlog live in [docs/design](docs/design/); [docs/README.md](docs/README.md) explains the repository documentation layout.

The release roadmap starts with **0.1 Core Language**, followed by **0.2 Framework and Developer Workflow**, **0.3 Batteries Included / Extensions**, **0.4 Benchmarks and Optimization**, and **1.0 Stabilizing**. The first Git publication is a source-readiness checkpoint, not a release. Unversioned proposals and later research stay separate. See the [release plan](docs/design/release-plan.md); the initial source snapshot includes working and partial features.

## Why this project exists

Toby Traylor describes the project's origins, influences, and use of OpenAI
Codex in [History and use of AI](docs/learn/why-gandr.md#history-and-use-of-ai).

An agent building a website repeatedly writes code, compiles it, repairs errors and tests behavior. We want fewer concepts, less coordination boilerplate, clear types and diagnostics, and fast feedback—while retaining efficient native execution and a small browser delivery.

**Design assertion:** static types, compiler checks and lint rules give LLM coding agents useful guardrails to catch and repair mistakes while authoring. We want fast, thorough feedback with source locations, clear explanations and supported fixes, paired with a minimal vocabulary and minimal language-required bookkeeping, including manual lifetime annotations. This guides the design; it does not establish an agent-productivity benchmark or imply complete diagnostic/lint coverage in the prototype.

[Goose](https://github.com/aardappel/goose) is the foundation because its compiler-managed data stacks and inline values offer arena-like allocation and reclamation without a garbage collector or handwritten lifetime annotations. The hypothesis is that this can combine straightforward authoring with systems-level performance, reducing the ownership-repair burden encountered in Rust and the runtime overhead associated with other approaches.

Those are goals to measure, not established superiority over Rust, Go or TypeScript. Goose has runtime support, and a web framework still needs scheduling, I/O, memory management and browser integration. No garbage collector does not automatically mean tiny Wasm or a smaller complete application.

Application logic should remain Goose/Gandr: a native backend and a browser Wasm client, with a thin JavaScript host for browser capabilities. The intended client target is Wasm rather than generated JavaScript application logic. We also want to dogfood the language: the GSX compiler itself is already written in ordinary Goose.

## Design influences

| Reference | What it contributes |
| --- | --- |
| **Goose** | Base syntax, types, memory model, compile-time function arguments and trailing blocks; native compilation and the implementation language for our compiler/runtime |
| **[Solid 2.0](https://docs.solidjs.com/)** | Inspiration and guidance for fine-grained reactivity, async behavior and high-level API design, including coherent publication, effects and UI boundaries. The functionality target remains 2.0, excluding removed 1.x APIs. |
| **[Leptos](https://github.com/leptos-rs/leptos)** | Inspiration and engineering guidance for Wasm browser integration, ownership, SSR/client agreement, packaging and code splitting. Its Rust syntax and ABI are not adopted automatically. |
| **[Par](https://par.run/)** | Dependency-driven concurrency, progressive composition and structured ownership. We selectively borrow ideas rather than adopting universal linear values, full session types or an all-values-as-channels foundation. |
| **JSX-style composition** | An initial component authoring form using Goose expressions and GSX markup. Svelte-style templates remain a later evaluation. |

SolidJS and Leptos guide the design in service of the goals above. Our direction is **Solid 2.0-inspired behavior, Leptos-informed Wasm engineering, Goose-native authoring, and selected Par-inspired execution ideas**. The [Par adoption ledger](docs/design/par-adoption-review.md) records both adopted and deferred ideas and when to reassess them.

## The language in a small example

This is **supported GSX**, taken from [Minimal.gsx](examples/reactivity/Minimal.gsx):

```gsx
fn Counter(start: i64) {
    signal count = untrack(start);
    signal doubled = count * 2;

    return (
        <button onClick={() => count++}>
            Count: {count} · Doubled: {doubled}
        </button>
    );
}

fn App() {
    return (<Counter start={2} />);
}
```

- `signal count = untrack(start)` creates independent writable state seeded once.
- `signal doubled = count * 2` declares a read-only derivation inferred from its reactive dependency.
- Signals use bare reads and ordinary assignments; authors do not call getter functions or maintain dependency masks.
- The compiler generates shared Goose model code, native SSR and browser Wasm bindings. Scalar writes stage and commit together before DOM updates and effects.

Effects use Goose-style trailing blocks: `effect(doubled) { value => print(value); }`. The default synchronous profile also supports ordinary Goose helper calls and multiple scalar-handle cleanup registrations through a support module, with registration-time integer/boolean and bounded owned UTF-8 cleanup arguments. Cleanup runs in reverse registration order before a changed apply or disposal; equal triggers retain resources. Scalar, bounded-text and bounded record trigger values suppress semantic duplicates, including nested string, boolean and integer fields; effect bodies can read record members. A private static async view also supports i64/bool/bounded-string helper effects after coherent DOM publication; synchronous scalar-handle cleanup is also supported there. Cleanup for string triggers, text cleanup arguments and UI/owner composition remain gated. See [async-view helper effects](docs/design/async-view-effect-helpers.md). General captures and asynchronous cleanup remain pending. See the [implemented language contract](docs/design/solid-language-prototype.md) for restrictions.

## Async execution and streams

Mutable scalar, bounded UTF-8 and declared-record locals can be replaced across waits; immutable aliases retain their previous owned values. Payload storage stays bounded and append-only until invocation disposal.

The bounded async compiler starts independent reached `let` initializers together and waits at their consumers. The [actual request example](examples/compilation/Requests.gsx) and [compiler walkthrough](docs/design/compilation-example.md) show the generated Goose and verified native/Wasm startup trace. Pure intermediate calculations do not impose an unnecessary request barrier. Real input dependencies, ordinary branches, short-circuit expressions and explicit `await` still constrain execution.

Event-triggered actions and native server-function adapters also carry bounded
CPU continuations through the existing task protocol. Native/Wasm, deterministic
timer-host and sanitizer checks cover cancellation, deadlines and stale wakes;
this is not general preemption or a fairness guarantee. See the
[continuation source group](website/routes/learn/examples/server-continuations.gsx).

Optional type annotations check the existing component signal/let and async
local value kinds without conversion or extra subscriptions. Async functions
and their pure helpers also support ordinary `else if` chains. See the
[signal](docs/reference/signal.md) and [async](docs/reference/async.md) contracts
for profile-specific types and bounds.

`let` evaluates once; `signal` establishes an ongoing reactive computation. This behavior comes from Gandr's generated continuation frames, not upstream Goose alone. Solid2 also supports concurrent work through eager memos and upfront requests; early dispatch itself is not unique to Gandr.

Keep three concepts distinct:

| Concept | Meaning |
| --- | --- |
| Task | One eventual outcome |
| Signal | A current value whose changes invalidate dependents |
| Stream | Successive occurrences or chunks, consumed progressively |

A download can produce a stream of byte chunks that are transformed and written without collecting the whole file. Processing many files should allow bounded concurrent execution with explicit input-order or completion-order result delivery. Known per-item stages can become resumable frames, allowing a later stage to run as soon as that item's inputs are ready, without waiting for every other item to finish the preceding stage.

We prefer reusing Goose functions and trailing blocks over inventing several equivalent pipeline syntaxes. Exact processing APIs, async syntax and stream contracts remain under design. The [typed task runtime](docs/design/task-api.md), [stream library](docs/design/stream-runtime.md) and [component output runtime](docs/design/region-runtime.md) are working foundations, not proof that the entire authoring model exists.

The [bounded child task registry](docs/design/dynamic-child-tasks.md) connects
component generations to canonical tasks, with exclusive cancellation and
queue-drained reuse. It is an internal runtime foundation; dynamic GSX children,
output replacement and general cleanup remain open.

Bounded async functions and generated server calls now also return owned UTF-8 strings and flat typed records. See [the value contract](docs/design/async-values.md) and [live source-backed example](http://127.0.0.1:5575/learn/examples/async-records). These are first-slice limits: argument storage is derived from each admitted signature, while records have up to eight fields and strings have 256 UTF-8 bytes. Local standalone/async-view results also support declared nested records with at most two levels and eight scalar leaves, including owned UTF-8 text; completed native state resumes without refetch. Nested server/action wire codecs, collections and rich errors remain pending.

Authored records can also retain nominal fieldless enum fields in standalone
functions and private static async views. The source compiler validates ordinal
payload cells before copying them into typed enum state; invalid tags fail
before publication. Ordinary Goose record adapters with enum fields remain
limited to default synchronous and standalone async code. Public scalar enum
server calls are a separate supported boundary; enum-bearing record RPC codecs
remain gated. See [the value contract](docs/design/async-values.md).

Synchronous helpers in the async profile also return bounded owned text and use
ordered pure local `let` bindings, `if`/`else` and typed returns. A helper waits for its
async arguments before invocation; its body does not suspend on parameter reads.
See [the checked helper example](examples/async_helpers/Functions.gsx).

Defined local async functions additionally accept shared flat-record arguments containing integers, booleans and bounded text. Their owned fields survive suspension and nested calls. The imported-helper bridge also accepts already-declared nominal nested record arguments and results in the default, standalone `--async` and private async-view profiles, with owned UTF-8 text checks; standalone async retains its two-record-level/eight-leaf bound and the default profile keeps its existing depth/expanded-size guards. Nested RPC/server-function codecs, actions and collections remain outside that qualification. Local synchronous GSX helpers inside async profiles may call ordinary imported functions with i64/bool or nominal fieldless-enum signatures; richer imported values require async lowering. Generated server calls also accept bounded flat-record arguments through schema-ordered owned request codecs; the current framed request body is limited to384 bytes. See [server request codecs](docs/design/server-functions.md). See [the record-argument contract](docs/design/async-record-arguments.md). Signature-derived argument storage replaces the old four-parameter implementation limit. A source-less async signal such as `signal application = loadApplicationName();` runs once per owner, publishes with the coherent view and resumes without refetch. See [the zero-argument example](http://127.0.0.1:5575/learn/examples/zero-arguments); explicit same-input refresh/retry is now a bounded event action; returned refresh promises remain pending. Bounded Loading/Errored/Reveal profiles are implemented separately.

The ordinary static async-view profile now supports eight async signals, with native lifecycle and actual Chromium/Firefox update/resumption checks. Sixteen signals exhausted the pinned browser compiler's activation stack; that failed attempt is documented instead of claimed as supported. The 63-field bound and separate task/network admission limits remain. Generated async programs now use conservatively sized fixed frame tables and value slots rather than the maximum layout for every job. See [frame layout and evidence](docs/design/async-frame-layout.md). See [capacity and memory evidence](docs/design/async-capacity.md).

An opt-in [initial streaming profile](docs/design/compiler-output-streams.md) now compiles supported static GSX into typed output producers and native chunked HTTP: available shell HTML, pending slots, out-of-order patches and a final completed state that activates without refetch. It is a read-only initial-render slice with six intrinsic tags, scalar values and32 output regions; static Loading fallbacks and direct Reveal ordering are supported, while nested streaming boundaries, Errored, dynamic children and partial activation remain separate. [Live example](http://localhost:5575/docs/examples/streaming-output).

The [nested Show slice](docs/design/conditional-children.md) adds nested unkeyed boolean branches with reserved slots, fresh remount generations, descendant cancellation and late-result protection. Selectors use always-live inputs; nested keyed branches and arbitrary dynamic component types are rejected.

The default component profile reuses components and record declarations through project-local GSX modules such as `import .shared.card;`. Private async-view entries now reuse that component loader: the [shared-state example](examples/async_app_state/README.md) imports two conditional views, preserving root state and synchronous owner callbacks in one resumed Wasm instance. This is view composition, not cross-route URL navigation. A bounded ordinary-Goose package bridge additionally supports qualified scalar, enum, checked UTF-8 text and bounded nominal record helpers on native and Wasm, including nested records and bounded text fields in record results, with compiler manifests recording dependencies and package roots for page caches and consumer builds. The generated-message i18n package drives a live GSX locale/plural example through that same helper bridge. Portable relative Goose helper closures are checked transitively, including dependency hashes and cycle/capability rejection. General package imports and richer native/browser visibility remain pending. See [the module contract](docs/design/application-modules.md) and [live example](http://localhost:5575/docs/examples/modules).

Synchronous components support zero-argument, scalar, bounded-text, bounded flat/nested-record and imported-enum owner callbacks, plus bounded nested record values with whole-member or nested-field draft updates. Local bounded nested async results are supported; nested RPC and keyed collection values remain separate. Static async-view checkboxes can update a boolean input and its dependent async result; static async-view selects and radio groups can similarly update bounded text inputs. Dynamic form controls remain separate work. Default bounded lists additionally allow indexed flat-record draft edits while retaining keyed row state, and keyed rows can receive typed checkbox changes. These are separate from runtime-sized experimental collections.

The experimental client-collection profile also supports keyed row-local i64/bool
sources, readonly memos and explicit scalar props through static children.
Generation-owned scalar effects publish after DOM bindings and release helper
handles on rerun, removal and disposal. Component-level row `onSettled` setup
runs once per generation and can own scalar handles through existing cleanup
pairs. Direct row event lifecycle callbacks preserve call
order across owners, publish scalar continuations before drain return, and reject
queue overflow before event writes. Named void row functions can group those
actions while keeping the same ownership checks. The [source-backed row example](examples/reactivity/RowState.gsx)
has an executed O2 Wasm trace. Collection SSR, shared async transactions and general dynamic
lifecycle composition remain open; see [client collections](docs/design/client-collections.md).

A separate private async collection shape supports one i64 result per stable-key
row, with Loading, per-row refresh, cancellation and stale-generation rejection.
Refresh retains ready content until its replacement settles. Direct i64 member
arguments may change; the row holds its props/result snapshot until replacement
output is ready, while siblings progress independently. Retained keys keep
requests through reorder and unrelated prop changes. It is limited to 32
rows without row lifecycle composition or SSR. A lexical Errored per row
handles safe failure/retry while siblings continue; unhandled failure closes the
collection owner. See [async collection rows](docs/design/async-collection-rows.md)
and [the source](examples/async_rows/Rows.gsx).

## Components as scoped asynchronous composition

The new component model treats components as async-capable functions constructing renderer-neutral structure. Invocation immediately establishes an **`OutputHandle`** and starts eligible work. A **`ComponentInstance`** owns the state, pending work and live output stream; parent structure can reference children before their content is ready.

This is distinct from Goose memory regions/arenas. The component-output runtime in `packages/runtime/output` and its `/regions` demo URL refer to output scopes, not a new memory allocator.

For web rendering, ready static structure can serialize immediately. Independent children can progress out of order while retaining their document positions. One shared initial-render wait deadline prevents repeated components from accumulating individual wait delays. At a pending position after that deadline, the renderer emits a slot/fallback, continues the page, then places later content into that slot. A render wait budget does not cancel the underlying query; operational deadlines are separate.

The renderer interprets the produced structure; components do not fundamentally return completed HTML strings. The initial implementation targets HTML/DOM. Other interpreters are a possible architectural extension, not an implemented multi-platform framework.

Additional agreed directions, still requiring compiler work:

- Scoped work cannot silently become orphaned; intentional longer-lived work requires ownership transfer.
- Selected exclusive resources get use-after-consumption checks plus scope cleanup, without making every value strictly linear.
- Typed failures propagate through dependencies, with local recovery and explicit per-item outcome collection.
- Bounded inherited component inputs use `from (...)` and resolve by name/type from the nearest rendered ancestor. Scalar, nominal record/enum and typed callback inputs are implemented; general interface matching remains open.
- Shared data retrieval and cached rendered output are desired but deferred. Cache validity must include relevant inherited/ambient dependencies, not only explicit props.

The [component source and ordinary-function expansion](docs/design/component-stream-example.md) explains the proposed authoring model. The [design discussion](docs/design/par-design-discussion.md) preserves decisions, alternatives and open contracts.

## What works today

| Area | Tested implementation | Important limit |
| --- | --- | --- |
| GSX compiler | Written in Goose; scalar/record signals, static composition plus bounded resumable keyed `For` with direct integer/owned UTF-8 key fields or bounded computed integer selectors; experimental client collection profile emits a cached DOM template for runtime-sized lists and stored UTF-8 labels | Resumable backend retains eight slots for flat lists, or two levels/two slots per list for bounded nesting, within 63 fields; text-key pages keep the integer-only diagnostic `group_key` accessor fail-closed. Client collection profile has a 20,000-row synchronous bound, 256-byte strings, scalar row state/lifecycle and a separate 32-row stable-key async shape with scalar effects/cleanup and readiness-aware lifecycle; SSR/resumption, shared async transactions and nested collections remain pending |
| Conditional CSS classes | Static strings, boolean class objects and arrays in synchronous GSX; SSR/resumption and changed-token DOM writes | Literal class names, strict booleans and nonoverlapping tokens; no general dynamic object maps or stylesheet type checking. [Contract](docs/design/conditional-classes.md) |
| Typed component callbacks | Synchronous owner handlers, keyed forwarding, bounded inherited operations and pure returning projections retain their original owner dependencies; static void async-view callbacks support inline flush | Synchronous keyed flush rechecks generations; async-view publication holds pending frames. General async handlers, actions and escaping closures remain outside this slice. [Contract](docs/design/component-callbacks.md) |
| Typed DOM refs | Static per-instance HTMLElement slots use matched scoped browser bindings for checked focus/blur without serializing DOM handles | Sixteen slots; static readonly ref props retain parent ownership, and one leading focus/blur may precede pure i64/bool writes in a static default handler. Keyed focus/blur events use row generations; keyed ref slots remain unsupported. Focus failure preserves the queued writes, and focus events defer until the outer export returns. Dynamic, async/keyed/action refs and broader mixed operations remain unsupported. [Contract](docs/design/logical-dom-refs.md) |
| Developer workflow | Goose-written `new/check/build/export/dev` commands, an external single-root starter and a filesystem-site profile with per-page browser Wasm or plain-host static export | The local Linux-x64 tool bundle includes pinned Goose/native-Wasm tools and runs without consumer Python/Node; system C/pkg-config/libuv remain required. The single-root profile has four content-verified cached stages; filesystem sites reuse verified unchanged page GSX, Wasm and native hosts. From the project directory, `gandr dev --watch` debounces normal app edits, retains the current backend on compilation failure and reloads the browser after success. CSS refresh and opt-in single-root scalar replacement preserve their supported browser values. General rich/async state migration and package visibility remain pending. [Commands](docs/design/developer-cli.md) |
| Cross-target tasks | Typed owned results, parallel joins, deadlines, cancellation and stale-completion protection | Shared runtime; compiler integration currently limited to the scalar profile below |
| Compiled async functions | Goose-written `--async` profile generates scalar function frames, independent/dependent calls, explicit await, branch barriers and owned completion on native/Wasm | Signature-derived bounded scalar/text arguments, nominal fieldless enums and supported records; bounded text/nested record results and typed local enum helpers; bounded frames/tasks and explicit capability adapters; separate async signal bridge below; no local recovery. [Contract](docs/design/async-compiler.md) |
| Async GSX signals | Separate `--async-view` profile starts user-defined functions, holds coherent refreshes, supports explicit same-input retries, cancels affected work, and resumes completed SSR without refetch; one source/memo-selected conditional async initializer starts only its selected call | Static child lifetimes, independent updates and coherent shared changes; up to eight total async signals in the ordinary profile. A bounded Show slice mounts/removes nested unkeyed boolean children; arbitrary dynamic lists and partial activation remain open. Bounded Loading/Errored/Reveal composition is available in the static boundary profile. Nested Loading adds nearest-boundary first-readiness fallback and retained refresh content. [Contract](docs/design/async-signals.md) |
| Async control previews and status | Direct scalar `latest` controls and rendered `isPending` queries preserve reactive identities through readonly component props while ordinary content/effects stay coherent | Private static async-view only; initial SSR waits for a valid image. Event/initializer pending queries, boundary/dynamic status and general expression suspension remain open. [Contract](docs/reference/latest.md) |
| Loading boundaries | Nearest-boundary nested readiness, static intrinsic or pure component fallback with literal scalar props/static Children projection, retained coherent refresh, eager child/sibling work and conditional remount reset | Up to eight boundaries (sixteen with Reveal), one component or direct built-in boundary child; completed-only SSR resumption. Handled error output satisfies only guarded readiness. Reactive/async fallbacks, external async props, Loading on/reset, nested error escalation and broader streaming composition remain open. [Contract](docs/design/loading-boundaries.md) |
| Reveal ordering | Eager sibling work with sequential/together/natural first visibility, collapsed tails, retained refresh and independent keyed whole-group replay | Direct Loading/Reveal slots and static policies, including nested groups and nested Loading. Static error composition supports guarded slots or a whole group, including nested error scopes; keyed membership, fallback-thrown escalation and streaming remain open. [Contract](docs/design/reveal-boundaries.md) |
| Basic forms | Controlled text/number strings, single selects, named radio groups and local submit handlers with native constraint validation | Default static and selected private async-view controls; keyed checkbox has a separate bounded slice. No multi-select/dynamic options, general FormData or automatic server mutation. [Contract](docs/design/dom-forms.md) |
| Errored boundaries | Typed named safe fallback, scoped retry, retained local state, independent sibling progress and completed-error SSR/resumption; direct Show membership can hide, retire and reopen a child in the same owner | Up to eight static scopes and pure fallbacks, with nearest handling and independent retries; runtime-sized client collections separately support one guarded async result and retry per row. Nested dynamic errors, fallback-thrown escalation, rich RPC errors or general local catch remain open. Two independent server error scopes have separate native/Wasm and controlled typed-RPC proof; nested server error trees remain open. [Contract](docs/design/errored-boundaries.md) |
| Owned failure/retry groundwork | Canonical Goose state tracks safe failures and scoped reset authority in generated async jobs; native/Wasm/sanitizer checks | Internal lifecycle interop; the separate Errored slice now connects this foundation to error DOM and completed-error resumption. [Contract](docs/design/failure-runtime.md) |
| Typed server functions | Separate server input generates native bodies, browser POST references and a public registry; read results feed ordinary async signals | Bounded arguments/results, public demos and restricted loopback POST. Bounded request-context/auth and SQLite-read examples are implemented separately; general policy, database durability and rich errors remain open. [Contract](docs/design/server-functions.md) |
| Explicit server actions | A form event invokes a typed server-only write; confirmed scalar results and pending state publish through ordinary signals | Separate static action profile with queued scalar/owned UTF-8 preparation and app-owned pending proposals. General concurrent optimistic transactions, automatic retry/revalidation, database durability and auth remain open. [Contract](docs/design/server-actions.md) |
| Forms and DOM attributes | Controlled text/textarea and number-string controls, checkbox, radio and single-select controls; local submit and native validation; typed aria/data metadata, hidden visibility and native progress | Bounded static profiles; no dynamic options, general FormData or arbitrary event objects. Hidden retains state rather than disposing it. [Contract](docs/design/dom-forms.md) |
| Event streams | Initial bounded operators including debounce, interval, sampling, combine-latest and zip | Scalar/tuple payload subset; not generic GSX stream lowering |
| Component output | Typed child streams, bounded output, shared render deadlines and late patches; an opt-in compiler profile now generates initial producers and native HTTP streaming from static scalar GSX | Six intrinsic tags without attributes, scalar value slots and32 output regions; static Loading and direct Reveal are supported; nested/Errored streaming boundaries and dynamic output remain pending. [Contract](docs/design/compiler-output-streams.md) |
| Native server | Libuv-backed nonblocking HTTP prototype with concurrent operations and bounded blocking-work isolation | Restricted HTTP transport; not production-ready |
| Typed Markdown metadata | Required string/bool/i64 frontmatter flows through typed GSX layouts into static content | No optional/default fields, dates, arrays or nested YAML. [Contract](docs/design/markdown-content.md) |
| Static export | Synchronous filesystem routes emit build-time HTML and matched CSS/JS/Wasm for static hosting | Whole-site export and per-route prerender selection with a mixed-host manifest are supported, including GSX/Markdown layouts and bounded public assets. Dynamic parameter enumeration, regeneration and automatic consumer deployment adapters remain open. [Rendering guide](docs/learn/building/rendering.md) |
| Cloudflare website hosting | Gandr's documentation site serves static pages and assets through Workers Static Assets, with Goose server Wasm for typed calls, actions and streaming | This website deployment is live on [gandr.dev](https://gandr.dev). The generic installed-SDK adapter is not yet packaged; native SQLite and email/password/session previews are Code-only there. [Current scope](docs/learn/building/rendering.md#cloudflare-hosting) |
| Document head | Static `Title`/`Meta` in GSX, component-level defaults/overrides and escaped native head output | Reactive head updates, disposal restoration and richer head components remain pending |
| Browser bindings | Goose-written generator reads pinned WebIDL and emits typed ordinary Goose plus matching JS capabilities; 23 selected operations, checked outcomes, scoped callbacks and text-Promise polling | Subset frontend; no full browser catalog, automatic callback capture, B003 Promise adapter or broad GSX integration; static logical HTMLElement refs reuse this binding layer. [Contract](docs/design/browser-bindings.md) |
| Optional packages | Native auth/session and typed SQLite foundations, generated translations, eight native UI primitives, and a static text posting index with shared native/Wasm queries | Experimental bounded packages, not full Better Auth/Drizzle/Paraglide/shadcn/Pagefind compatibility; website search UI and broader extension integrations remain pending. Bounded GSX imports of ordinary Goose helpers are implemented. [Packages](packages) |
| Binary resumption | Validated fixed-schema state copied into final Wasm storage while preserving existing DOM | Not arbitrary memory snapshots, reference graphs or transfer of live server tasks/sockets |

The regression suite covers native Goose, Wasm, Chromium and Firefox, including **33 resumable keyed-rendering checks**, **81 component-output checks**, **58 site checks**, **23 routing/build checks**, **17 document-head checks**, **13 compiler CLI checks** and **11 highlighter checks**. Separate on-demand suites cover **74 experimental client collection checks**, saved-result publication checks, **24 generated browser-binding checks plus 16 generator CLI checks**, and the pinned upstream benchmark itself. Native keyed-state and region/runtime conformance also pass ASan/UBSan; environment-specific sanitizer limits are documented in their contracts. Historical test reports are retained outside Git; see [evidence retention](docs/design/evidence-retention.md). Published benchmark data remains in [results/framework-benchmark](results/framework-benchmark).

The first scalar async compiler adds [66 native/Wasm/HTTP checks](docs/design/evidence-retention.md), [31 CLI checks](docs/design/evidence-retention.md) and native [ASan/UBSan cases](docs/design/evidence-retention.md). Those archived checks describe the original scalar milestone; current increments use focused native/Wasm/browser checks and source-backed previews. The separate [async signal/component slice](docs/design/async-signals.md) adds coherent held refreshes, dependency chaining and completed SSR/resumption. [46 runtime checks](docs/design/evidence-retention.md), [14 CLI checks](docs/design/evidence-retention.md) and 53 combined async sanitizer cases pass, at that milestone. Later bounded ownership, UI boundaries and recovery are described in the current contracts above; the latest batch has not rerun the whole suite.

The client collection renderer now has [general commit-time dirty-row discovery](docs/design/collection-dirty.md) for arbitrary synchronous helper edits. It compares logical row fields and refreshes changed positions, with conservative structural/scalar/opaque paths. It still scans to discover changes and is not a general field-level store. Correctness and quiet Goose-only performance checks pass: update script time fell 36% while total was unchanged; dense no-op-DOM diagnostics remain 4–5% slower. The [optimization roadmap](website/routes/optimizations.gsx) and [Gandr/Leptos tradeoffs](docs/learn/leptos.md) distinguish this measured development change from the archived performance matrix.

Small browser modules are an aim, not an assumption. The current component-output demo measures 144,276 bytes raw / 49,604 bytes gzip; total delivery also includes host JavaScript and state. The [filesystem page build](docs/design/routing.md) now generates one module/state handoff per interactive route and omits Wasm for static docs. Client-router lazy navigation, independent islands and shared Wasm libraries remain future work.

## Architecture

```text
GSX source
    → compiler written in Goose
    → generated Goose model and entry points
        → upstream Goose → C compiler → native executable
        → goose-to-wasm compiler → browser Wasm

Shared Goose runtime/model logic
    ↔ native I/O capabilities, including libuv transport
    ↔ browser capability bridge and DOM/output placement
```

The compiler should generate dependency wiring, task frames and dispatch rather than exposing those mechanisms to application authors. Existing handwritten graph/frame examples are runtime validation fixtures, not the intended final API.

The first complete [ToDo example project](examples/apps/todo/README.md) uses the experimental client collection profile for editable tasks and browser persistence. Its source/build files are displayed directly in the example explorer; 19 Chromium/Firefox checks cover the selected scope. Native backend persistence, general forms and full store compatibility remain pending. The default backend also supports [bounded flat-record draft updates](docs/design/store-updates.md), without field-level tracking.

## Try the examples and development server

For editor colors, install the local [VS Code Goose/GSX extension](editors/vscode/README.md). It includes TextMate highlighting for source files/Markdown examples and GSX Format Document through the Goose-written `scripts/gsxfmt`; no language server is required. See the [formatter contract](docs/design/formatting.md).

The project's own [landing and documentation site](website/README.md) is built from discovered [GSX route files](website/routes/index.gsx), with [shared components](website/components.gsx), CSS and a thin Goose asset/document shell. Learn and Reference pages use [Markdown with typed GSX templates](docs/design/markdown-content.md); live examples run in page-specific browser Wasm. The native renderer supplies local development and build-time HTML. On [gandr.dev](https://gandr.dev), Cloudflare serves prebuilt pages/assets directly, while backend interactions and live HTML streaming execute Goose server Wasm. Static docs need no application Wasm. [Routing conventions and limits](docs/design/routing.md) include verified page-build reuse.

The pinned setup targets Linux x64. Contributor builds need Bash, Git, curl and tar for the tool bootstrap, plus a C toolchain, Python 3, `pkg-config`, libuv and SQLite development files. Building this repository’s website also runs embedded-example verification using Node.js; browser/editor checks additionally use npm dependencies and Playwright. The [SDK bundle](docs/design/tool-distribution.md) includes Goose and the Wasm toolchain, and removes Python/Node from the consumer workflow. Beta SDK archives and the one-line installer are hosted on [GitHub Releases](https://github.com/tobytraylor/gandr/releases); private-beta access currently requires an authenticated GitHub CLI. SDK updates preserve per-project version pins. See [installation and versions](docs/learn/installation.md). The installed native server does not run Node. The source, license and release-readiness boundaries are recorded in the [provenance guide](docs/design/source-provenance.md).

For an installed application, work from its `build.goose` project root: run
`gandr check`, `gandr build` or `gandr dev --watch` without a redundant path.
Version-matched offline cards are available through `gandr guide list` and
`gandr guide diagnostics --json`. A prepared Learn download can be copied with
`gandr new my-example --from /path/to/unpacked-example`; follow its README to
distinguish an app, native program or specialized source bundle.

Local listeners use **5575–5599**, configured in [config/ports.json](config/ports.json) and registered in the shared local inventory: landing/reactor **5575**, original prototype **5576**, and fixed test ports inside the block. See [port allocation](docs/design/ports.md) for the mapping and launch instructions.

```bash
bash scripts/install-toolchain.sh
# First checkout only: prepare a local preview without receipt claims.
make build BOOTSTRAP_EXAMPLES=1
make run
```

For website editing after setup, `make dev` prepares the application once and
watches for changes. It rebuilds affected route pages and reloads the browser;
CSS updates retain live state. See the [website watch contract](docs/design/website-watch.md)
for prerequisite refresh requirements. The website producer writes a normal source
project consumed by the same [native watch command](docs/design/native-project-watch.md)
that installed applications use; Python is only website contributor tooling.

The first-preview mode refreshes source-linked documentation sections for the
current checkout before checking them. Generated Goose imports can contain local
checkout paths, so this may update generated sections in Markdown. Normal strict
publication builds still check freshness without silently accepting stale content.


The bootstrap flag is deliberately explicit. It lets a clean checkout produce
a local site before browser receipts exist; it does not create verified example
evidence. After the focused example receipts have been generated, normal
`make build` is strict and rejects missing, stale or failed publication
evidence. `make site BOOTSTRAP_EXAMPLES=1` provides the same site-only
bootstrap mode.

`scripts/gandr doctor` reports the current toolchain prerequisites; its first
invocation builds the local Goose CLI. `make dist` builds a relocatable native
website bundle in [build/dist](build/dist), launched with `build/dist/run` from
any working directory. It still requires compatible system libraries, including
libuv. See [distribution](docs/design/distribution.md),
[developer commands](docs/design/developer-cli.md) and the unselected
[environment-manager evaluation](docs/design/toolchain-management.md).

Open `http://127.0.0.1:5575` with one of these paths:

| Path | Example |
| --- | --- |
| `/` | Gandr landing page with a live signal example |
| `/learn` | GSX-authored introduction, architecture and setup |
| `/learn/routing` | Filesystem routing, page builds and current limits |
| `/learn/examples` | Topic tree, actual highlighted source, verified native Output and Code/Preview views for capability examples |
| `/samples/todo` | Full browser-persistent ToDo project, six source/config files and running app |
| `/learn/examples/server-functions` | Server-only source and executing native/Wasm typed RPC component |
| `/learn/examples/async-records` | Owned typed server record/string results and Unicode SSR/resumption |
| `/learn/examples/async-signals` | Compiled scalar async component, coherent refreshes and completed SSR/resumption |
| `/learn/examples/async-functions` | First compiler-generated async-function source and executing HTTP/Wasm preview |
| `/source` | Escaped views of actual website/project source |
| `/solid` | Compiler-generated reactive GSX components |
| `/learn/by-example` | Learning sequence, including Solid/JavaScript comparison examples |
| `/learn/examples/keyed` | Live keyed records, independent row updates and retained child state |
| `/benchmarks` | Latest complete Gandr/Solid/Leptos/React/Vue/Svelte comparison with raw samples |
| `/optimizations` | Implemented mechanisms, current experiment and ordered planned investigations |
| `/roadmap` | Full-stack release checklist, proposed developer-preview acceptance and open decisions |
| `/learn/leptos` | Gandr/Leptos implementation benefits, costs and current scope |
| `/benchmarks/history` | Stored local js-framework-benchmark runs, methodology and raw JSON downloads |
| `/features` | Completed capabilities, grouped by category, with expandable implementation notes |
| `/roadmap#burndown` | Canonical implementation backlog alongside the release checklist |
| `/typed-tasks` | Parallel typed tasks and failure/deadline behavior |
| `/streams` | Time-based stream operators |
| `/regions` | Progressive component output, placeholders, slow consumption and I/O admission |

To run the complete regression suite after building:

```bash
npm ci
npx playwright install chromium firefox
npm test
```

For the component-output slice only: `npm test -- --regions-only`. For the site: `npm test -- --site-only`. The standalone interop/customer prototypes have been retired; their useful fixed-layout check is `npm run test:layout`.

The current bounded core increments have a focused native/Wasm/browser run:
`npm test -- --release-core-only`. This is a subset of the complete suite.

## Where to read next

For another project or coding agent evaluating this repository, start here and then use:

| Document | Purpose |
| --- | --- |
| [Release plan](docs/design/release-plan.md) | Agreed first milestone, public checklist, critical integration path and next discussion |
| [Public status pages](docs/design/public-status.md) | Canonical feature/backlog publication and generated on-demand detail files |
| [Owned async values](docs/design/async-values.md) | Bounded UTF-8 strings and flat record results, frame ownership, generated codecs and resumption |
| [Content and rendering](docs/design/content-and-rendering.md) | Markdown layouts, static export, public assets and bounded mixed SSR/SSG; broader content catalogs and dynamic rendering remain open |
| [Deployment environments](docs/design/deployment-environments.md) | Native hosts and the deployed Cloudflare website profile; host capabilities, build boundaries and remaining general adapter work |
| [Executable documentation](docs/design/documentation-testing.md) | Goose-written extraction/verdicts, single-source site snippets, native output assertions and coverage limits |
| [GSX formatting](docs/design/formatting.md) | Goose-written CLI and VS Code Format Document; preservation, bounds and verification |
| [Server functions](docs/design/server-functions.md) | Accepted design and first scalar direct-native/generated-browser RPC slice |
| [Application state](docs/design/application-state.md) | Planned integration of owned state, typed URL values, shared reads and actions; current Solid 2.0 semantics remain the reference |
| [Conditional async signals](docs/design/conditional-async.md) | One source-driven async branch, inactive-job retention and stale completion rejection |
| [Async signals](docs/design/async-signals.md) | Bounded component bridge, coherent held frames, SSR/resumption and explicit remaining limits |
| [Async compiler](docs/design/async-compiler.md) | First scalar function-lowering profile, ownership, capability adapter, native/Wasm tests and remaining gaps |
| [Website example catalog](website/examples/README.md) | Add/update real source and executing previews as language capabilities land |
| [Browser bindings](docs/design/browser-bindings.md) | Goose-written WebIDL generator, typed ordinary-Goose browser SDK slice, checked errors and scoped host handles |
| [Language contract](docs/design/solid-language-prototype.md) | Supported syntax and compiler limitations |
| [Keyed rendering](docs/design/keyed-rendering.md) | Bounded records/collections, live keyed props, generations and current limits |
| [Framework benchmark](docs/design/framework-benchmark.md) | Separate upstream benchmark fork, stored runs and website publication |
| [Client collections](docs/design/client-collections.md) | Experimental reusable templates, bounded strings, draft subset and client-only limits |
| [Collection refresh](docs/design/collection-refresh.md) | Conservative binding dependencies, cached metadata, owned buffer rotation and measurement limits |
| [Collection bookkeeping](docs/design/collection-bookkeeping.md) | Measured key validation/index/snapshot costs, focused Gandr comparisons and Wasm delivery sizes |
| [Solid compatibility](docs/design/solid-compatibility.md) | Target behavior, removed APIs to avoid and coverage gaps |
| [Component output runtime](docs/design/region-runtime.md) | Implemented output protocol, backpressure and lifecycle |
| [Compiler guide](packages/compiler/README.md) | Compiler organization and invocation |
| [Typed message package](extensions/i18n/README.md) | Goose-generated native/Wasm interpolation, typed string selection and bounded English/Spanish integer plurals; broader localization pending |
| [Typed database package](extensions/db/README.md) | Generated schema/query types and primary-key update/delete, bounded SQLite workers on the shared reactor, and typed server-read SSR/browser refresh; durability, pooling and broader ORM work pending |
| [Auth session package](extensions/auth/README.md) | Native sessions, bounded-worker email/password verification and a loopback GSX app with compiler-supplied action/read context and request-owned SSR; broader host integration and durable accounts pending |
| [Repository layout](docs/design/repository-layout.md) | Source, examples, tests, generated outputs and canonical commands |
| [Design discussion](docs/design/par-design-discussion.md) | Current async/component decisions and unresolved questions |
| [Par review ledger](docs/design/par-adoption-review.md) | What we borrowed/deferred and evidence for revisiting it |
| [Burndown](docs/design/burndown.md) | Stable work IDs, completed foundations and remaining scope |
| [Project notes](docs/design/project-notes.md) | Motivations, historical experiments and related-project research |
| [Agent instructions](AGENTS.md) | Repository workflow and governing design rules |

Older notes preserve the evolution of the project and can contain superseded proposals. Use current contracts and test evidence to establish implemented behavior. Evaluate success on complete applications and agent authoring—repair cycles, compile feedback, clarity, delivery size and runtime behavior—not a counter example alone.

## License

Copyright 2026 Gandr contributors. Project-authored code and documentation are licensed under the [Apache License, Version 2.0](LICENSE). Third-party source, dependencies and archived comparison artifacts retain their own licenses and notices. Pinned community Goose sources and license hashes are listed in [third_party/dependencies.json](third_party/dependencies.json).

Installed Gandr applications and the native server do not require Node.js. This repository’s website build invokes Node for embedded-example verification, and its Python orchestration is contributor tooling. See [CONTRIBUTING.md](CONTRIBUTING.md) for source-build prerequisites and commands. Goose selects a discovered supported C compiler by default; `--cc`/`GOOSE_CC` can select one explicitly. The root package.json supplies verification tooling, not the web server.

The [boundary composition contract](docs/design/boundary-composition.md) links
the three actual examples, checked publication receipts and current limits.

The [full-stack boundary integration](docs/design/server-boundaries.md) connects
Loading/Errored/Reveal to native server calls and generated browser RPC. The
[dashboard sample](examples/apps/dashboard/README.md) includes a standalone
native host, controlled HTTP data, full source and build configuration. This
remains a bounded public preview without durable storage, authentication or
production hardening.

The [owned text contract](docs/design/text-values.md) covers writable bounded
UTF-8 signals, typed text/search input and textarea events, and owned string
arguments for async/server functions. The [dashboard](examples/apps/dashboard)
uses the same machinery for an editable metric lookup. Values are limited to
256 UTF-8 bytes; text RPC profiles use checked v5 framing and a384-byte aggregate
request bound. General strings, forms and production transport remain open.

The website is its own application root at `website/`, configured by
[app.json](website/app.json). Its router directory is `routes/`; Source headings
use application-relative paths while retaining exact authored bytes. Teaching
examples share Learn's sidebar at `/learn/examples`; complete apps remain in
Samples and optional packages have their own Extensions documentation areas.

Anonymous GSX fragments group sibling output without an HTML wrapper. Both
`return <>...</>;` and the parenthesized form compile through the shared AST.
See the [fragment example](examples/reactivity/Fragment.gsx) and
[reference](docs/reference/fragments.md).

Ordinary GSX components support typed `Children` parameters, including named
markup props and optional empty-fragment defaults. Each supplied slot is placed
once or forwarded through nested markup. Supplied
content retains its caller's signal/handler bindings and uses the receiving
component's existing output ownership, including static async children. The
[contract](docs/design/children-slots.md) distinguishes this implemented slice
from dynamic render factories and automatic runtime router layouts.

The default synchronous profile also supports a typed `from` clause for values
required from the nearest rendered ancestor. Ordinary ancestor props supply
the values; inherited values retain reactive dependencies and remain readonly.
Typed inherited callbacks use the existing parent-owned callback dispatch.
This is a bounded nominal context mechanism, not structural interfaces or
general async context. See the [context guide](docs/learn/concepts/context.md).

Bounded list drafts support nested field updates and the ordinary Goose
`push`, `insert_at`, `remove_at` and `clear` operations. They stage one validated
list replacement; keyed reconciliation retains surviving rows and retires
removed generations. These operations do not add general stores, nested lists
or variable-sized resumable state.

Matching GSX file/folder route layouts now apply `Layout(children: Children)`
automatically to their descendants. Nested layouts retain independent state
and compile into each page's native/Wasm pair; full-document navigation creates
a fresh chain. Typed Markdown templates remain supported inside ordinary
wrappers. [Current contract and scope](docs/design/route-layouts.md).

The optional [native prompts package](extensions/prompts/README.md) provides typed text, confirmation and single-select questions. [URL query codecs](docs/design/router-query.md) share integer, boolean and UTF-8 handling across native/Wasm; automatic URL-to-signal synchronization remains pending. Selected JSON diagnostics include exact source excerpts and offline repair guides shipped with the developer tools.


The [repository documentation](docs/README.md) is also the source of the website:
complete Markdown articles include actual code and output. Optional annotations
add checked browser previews; [documentation authoring](docs/contributing/documentation.md)
explains ownership and synchronization.

The native compiler includes a [stdio language server](docs/reference/editor.md)
for unsaved synchronous GSX diagnostics, component-name completion, typed prop
hover, component Go to Definition and current-document component outlines,
including open imported components. Imported Goose calls and record constructors
have typed navigation; module member completion includes record constructors.
Find References covers component opening tags and imported helper calls in the
loaded source/import closure. Standard LSP document formatting uses the
same native formatter over unsaved text without source writes.
Filesystem projects can select
[per-route prerendering](docs/learn/building/rendering.md#choose-static-routes)
while retaining request rendering elsewhere.

The contributor website owns its [native composition](website/host/reactor.goose)
and [build assembly](website/build.py). Reusable consumer hosting remains under
`packages/server`; installed applications do not include the Gandr website or demos.
[Website/framework boundary](docs/design/website-boundary.md).


The synchronous native profile supports [typed resource contracts](docs/reference/resources.md)
for consuming adapter operations. Handles stay outside serialized state; unused
handles close in reverse acquisition order. The checked native host returns500
on cleanup failure, and failed prerenders preserve the last published static
output. This is not general borrowing, async resource ownership or rollback.
Event-only [latest previews](docs/reference/latest.md) can use generation-valid
ready async results while retaining published sibling values without committing
the coherent view early.
