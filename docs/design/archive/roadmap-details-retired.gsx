// Retired public route archive. Preserves the former R01-R24 release checklist
// for project history; it is not mounted or published by the website.
fn Page() {
    return (
        <div class="site">
            <Title>Release criteria and pending roadmap / Gandr</Title>
            <Meta
                name="description"
                content="The Gandr full-stack release checklist: versioned milestones, implemented foundations, integration criteria and stabilization requirements."
            />
            <SiteNav />
            <main id="content" class="container release-page">
                <p
                    class="eyebrow"
                >FROM WORKING FOUNDATIONS TO A FULL-STACK FRAMEWORK</p>
                <h1>Release criteria and pending roadmap</h1>
                <p>
                    <a
                        href="/roadmap"
                    >← Pending work by release phase</a>
                </p>
                <p
                    class="docs-lead"
                >0.1 publishes the working/partial prototype and small close-outs. Core language, framework/workflow, extensions and performance follow in0.2–0.5, then1.0 stabilization.</p>
                <div class="docs-callout">
                    <strong>Current state: research prototype.</strong>
                    <p>The wider criteria below are not blockers for the0.1 Git snapshot. They guide completion and stabilization through1.0; current statuses and evidence remain explicit.</p>
                </div>
                <nav
                    class="release-jumps"
                    aria-label="Release roadmap sections"
                >
                    <a href="#burndown">Pending implementation</a>
                    <a href="#plans">Preserved design plans</a>
                    <a href="#preview">Initial acceptance</a>
                    <a href="#connect">Connect the stack</a>
                    <a href="#application">Application model</a>
                    <a href="#workflow">Developer workflow</a>
                    <a href="#production">Production gates</a>
                    <a href="#decisions">Open decisions</a>
                </nav>
                <section id="foundations" class="release-section">
                    <p class="eyebrow">WORKING SLICES</p>
                    <h2>We have useful foundations.</h2>
                    <ul class="optimization-list">
                        <li>A Goose-written GSX compiler, typed imports, signals, effects and staged publication.
                            <a href="/solid">Try components →</a>
                        </li>
                        <li>Typed tasks, joins, deadlines, cancellation and stale-result guards.
                            <a href="/typed-tasks">Try tasks →</a>
                        </li>
                        <li>Owned output streams, bounded producers and progressive placeholders.
                            <a
                                href="/regions"
                            >Try output scopes →</a>
                        </li>
                        <li>Retained keyed DOM, measured optimizations and stored benchmark evidence.
                            <a href="/benchmarks">Measurements →</a>
                        </li>
                        <li>Filesystem GSX/Markdown pages, matched layouts, static export and page-level Wasm.
                            <a href="/learn/routing">Routing →</a>
                        </li>
                        <li>A Goose-written browser bindings generator with a tested raw SDK slice.
                            <a
                                href="/source/readme"
                            >Project overview →</a>
                        </li>
                    </ul>
                    <p>These are tested subsets. Several still use restricted schemas, separate
                        rendering profiles or explicit producer frames. A fast table is not yet a complete framework.</p>
                </section>
                <section id="plans" class="release-section">
                    <p class="eyebrow">PRESERVED DESIGN PLANS</p>
                    <h2>Plans are separate from implemented behavior.</h2>
                    <p>These pages retain useful exploratory material without presenting it as
                        an available API.</p>
                    <ul class="optimization-list">
                        <li><a
                                href="/roadmap/async-direction"
                            >Async language direction</a> — syntax and lowering sketch.</li>
                        <li><a href="/roadmap/ui">Gandr UI plan</a> — native primitives exist; richer behavior remains planned.
                            <a
                                href="/extensions/ui"
                            >Current package →</a>
                        </li>
                        <li><a
                                href="/roadmap/search"
                            >Static search plan</a> — index/query foundations exist; the website search field remains planned.
                            <a
                                href="/extensions/search"
                            >Current package →</a>
                        </li>
                        <li><a
                                href="/roadmap/optimizations"
                            >Optimization plan</a> — investigations after the measured evidence.</li>
                    </ul>
                </section>
                <section id="preview" class="release-section">
                    <p
                        class="eyebrow"
                    >WIDER INTEGRATION CRITERIA / 0.2 THROUGH 1.0</p>
                    <h2>Integration and stabilization criteria</h2>
                    <p>These wider criteria describe later integration and stabilization. They are not prerequisites for the0.1 source snapshot.</p>
                    <ol class="preview-checklist">
                        <li id="P01"><strong>Fresh install to working app.</strong> A new developer can install,
                            create, run, test and build the reference application from documented commands.</li>
                        <li id="P02"><strong>Normal full-stack authoring.</strong> Shared types, owned async work,
                            loading/error behavior and typed server calls work without manually wiring graph frames.</li>
                        <li id="P03"><strong>Reference app workflows.</strong> The ToDo sample uses browser persistence;
                            its persistent backend is deferred until1.0.</li>
                        <li id="P04"><strong>One coherent rendering path.</strong> The supported SSR and client
                            activation agree on DOM/state and reject mismatched artifacts safely.</li>
                        <li id="P05"><strong>Defined safety and failure behavior.</strong> Disposal, stale results,
                            request validation and server-only boundaries have tests; deployment limits are explicit.</li>
                        <li id="P06"><strong>Honest support contract.</strong> Publish supported platforms,
                            APIs, resource limits, reproducible checks and known gaps. Speed and LLM-authoring claims
                            remain measured targets.</li>
                    </ol>
                    <p>
                        <a
                            href="/source/release-plan"
                        >Release decisions and discussion notes →</a>
                    </p>
                </section>
                <section class="release-section release-legend">
                    <h2>The full-stack checklist</h2>
                    <p><strong>Open</strong> means the required feature is not implemented.
                        <strong>Partial</strong> means working pieces exist but the acceptance condition
                        is still unmet. No full release gate is marked complete merely because a demo passes.</p>
                    <p>R01–R24 are stable release gates; B-numbers reference the implementation backlog.
                        Close a gate with executable application evidence. The broader Solid 2.0 behavior
                        ledger remains the functional target for 1.0, with Goose-specific adaptations.</p>
                </section>
                <section id="connect" class="release-section">
                    <h2>1. Connect the full stack</h2>
                    <p>Prioritize ordinary application authoring over more isolated demos.</p>
                    <ul class="release-list">
                        <li id="R01" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R01"
                                >R01</a>
                                <h3>Compiler and shared application types</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >GSX components/types and project-local imports compile to native and browser Wasm. Ordinary Goose helpers accept checked scalar, enum, bounded text and nominal flat i64/bool record arguments/results. Richer/transitive/native imports, general collections and complete cross-profile type agreement remain limited.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> Ordinary functions, imports, strings, collections and typed failures compile consistently on both targets. Supported types and limits are documented, with source-level diagnostics and native/Wasm conformance cases.</p>
                            <p
                                class="release-refs"
                            >Backlog: B009, B030, B045, B099</p>
                        </li>
                        <li id="R02" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R02"
                                >R02</a>
                                <h3>Reactive ownership, tracking and effects</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >Staged scheduling, selected-branch memos, bounded keyed state and nested unkeyed conditional async children work. Supported effects accept scalar, bounded-text or flat-record triggers and multiple explicit scalar-handle cleanups in reverse order; equal triggers retain resources. General dynamic dependencies, unrestricted lists, effect captures and async cleanup remain pending.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> Conditional dependencies, nested scopes, cleanup and disposal work without fixture-assigned IDs or fixed page-wide masks. Superseded work cannot publish, and cycles/capacity failures have defined diagnostics.</p>
                            <p
                                class="release-refs"
                            >Backlog: B002, B006, B007, B008, B050, B051</p>
                        </li>
                        <li id="R03" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R03"
                                >R03</a>
                                <h3>Compiler-generated async functions</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >Zero to four scalar/bounded-text arguments, local owned flat-record inputs, bounded scalar/flat-record/string results and up to eight async signals in the ordinary static component profile generate native/Wasm continuations, coherent refreshes and completed SSR/resumption. Zero-argument async signals run once per owner and resume without refetch. Generated frame tables now follow conservative program-specific bounds. Nested unkeyed conditional children have fresh generations and cancellation; general dynamic children, nested values, collections and iterators remain unimplemented.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> Async functions and async signal dependencies generate owned continuations. Independent inputs overlap; dependent calls wait correctly. Branches, explicit await, cancellation and async iteration have cross-target tests without handwritten graphs.</p>
                            <p
                                class="release-refs"
                            >Backlog: B003, B004, B047, B052</p>
                        </li>
                        <li id="R04" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R04"
                                >R04</a>
                                <h3>Loading, failure and coherent async UI</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >Supported nested Loading, Errored and Reveal boundaries provide retained refresh, nearest error handling, scoped retry and natural/sequential/together ordering while work starts eagerly. Typed server reads share the boundary behavior. General fallback-thrown escalation, external async props, richer fallbacks and Loading on/reset remain pending.</p>
                            <p class="release-refs">
                                <a
                                    href="/reference/errored"
                                >Read the Errored contract and current limits →</a>
                            </p>
                            <p class="release-acceptance"><strong>Done when:</strong> Loading, Errored and Reveal handle nested boundaries, retained views, retry and coherent commits. Failures and cancellation stay distinct; older completions cannot overwrite a newer view.</p>
                            <p
                                class="release-refs"
                            >Backlog: B002, B004, B005, B052, B129–B131</p>
                        </li>
                        <li id="R05" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R05"
                                >R05</a>
                                <h3>Typed server functions and transport</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >Typed native calls and browser POST references accept up to four scalar, bounded-text or shared flat-record arguments with bounded scalar/text/flat-record results and generated validation. Explicit server actions have event-triggered pending state and a process-memory backend. Trusted RequestContext works across supported actions, async reads and request-owned SSR. Nested/collection codecs, rich errors, general middleware and mutation/revalidation remain pending.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> Client calls generate native endpoints and typed payload/result/error codecs. Requests are validated, cancellation propagates, and server-only code and secrets are excluded from browser artifacts.</p>
                            <p
                                class="release-refs"
                            >Backlog: B016, B024, B052, B083</p>
                        </li>
                        <li id="R06" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R06"
                                >R06</a>
                                <h3>A real persistence integration</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >Typed in-memory SQLite queries now run through shared-reactor workers and generated server reads for SSR/browser refresh. Durable application CRUD, transactions, migrations and pooling remain open.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> At least one real database supports persisted CRUD, bounded connection acquisition, transactions and timeout/disconnect behavior. Blocking drivers are isolated. Setup and migrations are reproducible; a new ORM is not required.</p>
                            <p
                                class="release-refs"
                            >Backlog: B025, B175, B180–B182, B024, B026</p>
                        </li>
                        <li id="R07" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R07"
                                >R07</a>
                                <h3>Persistent reference application (1.0)</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >The complete browser-persisted ToDo sample includes its real project files, build configuration, running preview and tests. The filesystem-site sample also demonstrates multiple GSX/Markdown routes and layouts. The persistent ToDo backend is explicitly deferred until1.0; browser persistence is the initial milestone scope.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> A reference app loads a list/detail view, creates and edits persisted records, navigates, validates forms and recovers from errors. Its application logic is GSX/Goose, with no bespoke JavaScript model or handwritten continuation graph.</p>
                            <p
                                class="release-refs"
                            >Backlog: B022, B012, B016, B025, B151–B153</p>
                        </li>
                    </ul>
                </section>
                <section id="application" class="release-section">
                    <h2>2. Complete the application model</h2>
                    <p>Unify the existing profiles and fill the behavior needed for real pages.</p>
                    <ul class="release-list">
                        <li id="R08" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R08"
                                >R08</a>
                                <h3>Reusable component composition</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >Live readonly props, required Children slots with exact-once forwarding, fragments and matching GSX layouts work. Typed owner callbacks support no argument, scalar values, bounded text, flat records and imported enums in their supported profiles. General render factories, named/optional slots, inherited providers and refs remain pending.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> Nested components, children, callback props, refs and dynamic lifetimes compose predictably. Typed inherited inputs have an agreed provider-matching rule and missing requirements fail at composition time.</p>
                            <p
                                class="release-refs"
                            >Backlog: B010, B011, B007</p>
                        </li>
                        <li id="R09" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R09"
                                >R09</a>
                                <h3>Stores, keyed state and nested collections</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >Supported record stores include owned text, nested value reads and whole-member replacement. Indexed flat-list drafts and keyed-row checkbox events retain bounded row identity and state. General nested collections, projections and field tracking remain pending; resumable and runtime-sized client collection profiles are still separate.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> One application model supports rich records, ordinary text, keyed local state, nested lists and transactional drafts. Row updates preserve identity and reject stale callbacks. Full store/projection behavior has conformance cases.</p>
                            <p
                                class="release-refs"
                            >Backlog: B009, B010, B013, B078</p>
                        </li>
                        <li id="R10" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R10"
                                >R10</a>
                                <h3>Routing and client navigation</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >Static filesystem routes support named indexes, pathless groups, matched synchronous GSX layouts and typed Markdown frontmatter. External sites build page-specific Wasm and can export synchronous routes for a plain static host. The docs shell retains its sidebar/history and preloads allowed assets on intent; this is not a public application router API. Dynamic parameters, typed URL/query bindings, persistent application layouts, content collections and per-route SSR/SSG selection remain pending.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> Dynamic parameters, nested layouts, loaders, not-found/error handling, redirects, search state and history work across native and browser navigation. Markdown content uses shared GSX templates. Per-route rendering configuration and asset loading have explicit contracts, including static output versus request rendering.</p>
                            <p
                                class="release-refs"
                            >Backlog: B017, B018, B098, B100</p>
                        </li>
                        <li id="R11" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R11"
                                >R11</a>
                                <h3>SSR and validated client activation</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >Versioned fixed-schema state resumes supported native SSR without refetching completed async results. Supported plain static-button clicks can be buffered during consumer Wasm loading and replayed through validated events. General pre-activation input replay, variable-sized state and partial streaming activation remain pending.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> The supported rich application state resumes through a versioned, validated layout with matching DOM. Stale builds/corrupt state fail safely. Pre-activation input/events have a defined policy and effects do not run twice.</p>
                            <p
                                class="release-refs"
                            >Backlog: B019, B021, B030</p>
                        </li>
                        <li id="R12" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R12"
                                >R12</a>
                                <h3>Everyday DOM, inputs and forms</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >Typed text/textarea, checkbox, radio, select and selected keyboard events work, with local submission and native required validation. Supported async controls and keyed-row checkboxes use the same generated event path. General DOM/event/ref coverage, composition/IME behavior and richer validation remain pending.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> Common HTML/SVG, events, properties and refs work. Text entry, IME/composition, validation, submission, pending state and focus survive reactive updates and activation. No-JS behavior is specified where supported.</p>
                            <p
                                class="release-refs"
                            >Backlog: B012, B021, B031, B086</p>
                        </li>
                        <li id="R13" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R13"
                                >R13</a>
                                <h3>Compiled streaming SSR and handoff</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >A bounded static scalar GSX profile now generates typed output producers and native HTTP shell/slot/patch streaming. Completed browser state resumes without refetch; concurrent requests and disconnect cleanup are checked. Static Loading fallbacks and direct Reveal ordering now stream through the same bounded output path. Nested streaming boundaries, Errored, dynamic children, partial activation, configuration and production late-error handling remain open.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> The native renderer streams shell, stable slots and late patches from compiled components using a shared initial wait deadline. Admission, buffers and patch assembly are bounded; disconnects cancel owned work. Pending work has an explicit handoff contract.</p>
                            <p
                                class="release-refs"
                            >Backlog: B020, B005, B026, B054</p>
                        </li>
                        <li id="R14" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R14"
                                >R14</a>
                                <h3>Actions and optimistic updates</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >Explicit typed server actions submit event-driven writes, expose pending state and publish confirmed results in the bounded action profile. Optimistic updates, rollback, shared-read reconciliation, general async handlers and durable transactions remain pending.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> Mutations have typed outcomes, pending/error state and coherent optimistic publication. Success reconciles with server state; failure rolls back or recovers predictably, including concurrent and superseded actions.</p>
                            <p
                                class="release-refs"
                            >Backlog: B014, B005, B052</p>
                        </li>
                        <li id="R15" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R15"
                                >R15</a>
                                <h3>Reactive document metadata</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >Static Title and Meta extraction works; reactive ownership/restoration is missing.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> Titles, metadata and route changes stay correct across SSR, streaming, navigation and disposal. Overrides/restoration are deterministic and text is escaped correctly.</p>
                            <p
                                class="release-refs"
                            >Backlog: B060, B017, B020</p>
                        </li>
                        <li id="R16" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R16"
                                >R16</a>
                                <h3>Browser bindings integrated with the framework</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >The Goose generator covers 23 selected operations, checked outcomes and scoped raw callbacks.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> Common browser capabilities use generated typed bindings with lifecycle ownership. Promise completion joins the task model and callback dispatch/capture is compiler-generated. Supported WebIDL and browser features are documented; a complete browser catalog is not required for preview.</p>
                            <p
                                class="release-refs"
                            >Backlog: B080, B003, B004, B007</p>
                        </li>
                    </ul>
                </section>
                <section id="workflow" class="release-section">
                    <h2>3. Make it usable by other developers</h2>
                    <p>Turn repository scripts and experiments into a supported workflow.</p>
                    <ul class="release-list">
                        <li id="R17" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R17"
                                >R17</a>
                                <h3>Installable tooling and a normal dev workflow</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >A relocatable local Linux x64 tool bundle supports new, check, plan, build, export, dev and doctor through Goose configuration, without consumer Python/Node. External filesystem sites reuse validated Wasm/native outputs; CSS replacement and opt-in compatible scalar rebuilds retain supported state. Source-backed minimal/filesystem-site templates work. Optional extension selection, public installation/updating, broader platforms and general state-preserving reload remain pending.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> A clean machine can install the toolchain, create an app, run development, check/test and build a deployable bundle. Shared changes invalidate the right outputs; unchanged builds reuse work and failed builds preserve valid artifacts.</p>
                            <p
                                class="release-refs"
                            >Backlog: B082, B017, B018, B045</p>
                        </li>
                        <li id="R18" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R18"
                                >R18</a>
                                <h3>Documentation and actionable diagnostics</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >Learn/Reference guides, executable Goose examples, Code/Preview players and Source views use actual checked source files. Native/Wasm/browser receipt associations validate selected examples and artifact provenance. Structural formatting, a VS Code adapter and located structured compiler diagnostics with selected repair codes work. Broader example coverage and complete semantic diagnostics remain pending.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> Supported APIs have executable examples and troubleshooting. Marked code in documentation comments, Markdown and website code blocks is compiled/tested, with optional expected-output assertions or explicit design-only skips. Errors map to authored GSX/Goose and distinguish failures, cancellation and traps. Stable diagnostic codes point to version-matched repair guidance for people and LLM agents. Formatting and fast iteration work; full LSP/HMR are optional until explicitly required.</p>
                            <p
                                class="release-refs"
                            >Backlog: B001, B015, B059, B084</p>
                        </li>
                    </ul>
                </section>
                <section id="production" class="release-section">
                    <h2>4. Earn a production release</h2>
                    <p>These gates distinguish a useful preview from a dependable deployed framework.</p>
                    <ul class="release-list">
                        <li id="R19" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R19"
                                >R19</a>
                                <h3>Production HTTP and external I/O</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >The libuv reactor demonstrates concurrency but supports a restricted HTTP protocol.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> HTTP framing, methods, bodies, keep-alive, limits and malformed requests are tested. DNS/TLS/outbound connections have clear timeout/pooling behavior. Slow or blocking work cannot monopolize request workers; proxy boundaries are defined.</p>
                            <p
                                class="release-refs"
                            >Backlog: B023, B024, B026, B028</p>
                        </li>
                        <li id="R20" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R20"
                                >R20</a>
                                <h3>Application security and auth integration</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >A local password/session/cookie application and typed action/read context and cookie-backed async SSR are tested. General host integration, durable accounts, permission policy and production security remain open.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> Server calls enforce authorization and validate untrusted data. Secrets stay server-side. Session/provider, cookie, CSRF/origin, CORS and escaping policies have tested reference integrations. We do not need to invent an authentication system.</p>
                            <p
                                class="release-refs"
                            >Backlog: B083, B172, B173, B177, B178, B012, B016, B023</p>
                        </li>
                        <li id="R21" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R21"
                                >R21</a>
                                <h3>Deployment, configuration and operations</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >Goose build configuration, local native applications, external filesystem sites, static export and orderly shutdown work. Cloudflare Workers and server-side Wasm with an explicit host ABI remain planned deployment families. Production environment adapters, secrets/operations integration and release packaging remain unimplemented.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> Each supported deployment profile has explicit capabilities, runtime-specific builds and tests, versioned assets, compression/cache policy, environment/secrets, TLS or a documented proxy boundary, health checks, logging/metrics, resource limits and lifecycle handling. Unavailable host capabilities produce actionable diagnostics. Initial target families are Cloudflare, server-side Wasm and native; their release sequencing remains to be agreed.</p>
                            <p
                                class="release-refs"
                            >Backlog: B027, B082, B085</p>
                        </li>
                        <li id="R22" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R22"
                                >R22</a>
                                <h3>Platform, accessibility and reliability evidence</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >Native/Wasm and Chromium/Firefox slices have tests; broad platform and app-level coverage is missing.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> The declared OS/CPU/browser matrix passes. Real database/API, soak, overload, cancellation, memory and malformed-state tests cover a representative app. Keyboard, focus and loading/error announcements are reviewed. Broader browser claims require WebKit/mobile evidence.</p>
                            <p
                                class="release-refs"
                            >Backlog: B028, B030, B031, B086</p>
                        </li>
                        <li id="R23" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R23"
                                >R23</a>
                                <h3>Measured performance and LLM authoring</h3>
                                <span class="release-state partial"><span
                                        aria-hidden="true"
                                    >◐</span> Partial</span>
                            </div>
                            <p
                                class="release-current"
                            >Local table CPU/payload results exist; complete-app build, memory and authoring comparisons do not.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> Publish cold/warm/incremental builds, startup, complete payload, memory, client latency and server-load results. Measure LLM success and repair cycles on equivalent apps. Report honestly whether speed/simplicity targets are met.</p>
                            <p
                                class="release-refs"
                            >Backlog: B029, B032, B033, B063</p>
                        </li>
                        <li id="R24" class="release-item">
                            <div class="release-item-heading">
                                <a
                                    class="release-id"
                                    href="#R24"
                                >R24</a>
                                <h3>Compatibility, packaging and release signoff</h3>
                                <span class="release-state open"><span
                                        aria-hidden="true"
                                    >□</span> Open</span>
                            </div>
                            <p
                                class="release-current"
                            >Gandr is the selected name. Evolving APIs and prototype contracts still need a release policy.</p>
                            <p class="release-acceptance"><strong>Done when:</strong> Publish supported versions, licenses, API/state/wire compatibility, upgrades and known limits, with clean-install release CI. Full Solid 2.0 functional coverage remains the 1.0 target; exclusions need explicit approval. A preview must not imply production readiness or parity.</p>
                            <p
                                class="release-refs"
                            >Backlog: B085, B001, B015, B033</p>
                        </li>
                    </ul>
                </section>
                <section id="milestones" class="release-section">
                    <h2>Release in stages</h2>
                    <ol class="optimization-list">
                        <li><strong>0.1 Initial git.</strong> Current working/partial prototype and near-complete close-outs.</li>
                        <li><strong>0.2 Core Language.</strong> Language, compiler, LSP, reactivity and async semantics.</li>
                        <li><strong>0.3 Framework and Developer Workflow.</strong> Routing, rendering, HTTP/deployment, builds, installation and reload.</li>
                        <li><strong>0.4 Batteries Included / Extensions.</strong> ORM, auth, i18n, UI, search and package integration.</li>
                        <li><strong>0.5 Benchmarks and Optimization.</strong> Comparisons, measurements and optimization.</li>
                        <li><strong>1.0 Stabilizing.</strong> Reliability, security, compatibility and final integration.</li>
                    </ol>
                </section>
                <section id="decisions" class="release-section">
                    <p class="eyebrow">NEXT DISCUSSION</p>
                    <h2>Close out small0.1 items.</h2>
                    <p>The
                        <a href="/samples/todo">ToDo sample</a> already includes browser persistence,
                        project files, configuration, build commands, tests and a running preview.
                        Its durable backend extension is deferred until1.0.</p>
                    <p>Typed server calls, bounded async ownership and optional SQLite/auth foundations
                        now exist. Generic integration work connects them into supported application
                        workflows across R01–R07, preserving the supported type and lifecycle contracts.</p>
                    <p>Review the small0.1 documentation/editor close-outs and source readiness. Larger functionality or new design decisions stay in later milestones.</p>
                    <p>Shared retrieval/output caching, shared Wasm libraries/islands, UTF-16 as the
                        primary string representation and Svelte-style templates remain deferred.
                        These designs are listed under Proposals; they do not block0.1.</p>
                    <p>
                        <a
                            href="/optimizations"
                        >Separate optimization roadmap →</a>
                        <span> · </span>
                        <a
                            href="/learn/leptos"
                        >Implementation tradeoffs →</a>
                    </p>
                </section>
                <section
                    id="burndown"
                    class="release-section capability-section"
                >
                    <p
                        class="eyebrow"
                    >IMPLEMENTATION STATUS / B-NUMBERS</p>
                    <h2>Detailed feature burndown</h2>
                    <p>These pending entries are generated from the canonical project backlog.
                        Completed capabilities and their current limits are summarized on the
                        <a href="/features">Features page</a>. Completed and cancelled records
                        remain in the repository backlog for project history.</p>
                    <BurndownCatalog />
                </section>
            </main>
            <SiteFooter />
        </div>
    );
}
