// This site's content and interactions are authored in GSX and compiled to Goose.
fn SiteNav() {
    return (
        <header class="site-header">
            <a class="skip-link" href="#content">Skip to content</a>
            <nav class="nav container" aria-label="Main navigation">
                <a class="brand" href="/" aria-label="Gandr home">
                    <img class="brand-logo" src="/logo.png" alt="" />
                    <strong>Gandr</strong>
                </a>
                <div class="nav-links">
                    <a href="/learn">Learn</a>
                    <a href="/reference">Reference</a>
                    <a href="/samples/todo">Samples</a>
                    <a href="/extensions">Extensions</a>
                    <a href="/features">Features</a>
                    <a href="/benchmarks">Benchmarks</a>
                    <a href="/roadmap">Roadmap</a>
                </div>
                <a class="nav-source" href="/source">Source
                    <span aria-hidden="true">↗</span>
                </a>
            </nav>
        </header>
    );
}

fn Showcase() {
    return (
        <aside class="showcase" aria-label="Language examples">
            <div class="code-toolbar">
                <span class="file-dot" aria-hidden="true"></span>
                <span>Counter.gsx</span>
                <span class="code-language">GANDR / GSX</span>
            </div>
            <pre class="hero-code">
                <DocCounterSource />
            </pre>
            <div class="live-preview">
                <div class="preview-heading">
                    <span class="live-dot" aria-hidden="true"></span>
                    <span>Try it. This is the real thing.</span>
                    <small>WASM</small>
                </div>
                <Counter />
            </div>
        </aside>
    );
}

fn Hero() {
    return (
        <section class="hero container">
            <div class="hero-copy">
                <img
                    class="hero-logo"
                    src="/logo.png"
                    alt="Gandr goose mascot and wordmark"
                />
                <a class="announcement" href="/learn#status"><span
                        class="status-dot"
                        aria-hidden="true"
                    ></span>EARLY
                    PREVIEW<span class="announcement-divider">/</span>Made with
                    Gandr<span aria-hidden="true">↗</span>
                </a>
                <h1>Think in signals.<span class="headline-second">Ship in
                        <em>binaries.</em>
                    </span>
                </h1>
                <p
                    class="hero-description"
                >Perfect for LLMs and the developers who love them.</p>
                <p class="section-intro">A full-stack reactive framework built on
                    <a href="https://aardappel.github.io/goose/">Goose</a>. Designed for simpler code and faster builds than Rust-based frameworks, and built to compete with the fastest JavaScript frameworks in the browser.</p>
                <ul
                    class="project-goals"
                    aria-label="Project goals and capabilities"
                >
                    <li>Native on the server. WebAssembly in the browser.</li>
                    <li>Signals built into the language.</li>
                    <li>Independent async requests dispatched in parallel.</li>
                </ul>
                <p class="goal-status">Fast for the user. Fast for the agent. Build-speed and runtime comparisons are goals we are validating. We love
                    <a href="https://www.solidjs.com/">SolidJS</a> and
                    <a href="https://leptos.dev/">Leptos</a>; see our
                    <a
                        class="text-link"
                        href="/benchmarks"
                    >saved benchmarks →</a>.</p>
                <div class="hero-actions">
                    <a class="button button-primary" href="/learn">Meet Gandr
                        <span aria-hidden="true">→</span>
                    </a>
                    <a class="button button-secondary" href="#language">See the language
                        <span aria-hidden="true">↓</span>
                    </a>
                </div>
                <p class="hero-note">Built for people who make things.<span>And the agents helping
                    them.</span>
                </p>
            </div>
            <Showcase />
        </section>
    );
}

fn FoundationStrip() {
    return (
        <div class="foundation-strip container">
            <span class="strip-label">ONE LANGUAGE. BOTH SIDES.</span>
            <span>Native server binaries</span>
            <span class="strip-plus" aria-hidden="true">+</span>
            <span>Reactive Wasm clients</span>
            <span class="strip-plus" aria-hidden="true">+</span>
            <span>A compiler written in Goose</span>
        </div>
    );
}

fn Language() {
    return (
        <section class="section container" id="language">
            <div class="section-heading">
                <div>
                    <p class="eyebrow">LESS TO HOLD IN YOUR HEAD</p>
                    <h2>Small surface.<span>Serious foundations.</span></h2>
                </div>
                <p
                    class="section-intro"
                >Express what depends on what. Let the compiler handle the
                    wiring. Keep the code you read close to the idea you had.</p>
            </div>
            <div class="principles">
                <article class="principle">
                    <span class="principle-number">01 / STATE</span>
                    <h3>Signals, naturally.</h3>
                    <p>Declare a value. Read its name. Write an assignment. Derived values follow
                        their inputs without a second vocabulary.</p>
                    <DocDerivedSource />
                    <span class="feature-status"><span
                            class="status-dot"
                            aria-hidden="true"
                        ></span>Working
                        scalar subset</span>
                </article>
                <article class="principle">
                    <span class="principle-number">02 / EXECUTION</span>
                    <h3>Independent work, together.</h3>
                    <p>Typed tasks already overlap I/O across native and Wasm. Automatic
                        dependency-driven authoring is the next compiler step.</p>
                    <code
                        class="inline-example"
                    >Start together. Join when needed.</code>
                    <a
                        class="text-link"
                        href="/typed-tasks"
                    >Explore the task runtime ↗</a>
                </article>
                <article class="principle">
                    <span class="principle-number">03 / OWNERSHIP</span>
                    <h3>Give work a home.</h3>
                    <p>Scopes own running work. Cancellation and bounded admission belong in the
                        foundation, rather than in every application.</p>
                    <code
                        class="inline-example"
                    >A lifetime, not a loose callback.</code>
                    <a
                        class="text-link"
                        href="/regions"
                    >See progressive output ↗</a>
                </article>
            </div>
        </section>
    );
}

fn Architecture() {
    return (
        <section class="architecture" id="runtime">
            <div class="container architecture-grid">
                <div>
                    <p class="eyebrow">ONE SOURCE. TWO TARGETS.</p>
                    <h2>The server gets native.<span>The browser gets Wasm.</span>
                    </h2>
                    <p
                        class="section-intro"
                    >Application logic stays in Goose. A small host bridge
                        connects browser capabilities. The same ideas travel across both sides.</p>
                    <a
                        class="text-link"
                        href="/learn#architecture"
                    >Follow the compilation path →</a>
                </div>
                <div
                    class="target-diagram"
                    aria-label="GSX is compiled by a Goose compiler to native binaries and WebAssembly"
                >
                    <div class="diagram-source">
                        <span class="diagram-icon" aria-hidden="true">g</span>
                        <div>
                            <strong>Your application</strong>
                            <code>.gsx + .goose</code>
                        </div>
                    </div>
                    <div class="diagram-stem" aria-hidden="true"></div>
                    <div class="diagram-compiler">
                        <span>THE GOOSE-WRITTEN COMPILER</span>
                        <span aria-hidden="true">↓</span>
                    </div>
                    <div class="diagram-fork" aria-hidden="true"></div>
                    <div class="diagram-targets">
                        <div class="diagram-target">
                            <span
                                class="target-symbol"
                                aria-hidden="true"
                            >↳</span>
                            <strong>Native</strong>
                            <small>Server · I/O · rendering</small>
                        </div>
                        <div class="diagram-target">
                            <span
                                class="target-symbol"
                                aria-hidden="true"
                            >↳</span>
                            <strong>WebAssembly</strong>
                            <small>Signals · events · updates</small>
                        </div>
                    </div>
                </div>
            </div>
        </section>
    );
}

fn AgentSection() {
    return (
        <section class="section container agent-section">
            <div class="agent-title">
                <p class="eyebrow">A LANGUAGE YOU CAN KEEP IN CONTEXT</p>
                <h2>For your next idea.<span>And your next prompt.</span></h2>
            </div>
            <div class="agent-body">
                <p class="large-copy">Fast feedback is part of the language.</p>
                <h3 id="design-assertions">Our design assertions</h3>
                <ul>
                    <li>A minimal vocabulary and one canonical way to do a task leave more context
                        for the application. Minimize language-required bookkeeping, including
                        manual lifetime annotations.</li>
                    <li>Static types, compiler checks and lint rules help agents catch and repair
                        mistakes while writing code.</li>
                    <li>Feedback should be fast, thorough and actionable: show the source location,
                        explain the rule and point to a supported fix.</li>
                </ul>
                <p>These assertions guide our design. The prototype has a bounded compiler subset;
                    the preview does not provide complete linting or generated-code source maps.</p>
                <a
                    class="text-link"
                    href="/learn#motivation"
                >Read the motivation →</a>
            </div>
        </section>
    );
}

fn Progress() {
    return (
        <section class="section container progress-section" id="progress">
            <div class="section-heading">
                <div>
                    <p class="eyebrow">A WORKING EXPERIMENT</p>
                    <h2>Real code.<span>Honest edges.</span></h2>
                </div>
                <p
                    class="section-intro"
                >This site is part of the experiment. The page is authored
                    in GSX, rendered by a native Goose server, and activated with generated
                    Wasm.</p>
            </div>
            <div class="progress-list">
                <a href="/solid">
                    <span class="progress-index">01</span>
                    <div>
                        <h3>Signals & static components</h3>
                        <p>Fine-grained scalar updates, native HTML and preserved DOM on
                            activation.</p>
                    </div>
                    <span class="pill pill-working">Working prototype</span>
                    <span aria-hidden="true">↗</span>
                </a>
                <a href="/regions">
                    <span class="progress-index">02</span>
                    <div>
                        <h3>Progressive component output</h3>
                        <p>Immediate handles, shared wait budgets, late patches and bounded
                            producers.</p>
                    </div>
                    <span class="pill pill-working">Runtime prototype</span>
                    <span aria-hidden="true">↗</span>
                </a>
            </div>
            <p
                class="progress-note"
            >Early research software. Full async GSX, production HTTP and
                client-side routing are still ahead.</p>
        </section>
    );
}

fn Influences() {
    return (
        <section class="influences container">
            <p class="eyebrow">GOOD IDEAS HAVE GOOD ANCESTORS</p>
            <p
                class="source-intro"
            >SolidJS inspires our reactive behavior and high-level API design.
                Leptos guides our WebAssembly engineering. Both help us pursue the goals above.</p>
            <div class="influence-links">
                <a href="https://github.com/aardappel/goose">
                    <strong>Goose</strong>
                    <span>The foundation ↗</span>
                </a>
                <a href="https://docs.solidjs.com/">
                    <strong>Solid 2.0</strong>
                    <span>Reactive inspiration & guidance ↗</span>
                </a>
                <a href="https://github.com/leptos-rs/leptos">
                    <strong>Leptos</strong>
                    <span>Wasm engineering guidance ↗</span>
                </a>
                <a href="https://par.run/">
                    <strong>Par</strong>
                    <span>Concurrent thinking ↗</span>
                </a>
            </div>
        </section>
    );
}

fn GetStarted() {
    return (
        <section class="get-started container">
            <div>
                <p class="eyebrow">DOGFOOD, SERVED FRESH</p>
                <h2>This site speaks Gandr.</h2>
                <p>A landing page is a good place to find out what your language is missing.</p>
            </div>
            <a class="button button-ink" href="/learn#setup">Build it locally
                <span aria-hidden="true">→</span>
            </a>
        </section>
    );
}

fn SiteFooter() {
    return (
        <footer class="site-footer container">
            <a class="brand footer-brand" href="/">Gandr</a>
            <p>A small language. An ambitious experiment.</p>
            <div class="footer-links">
                <a href="/learn">Documentation</a>
                <a href="/learn/examples">Examples</a>
                <a href="/samples">Samples</a>
                <a href="/extensions">Extensions</a>
                <a href="/tools">Developer tools</a>
                <a href="/features">Implemented features</a>
                <a href="/benchmarks">Benchmarks</a>
                <a href="/roadmap">Roadmap and burndown</a>
                <a href="/source">Source</a>
                <a href="/source/readme">Project README</a>
            </div>
        </footer>
    );
}

fn DocsSidebar() {
    return (
        <aside class="docs-sidebar">
            <p class="eyebrow">DOCUMENTATION</p>
            <nav class="docs-learn-links" aria-label="Learn topics">
                <section class="docs-nav-group">
                    <h3>Getting Started</h3>
                    <a href="/learn">Overview</a>
                    <a href="/learn/learning-path">Learning path</a>
                    <a href="/learn/by-example">Gandr by Example</a>
                    <a href="/learn/goose">Getting started with Goose</a>
                    <a href="/learn/why-gandr">Why Gandr</a>
                    <a
                        href="/learn/installation"
                    >Installation and SDK versions</a>
                    <a href="/learn/quick-start">Quick start</a>
                    <a href="/learn/first-component">Your first component</a>
                    <a href="/learn/project-structure">Project structure</a>
                    <a href="/learn/glossary">Glossary</a>
                </section>
                <section class="docs-nav-group">
                    <h3>Concepts</h3>
                    <a href="/learn/concepts/reactivity">Reactivity</a>
                    <a href="/learn/concepts/text">Owned text and input</a>
                    <a href="/learn/concepts/components">Components and GSX</a>
                    <a
                        href="/learn/concepts/async-dispatch"
                    >How async requests start</a>
                    <a
                        href="/learn/concepts/ownership"
                    >Async component lifecycle</a>
                    <a
                        href="/learn/concepts/conditional-children"
                    >Conditional async children</a>
                    <a
                        href="/learn/concepts/loading"
                    >First readiness and refresh</a>
                    <a href="/learn/concepts/errored">Typed failure recovery</a>
                    <a
                        href="/learn/concepts/nested-errored"
                    >Nested error recovery</a>
                    <a href="/learn/concepts/reveal">Reveal ordering</a>
                    <a
                        href="/learn/concepts/nested-reveal"
                    >Nested Reveal groups</a>
                    <a
                        href="/learn/concepts/boundary-composition"
                    >Composing async boundaries</a>
                    <a href="/learn/concepts/async">Async dependencies</a>
                    <a
                        href="/learn/concepts/conditional-dependencies"
                    >Selected dependencies</a>
                    <a href="/learn/concepts/fragments">Fragment composition</a>
                    <a href="/learn/concepts/children">Children and slots</a>
                    <a
                        href="/learn/concepts/visibility"
                    >Visibility and retained state</a>
                    <a
                        href="/learn/concepts/collections"
                    >Collections and identity</a>
                    <a
                        href="/learn/concepts/stores"
                    >Draft updates and stores</a>
                </section>
                <section class="docs-nav-group">
                    <h3>Building Apps</h3>
                    <a href="/learn/first-component">Your first component</a>
                    <a
                        href="/learn/building/compiler-output"
                    >From GSX to Goose</a>
                    <a
                        href="/learn/building/modules"
                    >Shared modules and helpers</a>
                    <a
                        href="/learn/building/shared-helpers"
                    >Transitive Goose helpers</a>
                    <a
                        href="/learn/building/url-query"
                    >Typed URL query values</a>
                    <a href="/learn/routing">Routing and layouts</a>
                    <a href="/learn/building/layouts">Route layouts</a>
                    <a
                        href="/learn/building/server-functions"
                    >Server functions</a>
                    <a
                        href="/learn/building/full-stack-boundaries"
                    >Full-stack async UI</a>
                    <a
                        href="/learn/building/rendering"
                    >Rendering and resumption</a>
                    <a
                        href="/learn/building/streaming"
                    >Streaming initial HTML</a>
                    <a href="/learn/building/styling">Styling and assets</a>
                    <a
                        href="/learn/building/conditional-classes"
                    >Conditional classes</a>
                    <a href="/learn/building/metadata">Head and metadata</a>
                    <a href="/learn/building/testing">Testing and examples</a>
                    <a
                        href="/learn/building/development"
                    >Development workflow</a>
                    <a
                        href="/learn/building/checkboxes"
                    >Checkboxes and typed events</a>
                    <a href="/learn/building/forms">Forms and submission</a>
                    <a
                        href="/learn/concepts/async-checkbox"
                    >Checkbox-driven async reads</a>
                    <a
                        href="/learn/concepts/async-choice"
                    >Select and radio async choices</a>
                    <a
                        href="/learn/concepts/keyed-checkbox"
                    >Checkboxes in keyed rows</a>
                    <a href="/learn/building/server-actions">Server actions</a>
                    <a href="/learn/building/todo">Todo application</a>
                </section>
                <section class="docs-nav-group">
                    <h3>Contributing</h3>
                    <a
                        href="/learn/contributing/documentation"
                    >Writing documentation</a>
                </section>
                <section class="docs-nav-group">
                    <h3>First-party extensions</h3>
                    <a href="/extensions">Extensions overview</a>
                    <a href="/extensions/auth/guide">Authentication</a>
                    <a href="/extensions/database">Database</a>
                    <a href="/extensions/i18n/guide">Internationalization</a>
                    <a href="/extensions/ui/guide">UI components</a>
                    <a href="/extensions/search/guide">Static search</a>
                    <a href="/extensions/prompts/guide">CLI prompts</a>
                </section>
                <section class="docs-nav-group">
                    <h3>Further Reading</h3>
                    <a href="/tools">Developer tools</a>
                    <a href="/learn/leptos">Gandr and Leptos</a>
                    <a href="/learn/examples">Code and live examples</a>
                    <a href="/roadmap">Release checklist</a>
                </section>
                <DocsExampleLinks />
            </nav>
            <nav class="docs-reference-links" aria-label="Reference topics">
                <section class="docs-nav-group">
                    <h3>Language</h3>
                    <a href="/reference">Reference overview</a>
                    <a href="/reference/text">Text and inputs</a>
                    <a href="/reference/forms">Forms</a>
                    <a
                        href="/reference/attributes"
                    >ARIA, data and visibility</a>
                    <a href="/reference/request-context">RequestContext</a>
                    <a href="/reference/actions">Server actions</a>
                    <a href="/reference/signal">signal</a>
                    <a href="/reference/bindings">let / var</a>
                    <a href="/reference/async">async / await</a>
                    <a href="/reference/effect">effect</a>
                </section>
                <section class="docs-nav-group">
                    <h3>Reactive Operations</h3>
                    <a href="/reference/untrack">untrack</a>
                    <a href="/reference/flush">flush</a>
                    <a href="/reference/latest">latest</a>
                    <a href="/reference/update">update</a>
                </section>
                <section class="docs-nav-group">
                    <h3>Components</h3>
                    <a
                        href="/reference/components"
                    >Components and props</a>
                    <a href="/reference/fragments">Fragments</a>
                    <a href="/reference/children">Children</a>
                    <a href="/reference/class">class</a>
                    <a
                        href="/reference/ownership"
                    >Static async ownership</a>
                    <a href="/reference/show">Show</a>
                    <a href="/reference/loading">Loading</a>
                    <a href="/reference/errored">Errored</a>
                    <a href="/reference/reveal">Reveal</a>
                    <a
                        href="/reference/server-boundaries"
                    >Server-function boundaries</a>
                    <a href="/reference/callbacks">Component callbacks</a>
                    <a href="/reference/for">For</a>
                    <a href="/reference/head">Title / Meta</a>
                </section>
                <section class="docs-nav-group">
                    <h3>Routing and Tooling</h3>
                    <a href="/reference/routing">Route files</a>
                    <a href="/reference/markdown">Markdown templates</a>
                    <a href="/reference/compiler">Compiler commands</a>
                    <a
                        href="/reference/editor"
                    >Editor and language server</a>
                </section>
                <section class="docs-nav-group">
                    <h3>Contributing</h3>
                    <a
                        href="/learn/contributing/documentation"
                    >Writing documentation</a>
                </section>
                <section class="docs-nav-group">
                    <h3>First-party extensions</h3>
                    <a href="/extensions">Extensions overview</a>
                    <a href="/extensions/auth/guide">Authentication</a>
                    <a href="/extensions/database">Database</a>
                    <a href="/extensions/i18n/guide">Internationalization</a>
                    <a href="/extensions/ui/guide">UI components</a>
                    <a href="/extensions/search/guide">Static search</a>
                    <a href="/extensions/prompts/guide">CLI prompts</a>
                </section>
            </nav>
        </aside>
    );
}

fn DocsOnThisPage() {
    return (
        <aside class="docs-toc" aria-label="On this page">
            <p class="docs-toc-title">On this page</p>
            <nav id="docs-outline"></nav>
        </aside>
    );
}

fn CompletedOptimizations() {
    return (
        <ul class="optimization-list">
            <li><strong>Batched insertion.</strong> Add fresh rows in groups of up to 128,
                reducing Wasm-to-browser calls and live DOM insertions.</li>
            <li><strong>Cached DOM templates.</strong> Parse static row markup once, clone it,
                and send only dynamic values to compiler-located bindings.</li>
            <li><strong>Bulk removal and clearing.</strong> Remove adjacent runs together and
                clear owned lists in bulk while preserving surrounding static content.</li>
            <li><strong>Delegated events.</strong> One collection listener handles row clicks,
                with generation checks to reject callbacks from removed rows.</li>
            <li><strong>Retained keyed DOM.</strong> Reuse row nodes by key so reordering
                preserves their identity and browser input state.</li>
            <li><strong>Move minimization.</strong> Keep the longest already-ordered subsequence
                in place and move the remaining rows.</li>
            <li><strong>Changed-value DOM writes.</strong> Update text and attributes only when
                their rendered values change.</li>
            <li><strong>Dependency-aware refresh.</strong> Skip unrelated row bindings and route
                eligible key-equality changes to the old and new matching rows.</li>
            <li><strong>Cached update metadata.</strong> Reuse registered targets and attribute
                names; updates send a binding ID and the new value.</li>
            <li><strong>Fewer state copies.</strong> Rotate owned buffers after validation and
                commit, borrow records during refresh, and skip reconciliation for unchanged key sequences.</li>
            <li><strong>Broader dirty-row refresh.</strong> Discover arbitrary changed rows,
                skip clean-row binding/snapshot work and fall back for dense edits.</li>
            <li><strong>Cheaper bookkeeping.</strong> Reuse the committed key index, narrow index
                entries and clear only the validation table's active working set.</li>
        </ul>
    );
}

fn DirtyRowResults() {
    return (
        <div class="dirty-row-results">
            <h3>Measured Goose-only comparison</h3>
            <p>Broader dirty-row refresh discovers arbitrary changed positions from declared
                fields, compares live UTF-8 text and skips clean-row refresh/snapshot copies.
                Dense changes fall back to a broad refresh. No author notification calls are required.</p>
            <div class="benchmark-table-scroll">
                <table class="benchmark-table dirty-row-matrix">
                    <caption>Matched baseline and current build; median milliseconds. Seven samples per
                        case, 17 for selection.</caption>
                    <thead>
                        <tr>
                            <th>Case</th>
                            <th>Baseline script</th>
                            <th>Current script</th>
                            <th>Baseline total</th>
                            <th>Current total</th>
                        </tr>
                    </thead>
                    <tbody>
                        <tr>
                            <th>Update 10th × 16</th>
                            <td>3.3</td>
                            <td>2.1</td>
                            <td>23.2</td>
                            <td>23.2</td>
                        </tr>
                        <tr>
                            <th>Select row</th>
                            <td>0.8</td>
                            <td>0.6</td>
                            <td>5.4</td>
                            <td>5.5</td>
                        </tr>
                        <tr>
                            <th>Swap rows</th>
                            <td>1.6</td>
                            <td>1.7</td>
                            <td>26.6</td>
                            <td>25.9</td>
                        </tr>
                    </tbody>
                </table>
            </div>
            <p>Update script time is 36% lower; total update time is unchanged. Other results
                are mixed. The first candidate also reduced update script time, but these
                measurements do not establish an end-to-end update speedup.</p>
            <p>Separate alternating-order, 100-sample Wasm diagnostics found sparse/no-op work
                about 70–81% cheaper, with dense edits 4–5% slower. Those diagnostics use
                no-op DOM capabilities and exclude browser decoding, DOM work and paint.</p>
            <p>Discovery and validation still scan rows; this is not write interception or a
                general field-level store. Conservative scalar/structural/opaque paths remain.
                Wasm costs 513 extra gzip bytes versus the baseline. All 74 collection checks pass.</p>
            <p>The final build was measured first on a user-confirmed quiet machine; CPU/power
                were not isolated. This focused comparison is separate from the older complete
                six-framework matrix.</p>
            <a
                class="text-link"
                href="/benchmarks/data/20261209T214153Z-d5e435a3/manifest.json"
            >Exact comparison and renderer provenance →</a>
        </div>
    );
}

fn PlannedOptimizations() {
    return (
        <ol class="optimization-list">
            <li><strong>Reduce remaining draft and discovery costs.</strong> Profile validation,
                draft initialization and the row discovery scan. Evaluate safe write tracking
                only with complete alias/helper coverage or an explicit conservative fallback.</li>
            <li><strong>Dynamic text costs.</strong> Measure string comparison, copying,
                UTF-8 decoding and value packets before choosing a representation change.</li>
            <li><strong>Memory, startup and delivery.</strong> Add upstream memory/startup
                coverage, retained high-water memory and complete payload measurements.
                Revisit page-level splitting before exploring shared libraries or islands.</li>
            <li><strong>Build-time comparison.</strong> Compare equivalent Gandr and Rust/Leptos
                applications with cold, warm, incremental and unchanged builds. Record
                toolchains, optimization flags and cache state separately.</li>
        </ol>
    );
}

fn GooseAdvantages() {
    return (
        <section>
            <h2>What Goose brings</h2>
            <details>
                <summary>
                    <strong>Memory-safe systems programming without lifetime annotations</strong>
                </summary>
                <p>Goose checks reference roots and ownership at compile time, while avoiding a separate lifetime language and an unsafe escape hatch. Gandr inherits this as a design foundation; Gandr’s own compiler profiles remain narrower than the full Goose language.</p>
            </details>
            <details>
                <summary>
                    <strong>Data stacks instead of a general-purpose heap</strong>
                </summary>
                <p>Goose organizes dynamic storage into compiler-managed data stacks and releases a scope’s storage together. The model avoids a garbage collector, reference counting and per-object destructors.</p>
            </details>
            <details>
                <summary>
                    <strong>Stable references while growable data expands</strong>
                </summary>
                <p>Goose’s growable containers are designed so a reference to an element remains valid as the container grows. This removes a class of reserve-and-rebind bookkeeping that other systems languages require.</p>
            </details>
            <details>
                <summary>
                    <strong>Nested values stored inline</strong>
                </summary>
                <p>Strings, records and nested arrays can be represented as one contiguous value rather than a graph of separately allocated objects. The tradeoff is that some variable-sized collections are sequential and need an explicit index when random access is required.</p>
            </details>
            <details>
                <summary>
                    <strong>Enums sized for their variants</strong>
                </summary>
                <p>Goose supports fixed and variable representations for algebraic data types. A program can choose indexable fixed storage or compact variant-sized storage according to the container’s needs.</p>
            </details>
            <details>
                <summary>
                    <strong>Relative links narrower than machine pointers</strong>
                </summary>
                <p>Typed relative references can be stored as small offsets, making linked structures compact and position-independent. Goose validates links when data is loaded rather than relying on pointer fixups.</p>
            </details>
            <details>
                <summary>
                    <strong>Verified data can be saved and loaded as bytes</strong>
                </summary>
                <p>Self-relative layouts can be serialized directly, then checked for valid lengths, tags and links when read. This is a Goose capability; Gandr does not yet expose it as a web framework API.</p>
            </details>
            <details>
                <summary>
                    <strong>In-place construction</strong>
                </summary>
                <p>Values are constructed at their final destination through nested calls. Goose can therefore build a record or collection without a temporary result and an extra copy.</p>
            </details>
            <details>
                <summary>
                    <strong>Errors can return across call frames</strong>
                </summary>
                <p>Goose’s checked <code>return ... from ...</code> mechanism lets a deeply nested parser return an error to its designated caller while intermediate functions keep ordinary signatures. Gandr documentation references this foundation but does not redefine the Goose construct.</p>
            </details>
            <details>
                <summary>
                    <strong>Generics and function blocks without closure objects</strong>
                </summary>
                <p>Goose treats generic function values as compile-time entities that can be specialized and inlined. This supports concise higher-order code without requiring escaping closures or a runtime function-object representation.</p>
            </details>
            <details>
                <summary>
                    <strong>Threads communicate through typed queues</strong>
                </summary>
                <p>Goose workers have separate memory and exchange flat typed values through queues. The model avoids shared mutable memory, locks and data races in the language’s thread model.</p>
            </details>
            <details>
                <summary>
                    <strong>Direct C interop and a C compilation path</strong>
                </summary>
                <p>Goose emits C and can bind supported signatures to C functions. The upstream compiler can also use its in-process TinyCC path; Gandr uses the same native foundation while adding its own browser/Wasm tooling.</p>
            </details>
            <details>
                <summary>
                    <strong>Goose benchmarks versus C++ and safe Rust</strong>
                </summary>
                <p>Goose reports faster execution and lower memory use than C++ and safe Rust in its own benchmark suite, attributing the results to its layouts and memory model. Gandr treats those as goals and influences, not as measured Gandr performance claims; current measurements live on the
                    <a href="/benchmarks">Benchmarks</a> page.</p>
            </details>
            <details>
                <summary>
                    <strong>Limitations and tradeoffs</strong>
                </summary>
                <p>Data placement matters. Recursive work and variable-size collections have restrictions; function values cannot escape and compilation covers the whole program. A stale pool reference can still be a logic error. The upstream limitations section explains these tradeoffs.</p>
            </details>
        </section>
    );
}

fn WhyGandr() {
    return (
        <section class="section container">
            <div class="section-heading">
                <div>
                    <p class="eyebrow">WHY GANDR</p>
                    <h2>Full-stack reactivity. Signals built into the language.</h2>
                </div>
            </div>
            <p
                class="section-intro"
            >Gandr is a full-stack fine-grained reactive framework built on Goose: first-class signals, native server binaries and reactive WebAssembly clients, with typed async server calls.</p>
            <p>Why Goose? Its compiler checks memory safety without handwritten lifetime annotations or manual allocation and freeing. That gives Gandr a compact systems-language foundation for people and LLMs.</p>
            <a
                class="text-link"
                href="/learn/why-gandr"
            >Why Gandr, then why Goose →</a>
        </section>
    );
}

fn ExtensionsSidebar() {
    return (
        <aside class="docs-sidebar">
            <p class="eyebrow">EXTENSIONS</p>
            <nav
                class="docs-learn-links extension-sidebar"
                aria-label="Extension documentation"
            >
                <section class="docs-nav-group">
                    <a href="/extensions">All extensions</a>
                </section>
                <section class="docs-nav-group">
                    <h3>Authentication</h3>
                    <a href="/extensions/auth">Introduction</a>
                    <a href="/extensions/auth/guide">Guide and examples</a>
                </section>
                <section class="docs-nav-group">
                    <h3>ORM</h3>
                    <a href="/extensions/database">Introduction</a>
                    <a
                        href="/extensions/database/async-tasks"
                    >Async database tasks</a>
                    <a href="/extensions/database/mutations">Typed mutations</a>
                </section>
                <section class="docs-nav-group">
                    <h3>Internationalization</h3>
                    <a href="/extensions/i18n">Introduction</a>
                    <a href="/extensions/i18n/guide">Guide and examples</a>
                </section>
                <section class="docs-nav-group">
                    <h3>UI components</h3>
                    <a href="/extensions/ui">Introduction</a>
                    <a href="/extensions/ui/guide">Guide and examples</a>
                </section>
                <section class="docs-nav-group">
                    <h3>Static search</h3>
                    <a href="/extensions/search">Introduction</a>
                    <a href="/extensions/search/guide">Build and query</a>
                </section>
                <section class="docs-nav-group">
                    <h3>CLI prompts</h3>
                    <a href="/extensions/prompts">Introduction</a>
                    <a href="/extensions/prompts/guide">API and examples</a>
                </section>
                <section class="docs-nav-group">
                    <a href="/learn">Core platform documentation</a>
                    <a href="/tools">Developer tools</a>
                </section>
            </nav>
        </aside>
    );
}
