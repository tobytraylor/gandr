// This site's content and interactions are authored in GSX and compiled to Goose.
fn SiteNav() {
    return (
        <header class="site-header">
            <a class="skip-link" href="#content">Skip to content</a>
            <nav class="nav container" aria-label="Main navigation">
                <a class="brand" href="/" aria-label="Gandr home">
                    <span class="brand-symbol">
                        <img
                            class="brand-logo"
                            src="/logo.png"
                            alt=""
                        />
                    </span>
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
                <a
                    class="nav-beta"
                    href="/roadmap"
                    title="Gandr is in beta. APIs may change."
                >Beta</a>
                <a
                    class="nav-github"
                    href="https://github.com/tobytraylor/gandr"
                    aria-label="Gandr on GitHub"
                    title="Gandr on GitHub"
                >
                    <span
                        class="github-mark"
                        aria-hidden="true"
                    ></span>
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
            <div class="preview-heading">
                <span
                    class="live-dot"
                    aria-hidden="true"
                ></span>
                <span>Try it. This is the real thing.</span>
                <small>WASM</small>
            </div>
            <div class="live-preview">
                <Counter />
            </div>
        </aside>
    );
}

fn HeroFeatureFooter(children: Children) {
    return
    <div class="hero-feature-footer">
    {children}
    </div>
    ;
}

fn HeroAsyncTiming() {
    signal tick = 42;
    signal userCall = tick < 7 ? "fetchNumber(1)": "21";
    signal flagsCall = tick < 13 ? "fetchNumber(2)": "4";
    signal joinCall = tick < 22 ? "join(user, summary)":(
        tick < 29 ? "join(21, 8)": "29"
    );
    return (
        <div
            class="hero-async-graph"
            data-async-graph="true"
            data-clock-viewport="true"
        >
            <div class="hero-async-graph-head">
                <span class="eyebrow">ILLUSTRATED REQUEST TIMING</span>
                <button
                    class="hero-async-replay"
                    type="button"
                    data-async-replay="true"
                    onClick={() => tick = 0}
                >Replay</button>
                <button
                    type="button"
                    class="gandr-document-clock"
                    value="100"
                    data-clock-motion="respect"
                    onClick={() => tick =(tick + 1) % 43}
                >Advance illustration</button>
            </div>
            <pre
                class="hero-async-code"
                aria-label="Illustrated async dependency order"
            >
                <span class="hero-async-code-line">let summary =
                    <code
                        data-async-call="summary"
                        data-async-settling={tick >= 20 && tick < 22}
                        data-async-state={
                            tick < 13 ? "waiting":(
                                tick < 22 ? "active": "resolved"
                            )
                        }
                    >
                        <span hidden={tick >= 22}>loadSummary(<span
                                data-async-call="flags"
                                data-async-settling={tick >= 11 && tick < 13}
                                data-async-state={
                                    tick < 13 ? "active": "resolved"
                                }
                            >{flagsCall}
                            </span>)</span>
                        <span hidden={tick < 22}>8</span>
                    </code>;</span>
                <span class="hero-async-code-line">let user =
                    <code
                        data-async-call="user"
                        data-async-state={
                            tick < 2 ? "waiting":(
                                tick < 7 ? "active": "resolved"
                            )
                        }
                        data-async-settling={tick >= 5 && tick < 7}
                    >{userCall}
                    </code>;</span>
                <span class="hero-async-code-line">return
                    <code
                        data-async-call="join"
                        data-async-settling={tick >= 27 && tick < 29}
                        data-async-state={
                            tick < 22 ? "waiting":(
                                tick < 29 ? "active": "resolved"
                            )
                        }
                    >{joinCall}
                    </code>;</span>
            </pre>
            <p class="hero-async-reduced-summary">The later user request finishes while the first line still waits.
                When the inner request returns 4, that first line starts
                <code>loadSummary(4)</code>. Its result is 8. Then
                <code>join(21, 8)</code> returns 29.</p>
            <p class="hero-feature-visual-caption hero-async-phase">{
                tick < 2 ? "Line 1 starts the inner request. The outer call needs its result.":(
                    tick < 7 ? "Line 2 starts while line 1 is still waiting.":(
                        tick < 13 ? "Line 2 is ready. Line 1 still has work to do.":(
                            tick < 22 ? "Back on line 1, the inner result 4 starts loadSummary(4).":(
                                tick < 29 ? "Both values are ready. Line 3 can start join.": "The function returns 29."
                            )
                        )
                    )
                )
            }
            </p>
        </div>
    );
}

fn HeroCoherentUpdate() {
    signal tick = 0;
    signal stage = tick / 10;
    signal published = stage >= 5;
    return (
        <article
            class="hero-feature-block hero-feature-coherent"
            id="coherent-updates"
            data-feature-reveal="true"
            data-coherent-stage={stage}
            data-coherent-progress={tick % 10}
            data-clock-viewport="true"
        >
            <p class="eyebrow">COHERENT ASYNC UPDATES</p>
            <h2 class="hero-feature-title word-reveal">One update. One coherent screen.</h2>
            <p class="hero-feature-description">Switch to February. Revenue can arrive first, but January’s label, revenue, expenses and profit stay together until the February view is ready. Activity can update independently.</p>
            <div class="hero-coherent-actions">
                <button
                    class="hero-async-replay"
                    type="button"
                    onClick={() => tick = 0}
                >Replay update</button>
                <button
                    class="hero-async-replay"
                    type="button"
                    disabled={published}
                    onClick={() => tick =(stage + 1) * 10}
                >Next step</button>
                <button
                    type="button"
                    class="gandr-document-clock"
                    value="140"
                    data-clock-motion="respect"
                    disabled={published}
                    onClick={() => tick++}
                >Advance coherent update</button>
            </div>
            <div class="hero-coherent-layout">
                <div class="hero-coherent-scene">
                    <div
                        class="hero-coherent-published"
                        aria-label="Published screen"
                    >
                        <strong data-coherent-month="true">{
                            published ? "February": "January"
                        }
                        </strong>
                        <span>Revenue
                            <strong data-coherent-revenue="true">{
                                published ? 160: 120
                            }
                            </strong>
                        </span>
                        <span>Expenses
                            <strong data-coherent-expenses="true">{
                                published ? 95: 80
                            }
                            </strong>
                        </span>
                        <span>Profit
                            <strong data-coherent-profit="true">{
                                published ? 65: 40
                            }
                            </strong>
                        </span>
                        <span>Activity
                            <strong data-coherent-activity="true">{
                                stage >= 4 ? 8: 7
                            }
                            </strong>
                        </span>
                    </div>
                    <div
                        id="feature-coherent-updates"
                        data-illustration-source="/graphics/effects/coherent-updates.wasm"
                    ></div>
                    <p class="hero-feature-note hero-coherent-status">
                    {
                        stage == 0 ? "January is visible.":(
                            stage == 1 ? "February’s revenue and expenses load together.":(
                                stage == 2 ? "Revenue 160 is ready. The screen still shows January.":(
                                    stage == 3 ? "A separate activity refresh starts while expenses are pending.":(
                                        stage == 4 ? "Activity updates to 8. January still holds.": "Expenses 95 arrives. February’s label, revenue, expenses and profit appear together."
                                    )
                                )
                            )
                        )
                    }
                    </p>
                </div>
                <div class="hero-coherent-source">
                    <pre
                        class="hero-feature-code hero-coherent-code"
                        data-highlight-tokens="month revenue expenses profit updates"
                    >
                        <DocCoherentDashboardSource />
                    </pre>
                </div>
            </div>
            <p class="hero-feature-visual-caption">The <code>month</code> signal coordinates the dashboard. When it changes, Gandr keeps showing January until every async read that depends on it is ready. Then the new month, revenue, expenses and profit appear together. Activity follows its own signal and can update sooner.</p>
            <HeroFeatureFooter>
                <span>Inspired by
                    <a href="https://docs.solidjs.com/concepts/async-reactivity/">SolidJS 2</a>
                </span>
                <a class="hero-feature-learn" href="/learn/concepts/text#when-do-related-updates-appear">Learn coherent updates →</a>
            </HeroFeatureFooter>
        </article>
    );
}

fn HeroTracePoint(time: i64, current: bool, reached: bool) {
    return (
        <li aria-current={current ? "step": "false"} data-reached={reached}>{
            time
        } ms</li>
    );
}

fn HeroOwnedResults() {
    signal step = 0;
    signal showHypothetical = false;
    signal rowReady = step == 5;
    signal oldReply = step >= 3;
    signal freshReply = step >= 4;
    return (
        <article
            class="hero-feature-block hero-feature-owned"
            data-feature-reveal="true"
            data-ownership-step={step}
            id="temporal-replay"
        >
            <p class="eyebrow">COMPONENT OWNERSHIP</p>
            <h2 class="hero-feature-title word-reveal">A late reply can’t update a retired row.</h2>
            <p class="hero-feature-description">Step through a saved async-row test. Reusing key 1 creates a new generation with its own request.</p>
            <div class="hero-owned-scene">
                <div class="hero-owned-board demo-network-panel">
                    <h3>Saved test timeline</h3>
                    <ol class="hero-owned-times" aria-label="Virtual time">
                        <HeroTracePoint
                            time={0}
                            current={step == 0}
                            reached={true}
                        />
                        <HeroTracePoint
                            time={4}
                            current={step == 1}
                            reached={step >= 1}
                        />
                        <HeroTracePoint
                            time={8}
                            current={step == 2}
                            reached={step >= 2}
                        />
                        <HeroTracePoint
                            time={12}
                            current={step == 3}
                            reached={oldReply}
                        />
                        <HeroTracePoint
                            time={20}
                            current={step == 4}
                            reached={freshReply}
                        />
                        <HeroTracePoint
                            time={30}
                            current={rowReady}
                            reached={rowReady}
                        />
                    </ol>
                    <div class="hero-owned-track hero-owned-track-old">
                        <span class="hero-owned-label">Request A · generation A</span>
                        <div class="hero-owned-rail" aria-hidden="true">
                            <span data-active="true"></span>
                            <span data-active={step >= 1}></span>
                            <span data-active={oldReply}>{oldReply ? "×": ""}
                            </span>
                        </div>
                        <strong data-owned-old="true">{
                            step == 0 ? "Pending":(
                                oldReply ? "Late reply 999 discarded": "Cancelled on removal"
                            )
                        }
                        </strong>
                    </div>
                    <div class="hero-owned-track hero-owned-track-fresh">
                        <span class="hero-owned-label">Request B · generation B</span>
                        <div class="hero-owned-rail" aria-hidden="true">
                            <span data-active={step >= 2}></span>
                            <span data-active={freshReply}>{
                                freshReply ? "✓": ""
                            }
                            </span>
                            <span data-active={rowReady}>{rowReady ? "0": ""}
                            </span>
                        </div>
                        <strong data-owned-fresh="true">{
                            step < 2 ? "Waiting for a row":(
                                rowReady ? "Reply 0 published":(
                                    freshReply ? "Reply 0 accepted": "Pending"
                                )
                            )
                        }
                        </strong>
                    </div>
                </div>
                <div class="hero-owned-inspector">
                    <h3>Visible DOM</h3>
                    <strong data-owned-row="true" aria-live="polite">{
                        step == 1 ? "Removed":(
                            step == 0 ? "Generation A · Loading":(
                                rowReady ? "Generation B · Result 0": "Generation B · Loading"
                            )
                        )
                    }
                    </strong>
                    <ul class="hero-owned-checks" aria-label="Test assertions">
                        <li><span data-pass={oldReply}>{
                                oldReply ? "Pass": "Waiting"
                            }
                            </span> Retired reply rejected</li>
                        <li><span data-pass={freshReply}>{
                                freshReply ? "Pass": "Waiting"
                            }
                            </span> Fresh value accepted</li>
                        <li><span data-pass={rowReady}>{
                                rowReady ? "Pass": "Waiting"
                            }
                            </span> Continuation publishes 0</li>
                    </ul>
                    <div
                        class="hero-owned-hypothetical"
                        hidden={!showHypothetical}
                    >
                        <h3>Hypothetical key-only guard</h3>
                        <p data-owned-first-failure="true">{
                            oldReply ? "First failure at 12 ms: accepted A from a retired generation.":
                            "A guard that checks only the key would accept the retired reply."
                        }
                        </p>
                    </div>
                </div>
            </div>
            <div class="hero-coherent-actions">
                <button
                    class="hero-async-replay"
                    type="button"
                    disabled={rowReady}
                    onClick={() => step++}
                >{
                    step == 0 ? "Remove row":(
                        step == 1 ? "Re-add key 1":(
                            step == 2 ? "Deliver the old reply":(
                                step == 3 ? "Deliver the fresh reply":(
                                    rowReady ? "Sequence complete": "Advance to 30 ms"
                                )
                            )
                        )
                    )
                }
                </button>
                <button
                    class="hero-async-replay"
                    type="button"
                    disabled={step == 0}
                    onClick={() => step--}
                >Previous step</button>
                <button
                    class="hero-async-replay"
                    type="button"
                    onClick={() => step = 0}
                >Reset sequence</button>
                <button
                    class="hero-async-replay"
                    type="button"
                    aria-pressed={showHypothetical}
                    onClick={() => showHypothetical = !showHypothetical}
                >Hypothetical bug</button>
            </div>
            <p class="hero-feature-note">This diagram follows the saved test fixture. The fresh reply is accepted at 20 ms. A continuation publishes the result at 30 ms.
                <a href="/learn/contributing/development#replay-the-async-row-regression">Run the test</a> or
                <a href="/learn/examples/async-collection-rows">read the async keyed-row source</a>.</p>
            <HeroFeatureFooter>
                <a class="hero-feature-learn" href="/learn/concepts/ownership">Learn component ownership →</a>
            </HeroFeatureFooter>
        </article>
    );
}

fn HeroResumption() {
    signal stage = 0;
    signal delivered = stage >= 1;
    signal active = stage >= 2;
    signal details = stage == 3;
    return (
        <article
            class="hero-feature-block hero-feature-resume"
            data-feature-reveal="true"
            id="resumption"
            data-resume-stage={stage}
        >
            <p class="eyebrow">SERVER TO BROWSER</p>
            <h2 class="hero-feature-heading word-reveal">Resume where the server left off.</h2>
            <p class="hero-feature-description">Read the server-rendered page as soon as it arrives. Then see browser Wasm accept its state and make the existing page interactive.</p>
            <ol class="hero-resume-steps" aria-label="Resumption stages">
                <li aria-current={stage == 0 ? "step": "false"}>Render on server</li>
                <li aria-current={stage == 1 ? "step": "false"}>Show HTML</li>
                <li aria-current={stage == 2 ? "step": "false"}>Resume in Wasm</li>
                <li aria-current={details ? "step": "false"}>Respond to a click</li>
            </ol>
            <div class="hero-resume-scene">
                <div class="hero-resume-panel">
                    <h3>Server</h3>
                    <p>Availability request completed</p>
                    <div
                        class="hero-resume-packet demo-network-panel"
                        data-delivered={delivered}
                    >
                        <span>HTML</span>
                        <span>State image · available = 12</span>
                    </div>
                </div>
                <div class="hero-resume-panel">
                    <h3>Browser</h3>
                    <p hidden={delivered}>Waiting for HTML</p>
                    <div
                        class="hero-resume-page demo-browser-panel"
                        hidden={!delivered}
                        data-resume-page="true"
                    >
                        <div
                            class="demo-browser-toolbar-html"
                            aria-hidden="true"
                        >
                            <span class="demo-browser-dots">
                                <span></span>
                                <span></span>
                                <span></span>
                            </span>
                            <span class="demo-browser-address-html">Browser /availability</span>
                        </div>
                        <div class="hero-resume-page-content">
                            <strong>Available seats: 12</strong>
                            <button
                                class="hero-async-replay"
                                type="button"
                                disabled={!active}
                                aria-expanded={details}
                                aria-controls="resumed-seat-details"
                                onClick={() => stage = details ? 2: 3}
                            >{details ? "Hide details": "Show details"}
                            </button>
                            <p id="resumed-seat-details" hidden={!details}>Four front-row seats included.</p>
                        </div>
                    </div>
                    <p class="hero-resume-metric">Repeated data requests
                        <strong>0</strong>
                    </p>
                </div>
            </div>
            <p class="hero-resume-status" aria-live="polite">{
                details ? "The click reveals details using the state already in the browser.":(
                    active ? "Wasm validates the state image and attaches to the existing HTML. Try Show details.":(
                        delivered ? "The HTML is readable while Wasm loads.": "The server has rendered the result and prepared its state image."
                    )
                )
            }
            </p>
            <div class="hero-coherent-actions">
                <button
                    class="hero-async-replay"
                    type="button"
                    disabled={active}
                    onClick={() => stage = delivered ? 2: 1}
                >{delivered ? "Load Wasm and resume": "Deliver HTML and state"}
                </button>
                <button
                    class="hero-async-replay"
                    type="button"
                    onClick={() => stage = 0}
                >Reset resumption</button>
            </div>
            <p class="hero-feature-note">This illustrates a completed async page. The
                <a href="/async-signals">running async signals example</a> resumes its initial values and requests fresh data when its input changes.</p>
            <HeroFeatureFooter>
                <span>Inspired by
                    <a href="https://qwik.dev/docs/concepts/resumable/">Qwik</a>
                </span>
                <a
                    class="hero-feature-learn"
                    href="/learn/building/rendering#resumption"
                >Learn resumption →</a>
            </HeroFeatureFooter>
        </article>
    );
}

fn HeroRepairLoop() {
    signal stage = 0;
    return (
        <section
            id="agent-repair"
            class="hero-agent-repair"
            aria-label="Compiler repair example"
            data-repair-stage={stage}
        >
            <h3>From compiler error to checked repair</h3>
            <div class="hero-coherent-actions">
                <button
                    class="hero-async-replay"
                    type="button"
                    aria-pressed={stage == 0}
                    onClick={() => stage = 0}
                >1. Check</button>
                <button
                    class="hero-async-replay"
                    type="button"
                    aria-pressed={stage == 1}
                    onClick={() => stage = 1}
                >2. Read the card</button>
                <button
                    class="hero-async-replay"
                    type="button"
                    aria-pressed={stage == 2}
                    onClick={() => stage = 2}
                >3. Apply and check</button>
            </div>
            <div class="hero-agent-repair-content">
                <div>
                    <div hidden={stage == 2}>
                        <pre class="hero-feature-code">
                            <DocAgentRepairBeforeSource />
                        </pre>
                    </div>
                    <div hidden={stage != 2}>
                        <pre class="hero-feature-code">
                            <DocAgentRepairAfterSource />
                        </pre>
                    </div>
                </div>
                <div class="hero-repair-output">
                    <div hidden={stage != 0}>
                        <code>gandr check --diagnostics json</code>
                        <p><strong>GANDR-R001</strong> · App.gsx, line 3, column 17</p>
                        <pre class="hero-repair-excerpt">
                            <code>{
                                "    return (<p>{count()}</p>);\n                ^"
                            }
                            </code>
                        </pre>
                        <p>reactive binding count is not callable; use the bare name count</p>
                    </div>
                    <div hidden={stage != 1}>
                        <code>gandr guide GANDR-R001</code>
                        <h4>Signal reads are bare</h4>
                        <p>Read <code>count</code> by name. Remove the parentheses from
                            <code>count()</code>.</p>
                        <a href="/reference/compiler">Compiler diagnostics and offline guides</a>
                    </div>
                    <div hidden={stage != 2}>
                        <code>gandr check --diagnostics json</code>
                        <p class="hero-repair-ok"><strong>Check passed.</strong> The component now reads the signal by name.</p>
                    </div>
                </div>
            </div>
        </section>
    );
}

fn HeroFeatures() {
    signal illustrationOrder = "natural";
    signal illustrationPlayback = 0;
    signal illustrationPolicy = illustrationOrder == "sequential" ? 1:(
        illustrationOrder == "together" ? 2: 0
    );
    return (
        <section
            class="hero-features container"
            aria-label="Gandr feature highlights"
        >
            <div class="hero-feature-intro">
                <p class="eyebrow">A SMALLER PATH FROM IDEA TO RUNNING CODE</p>
                <h2 class="hero-feature-title word-reveal">One language.
                    <span class="hero-feature-detail">Connected end to end.</span>
                </h2>
                <p class="hero-feature-description">Gandr brings checked native memory, fine-grained signals, and direct feedback for the people building with code and the agents helping them.</p>
            </div>
            <div class="hero-feature-list">
                <article class="hero-feature-block" data-feature-reveal="true">
                    <p class="eyebrow">NATIVE FOUNDATION</p>
                    <h2 class="hero-feature-title word-reveal">Native execution.
                        <span class="hero-feature-detail">No lifetime annotations. No garbage collector.</span>
                    </h2>
                    <p class="hero-feature-description">Aiming for Rust-class speed and shorter compile times, built on Goose's checked memory model.</p>
                    <HeroFeatureFooter>
                        <span>Built on
                            <a href="https://aardappel.github.io/goose/">Goose</a>
                        </span>
                        <a
                            class="hero-feature-learn"
                            href="/learn/goose/features"
                        >Learn the native foundation →</a>
                    </HeroFeatureFooter>
                </article>
                <article class="hero-feature-block" data-feature-reveal="true">
                    <p class="eyebrow">FIRST-CLASS SIGNALS</p>
                    <h2 class="hero-feature-title word-reveal">Signals built into the language.</h2>
                    <p class="hero-feature-description">Read values by name. Let the compiler connect their dependencies.</p>
                    <div class="hero-code-morph-labels">
                        <span data-code-morph-language="true">SolidJS 2 / Leptos</span>
                        <span aria-hidden="true">Gandr / GSX</span>
                        <button
                            class="hero-async-replay"
                            type="button"
                            data-code-morph-replay
                            hidden
                        >Replay comparison</button>
                    </div>
                    <pre
                        class="hero-feature-code hero-signal-code"
                        data-code-morph="signals"
                        aria-label="Gandr signal example"
                    >
                        <DocDerivedSource />
                    </pre>
                    <div class="hero-code-morph-sources" hidden>
                        <DocDerivedSolidSource />
                        <DocDerivedLeptosSource />
                    </div>
                    <p class="hero-feature-note">price and quantity hold values. total is a memo. The effect runs when total changes.</p>
                    <HeroFeatureFooter>
                        <span>Inspired by
                            <a href="https://docs.solidjs.com/concepts/reactivity/">SolidJS</a>
                        </span>
                        <a class="hero-feature-learn" href="/reference/signal">Learn signals →</a>
                    </HeroFeatureFooter>
                </article>
                <article class="hero-feature-block" data-feature-reveal="true">
                    <p class="eyebrow">REACTIVE BY DESIGN</p>
                    <h2 class="hero-feature-title word-reveal">Fine-grained reactivity.</h2>
                    <p class="hero-feature-description">Signal changes flow through dependent values to the DOM bindings that use them.</p>
                    <div
                        class="hero-dependency-example"
                        role="img"
                        aria-label="Changing count from zero to one updates doubled and its text; the independent theme branch stays unchanged"
                    >
                        <div class="hero-feature-flow hero-flow-affected">
                            <strong>count: 0 → 1</strong>
                            <span aria-hidden="true">→</span>
                            <strong>doubled: 0 → 2</strong>
                            <span aria-hidden="true">→</span>
                            <strong class="hero-flow-ready">text: 0 → 2</strong>
                        </div>
                        <div class="hero-feature-flow hero-flow-unrelated">
                            <strong>theme: dark</strong>
                            <span aria-hidden="true">→</span>
                            <strong>theme binding unchanged</strong>
                        </div>
                    </div>
                    <p class="hero-feature-note">Changing count recalculates doubled and updates its text. The independent theme branch stays untouched; the component does not rerender as a whole.</p>
                    <HeroFeatureFooter>
                        <span>Inspired by
                            <a href="https://docs.solidjs.com/concepts/reactivity/">SolidJS</a>
                        </span>
                        <a
                            class="hero-feature-learn"
                            href="/learn/concepts/reactivity"
                        >Learn reactivity →</a>
                    </HeroFeatureFooter>
                </article>
                <article
                    class="hero-feature-block"
                    id="async-execution"
                    data-feature-reveal="true"
                >
                    <p class="eyebrow">ASYNC BUILT IN</p>
                    <h2 class="hero-feature-title word-reveal">Async belongs in the graph.</h2>
                    <p class="hero-feature-description">Async reads are dependencies: independent requests can start together, while derived work waits for ready inputs.</p>
                    <HeroAsyncTiming />
                    <details class="hero-async-details">
                        <summary>Loading, errors and the remote request</summary>
                        <pre class="hero-feature-code">
                            <DocAsyncBoundarySource />
                        </pre>
                        <pre class="hero-feature-code">
                            <DocAsyncRequestAdapterSource />
                        </pre>
                        <p class="hero-feature-note"><code>loadValue</code> connects the request to a signal; doubled waits for its value.
                            <code>Loading</code> and <code>Errored</code> supply pending and failure UI. The capability maps each input to its HTTP GET URL.</p>
                    </details>
                    <p class="hero-feature-note">See the supported
                        <a href="/learn/concepts/loading">Loading</a> and
                        <a href="/learn/concepts/errored">Errored</a> examples.
                    </p>
                    <HeroFeatureFooter>
                        <span>Inspired by
                            <a href="https://docs.solidjs.com/concepts/async-reactivity/">SolidJS 2</a>
                        </span>
                        <a
                            class="hero-feature-learn"
                            href="/learn/concepts/async-dispatch"
                        >Compare async execution →</a>
                    </HeroFeatureFooter>
                </article>
                <HeroCoherentUpdate />
                <HeroOwnedResults />
                <article
                    class="hero-feature-block hero-feature-memory"
                    data-feature-reveal="true"
                >
                    <div class="hero-feature-memory-copy">
                        <p class="eyebrow">STACK-OWNED MEMORY</p>
                        <h2 class="hero-feature-heading word-reveal">Goose has no heap, only stacks</h2>
                        <p class="hero-feature-description">Goose's built-in arena-style memory model is a natural fit for request processing. Request data grows in contiguous, scope-owned stacks; when its owning scope ends, reclaiming that storage means restoring stack tops instead of walking every object.</p>
                        <p class="hero-feature-note">Contiguous buffers support efficient borrowing and bulk writes. This illustration shows a buffered handoff: the transport keeps its own output alive while the network write completes.</p>
                    </div>
                    <div
                        id="feature-memory-visual"
                        class="hero-feature-memory-visual"
                        data-memory-visual="stack-arena"
                        aria-label="Illustration of scope-owned stack and arena memory"
                    >
                        <div class="hero-memory-stack" aria-hidden="true">
                            <span class="hero-memory-label">call stack</span>
                            <span class="hero-memory-block hero-memory-block-a"></span>
                            <span class="hero-memory-block hero-memory-block-b"></span>
                            <span class="hero-memory-label">data stack</span>
                            <span class="hero-memory-block hero-memory-block-a"></span>
                            <span class="hero-memory-label">response buffer</span>
                            <span class="hero-memory-block hero-memory-block-b"></span>
                            <span class="hero-memory-top">scope top →</span>
                        </div>
                        <div class="hero-memory-release">scope ends · restore tops</div>
                        <p class="hero-feature-visual-caption">A buffered request moves through the call stack, data stack and response buffer.</p>
                    </div>
                    <HeroFeatureFooter>
                        <span>Memory model by
                            <a href="https://aardappel.github.io/goose/">Goose</a>
                        </span>
                        <a
                            class="hero-feature-learn"
                            href="/learn/goose/memory-and-arrays"
                        >Learn Goose memory and arrays →</a>
                    </HeroFeatureFooter>
                </article>
                <HeroResumption />
                <article
                    class="hero-feature-block hero-feature-streaming"
                    data-feature-reveal="true"
                >
                    <p class="eyebrow">OUT-OF-ORDER STREAMING SSR</p>
                    <h2 class="hero-feature-title word-reveal">Stream now. Fill placeholders later.</h2>
                    <p class="hero-feature-description">Available HTML goes first. Pending regions get placeholders after a shared wait; later HTML fragments replace them in place.</p>
                    <div
                        class="hero-feature-flow"
                        aria-label="Available HTML, a placeholder, then its replacement"
                    >
                        <strong class="hero-flow-ready">HTML</strong>
                        <span aria-hidden="true">→</span>
                        <strong class="hero-flow-slot">Placeholder</strong>
                        <span aria-hidden="true">→</span>
                        <strong class="hero-flow-ready">Patch</strong>
                    </div>
                    <section
                        class="hero-async-rendering"
                        data-async-rendering="true"
                        aria-label="Async rendering illustration"
                    >
                        <h3>How async rendering streams</h3>
                        <div
                            class="hero-async-rendering-controls"
                            data-illustration-order={illustrationPolicy}
                            data-illustration-playback={illustrationPlayback}
                        >
                            <label>Reveal order
                                <select
                                    value={illustrationOrder}
                                    onChange={
                                        (event) => illustrationOrder = event.currentTarget.value
                                    }
                                >
                                    <option value="natural">Natural</option>
                                    <option value="sequential">Sequential</option>
                                    <option value="together">Together</option>
                                </select>
                            </label>
                            <button
                                class="hero-async-replay"
                                type="button"
                                onClick={() => illustrationPlayback++}
                            >Pause</button>
                        </div>
                        <div
                            id="feature-async-rendering"
                            class="hero-async-rendering-stage"
                            data-illustration-source="/graphics/effects/async-rendering.wasm"
                        >
                            <img
                                src="/graphics/assets/async-rendering.png"
                                alt="Component output moves through the network to the browser. Hollow slots mark output that is still pending."
                            />
                        </div>
                        <p class="hero-async-rendering-caption">Natural reveals each sibling as it becomes ready. Sequential reveals siblings in source order. Together waits for the whole group. The diagram holds network timing fixed for comparison. In Gandr, the server can also apply Reveal before releasing content.</p>
                    </section>
                    <HeroFeatureFooter>
                        <span>Inspired by
                            <a href="https://docs.solidjs.com/reference/solid-web/rendering-ssr/render-to-stream/">SolidJS</a> and
                            <a href="https://leptos.dev/">Leptos</a>
                        </span>
                        <a
                            class="hero-feature-learn"
                            href="/learn/building/streaming"
                        >Learn streaming SSR →</a>
                    </HeroFeatureFooter>
                </article>
                <article
                    class="hero-feature-block hero-feature-agents"
                    data-feature-reveal="true"
                >
                    <div class="hero-feature-agent-copy">
                        <p class="eyebrow">AGENT-FIRST AUTHORING</p>
                        <h2 class="hero-feature-heading word-reveal">Care for the agents.</h2>
                        <p class="hero-feature-description">Concise code, native execution, and checked memory. No lifetime annotations to author and maintain. No garbage collector.</p>
                        <ul class="hero-agent-benefits">
                            <li><strong>Help travels with the compiler.</strong> Offline guide cards explain supported syntax and repairs through
                                <code>gandr guide</code>.</li>
                            <li><strong>Feedback an agent can act on.</strong> Source locations, expected and received types, and supported repair guidance help make the next edit useful.</li>
                            <li><strong>Structured checks for tools.</strong>
                                <code>gandr check --diagnostics json</code> supplies machine-readable feedback.</li>
                            <li><strong>Shorter edit loops.</strong> Incremental builds reuse unchanged work; development pages compile when requested.</li>
                        </ul>
                    </div>
                    <div
                        id="feature-agent-visual"
                        class="hero-feature-agent-visual"
                        aria-hidden="true"
                    >
                        <img
                            class="hero-agent-fallback"
                            src="/logo.png"
                            alt=""
                        />
                    </div>
                    <HeroRepairLoop />
                    <HeroFeatureFooter>
                        <span>Inspired by
                            <a href="https://github.com/anomalyco/blood/blob/dev/docs/guide/README.md">Blood's offline cards</a> and
                            <a href="https://docs.solidjs.com/reference/solid-js/diagnostics/">Solid 2's actionable diagnostics</a>
                        </span>
                        <a
                            class="hero-feature-learn"
                            href="/reference/compiler#build-and-check"
                        >Learn compiler feedback →</a>
                    </HeroFeatureFooter>
                </article>
            </div>
        </section>
    );
}

fn Hero() {
    return (
        <section class="hero">
            <div
                id="hero-reactions"
                class="hero-visualization"
                aria-hidden="true"
            ></div>
            <div class="hero-inner container">
                <div class="hero-brand">
                    <img
                        class="hero-logo"
                        src="/logo.png"
                        alt="Gandr mascot"
                    />
                </div>
                <div class="hero-summary">
                    <p class="eyebrow">NATIVE SERVER. WASM BROWSER.</p>
                    <h1 class="word-reveal">Full-stack reactivity.
                        <span class="hero-feature-detail">Built for agents.</span>
                    </h1>
                    <p class="hero-feature-description">A fine-grained reactive framework for agents and the people who love them. Built on Goose, with first-class signals and async work in the dependency graph. Native on the backend. WebAssembly in the browser.</p>
                    <p class="hero-feature-note">No lifetime annotations or garbage collector. Designed for Rust-class speed and faster builds.</p>
                    <a class="button button-primary" href="/learn">Meet Gandr
                        <span aria-hidden="true">→</span>
                    </a>
                </div>
            </div>
        </section>
    );
}

fn LiveExample() {
    return (
        <section class="hero-workbench container" id="live-example">
            <div class="hero-copy">
                <h2>Signals and async, built into the language.</h2>
                <p class="hero-description">Write the state and its relationships. The compiler connects the graph.</p>
                <p class="section-intro">Goose supplies checked, scope-owned memory without manual allocation or a garbage collector. Gandr adds a reactive application model that compiles to native server code and browser Wasm.</p>
                <ul
                    class="project-goals"
                    aria-label="Project goals and capabilities"
                >
                    <li>Native on the server. WebAssembly in the browser.</li>
                    <li>Signals built into the language.</li>
                    <li>Independent async requests dispatched in parallel.</li>
                </ul>
                <div class="hero-actions">
                    <a
                        class="button button-primary"
                        href="/learn"
                    >Meet Gandr
                        <span aria-hidden="true">→</span>
                    </a>
                    <a
                        class="button button-secondary"
                        href="/samples/todo"
                    >Explore samples
                        <span aria-hidden="true">→</span>
                    </a>
                </div>
                <p class="hero-note">Built for people who make things.
                    <span>And the agents helping them.</span>
                </p>
                <p class="goal-status">Fast for the user. Fast for the agent.
                    Build-speed and runtime comparisons are goals we are validating.
                    We love
                    <a href="https://www.solidjs.com/">SolidJS</a> and
                    <a href="https://leptos.dev/">Leptos</a>; see our
                    <a
                        class="text-link"
                        href="/benchmarks"
                    >saved benchmarks →</a>.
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
                    <p class="eyebrow">THE CORE MODEL</p>
                    <h2>Signals, async and rendering.<span>Connected by the compiler.</span>
                    </h2>
                </div>
                <p class="section-intro">Start with ordinary values and components.
                    Add reactive dependencies, concurrent reads and the boundaries
                    that decide what becomes visible.</p>
            </div>
            <div class="principles">
                <article class="principle">
                    <span class="principle-number">01 / STATE</span>
                    <h3>Signals, memos and effects.</h3>
                    <p>Declare source values and derived signals. Read them by name.
                        Staged writes publish dependent values before DOM updates
                        and effects.</p>
                    <a
                        class="text-link"
                        href="/learn/concepts/reactivity"
                    >Learn reactivity →</a>
                    <a class="text-link" href="/reference/signal">Signal reference →</a>
                </article>
                <article class="principle">
                    <span class="principle-number">02 / ASYNC</span>
                    <h3>Dependencies drive the work.</h3>
                    <p>Independent async calls start without waiting for each other.
                        Loading, Errored and Reveal control readiness, recovery
                        and visibility while that work progresses.</p>
                    <a
                        class="text-link"
                        href="/learn/concepts/async-dispatch"
                    >How async requests start →</a>
                    <a
                        class="text-link"
                        href="/learn/concepts/boundaries"
                    >Understand boundaries →</a>
                </article>
                <article class="principle">
                    <span class="principle-number">03 / RENDERING</span>
                    <h3>HTML first. Wasm interaction.</h3>
                    <p>Render on the native server and resume completed state in
                        the browser. The streaming profile sends available HTML
                        before pending regions finish.</p>
                    <a
                        class="text-link"
                        href="/learn/building/rendering"
                    >Rendering and resumption →</a>
                    <a
                        class="text-link"
                        href="/learn/building/streaming"
                    >Streaming initial HTML →</a>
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
                    <p class="section-intro">Follow a real component from GSX to generated Goose,
                        native HTML and browser Wasm. Inspect the state and update
                        functions the compiler produces from the same source.</p>
                    <a
                        class="text-link"
                        href="/learn/building/compiler-output"
                    >Inspect the compiler output →</a>
                </div>
                <div
                    class="target-diagram"
                    aria-label="GSX is compiled by a Goose compiler to native binaries and WebAssembly"
                >
                    <div class="diagram-source">
                        <span
                            class="diagram-icon"
                            aria-hidden="true"
                        >g</span>
                        <div>
                            <strong>Your application</strong>
                            <code>.gsx + .goose</code>
                        </div>
                    </div>
                    <div
                        class="diagram-stem"
                        aria-hidden="true"
                    ></div>
                    <div class="diagram-compiler">
                        <span>THE GOOSE-WRITTEN COMPILER</span>
                        <span aria-hidden="true">↓</span>
                    </div>
                    <div
                        class="diagram-fork"
                        aria-hidden="true"
                    ></div>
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
                <p class="eyebrow">FEEDBACK WHILE YOU BUILD</p>
                <h2>Less ceremony.<span>Clearer feedback.</span>
                </h2>
            </div>
            <div class="agent-body">
                <p class="large-copy">Make the next change easier to understand.</p>
                <h3 id="design-assertions">Our design assertions</h3>
                <ul>
                    <li>A minimal vocabulary and one canonical way to do a task
                        leave more context for the application, without manual
                        lifetime annotations.</li>
                    <li>Static types and compiler checks help people and agents
                        catch mistakes while writing code.</li>
                    <li>Useful diagnostics point to the source, explain the rule
                        and show a supported fix.</li>
                </ul>
                <p>The development workflow brings together checking, formatting,
                    incremental builds and editor feedback.</p>
                <a
                    class="text-link"
                    href="/learn/building/development"
                >Application development →</a>
                <a class="text-link" href="/reference/editor">Editor and language-server support →</a>
            </div>
        </section>
    );
}

fn ExploreSite() {
    return (
        <section
            class="section container progress-section"
            id="explore"
        >
            <div class="section-heading">
                <div>
                    <p class="eyebrow">EXPLORE GANDR</p>
                    <h2>Find your next step.<span>From the first signal to an app.</span>
                    </h2>
                </div>
                <p class="section-intro">Follow a learning path, look up an API,
                    inspect a complete application or choose an optional package.</p>
            </div>
            <div class="progress-list">
                <a href="/learn">
                    <span class="progress-index">01</span>
                    <div>
                        <h3>Learn</h3>
                        <p>Goose foundations, reactive state, async boundaries,
                            routing and building applications.</p>
                    </div>
                    <span aria-hidden="true">→</span>
                </a>
                <a href="/reference">
                    <span class="progress-index">02</span>
                    <div>
                        <h3>Reference</h3>
                        <p>Find the syntax, component contracts and compiler
                            commands, with their current supported scope.</p>
                    </div>
                    <span aria-hidden="true">→</span>
                </a>
                <a href="/samples/todo">
                    <span class="progress-index">03</span>
                    <div>
                        <h3>Samples</h3>
                        <p>Browse complete Todo, filesystem-routing and dashboard
                            applications, with source files and running previews.</p>
                    </div>
                    <span aria-hidden="true">→</span>
                </a>
                <a href="/extensions">
                    <span class="progress-index">04</span>
                    <div>
                        <h3>Extensions</h3>
                        <p>Explore the current ORM, authentication, i18n, UI,
                            search and CLI prompt packages and their guides.</p>
                    </div>
                    <span aria-hidden="true">→</span>
                </a>
            </div>
            <p class="progress-note">Browse
                <a href="/features">implemented features</a>, compare
                <a href="/benchmarks">saved benchmark results</a>, or follow
                <a href="/roadmap">the roadmap</a> for planned work.
            </p>
        </section>
    );
}

fn Influences() {
    return (
        <section class="influences container">
            <p class="eyebrow">GOOD IDEAS HAVE GOOD ANCESTORS</p>
            <p class="source-intro">Goose provides the language and memory model.
                SolidJS 2, Leptos, Qwik and Par guide different parts of Gandr's
                reactive, rendering and concurrency design.</p>
            <div class="influence-links">
                <a href="https://aardappel.github.io/goose/">
                    <strong>Goose</strong>
                    <span>Native execution and memory model ↗</span>
                </a>
                <a href="https://docs.solidjs.com/">
                    <strong>SolidJS 2</strong>
                    <span>Signals and async reactivity ↗</span>
                </a>
                <a href="https://leptos.dev/">
                    <strong>Leptos</strong>
                    <span>Wasm and rendering guidance ↗</span>
                </a>
                <a href="https://qwik.dev/docs/concepts/resumable/">
                    <strong>Qwik</strong>
                    <span>Resumability inspiration ↗</span>
                </a>
                <a href="https://par.run/">
                    <strong>Par</strong>
                    <span>Scoped concurrency inspiration ↗</span>
                </a>
            </div>
        </section>
    );
}

fn GetStarted() {
    return (
        <section class="get-started container">
            <div>
                <p class="eyebrow">YOUR FIRST GANDR APP</p>
                <h2>Start with a working project.</h2>
                <p>Use the developer-preview SDK to create a starter,
                    check its source and run it locally.</p>
            </div>
            <a class="button button-ink" href="/learn/quick-start">Create your first app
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
                <a href="/learn">Learn</a>
                <a href="/reference">Reference</a>
                <a href="/samples">Samples</a>
                <a href="/extensions">Extensions</a>
                <a href="/tools">Developer tools</a>
                <a href="/features">Implemented features</a>
                <a href="/community">Community</a>
                <a href="/benchmarks">Benchmarks</a>
                <a href="/roadmap">Roadmap and burndown</a>
                <a href="/source">Source</a>
                <a href="/readme">Project README</a>
            </div>
        </footer>
    );
}

fn DocsSidebar() {
    return (
        <aside class="docs-sidebar">
            <div class="docs-sidebar-heading">
                <p class="eyebrow">DOCUMENTATION</p>
                <div
                    class="docs-sidebar-controls"
                    role="group"
                    aria-label="Documentation sections"
                >
                    <button
                        type="button"
                        class="docs-sidebar-toggle"
                        data-docs-expand-all
                        aria-label="Expand all documentation groups"
                        title="Expand all documentation groups"
                    >+</button>
                    <button
                        type="button"
                        class="docs-sidebar-toggle"
                        data-docs-collapse-all
                        aria-label="Collapse all documentation groups"
                        title="Collapse all documentation groups"
                    >−</button>
                </div>
            </div>
            <nav class="docs-learn-links" aria-label="Learn topics">
                <details class="docs-nav-group">
                    <summary>Getting Started</summary>
                    <div class="docs-nav-content">
                        <a href="/learn">Overview</a>
                        <a href="/learn/why-gandr">Why Gandr</a>
                        <a href="/learn/learning-path">Learning path</a>
                        <a href="/learn/by-example">Gandr by Example</a>
                        <a href="/learn/installation">Installation and SDK versions</a>
                        <a href="/learn/quick-start">Quick start</a>
                        <a href="/learn/first-component">Your first component</a>
                        <a href="/learn/project-structure">Project structure</a>
                        <a href="/learn/glossary">Glossary</a>
                    </div>
                </details>
                <details class="docs-nav-group">
                    <summary>Goose</summary>
                    <div class="docs-nav-content">
                        <a href="/learn/why-goose">Why Goose</a>
                        <a href="/learn/goose/features">Goose features</a>
                        <a href="/learn/goose">Getting started with Goose</a>
                        <a href="/learn/goose/values-and-types">Values and types</a>
                        <a href="/learn/goose/memory-and-arrays">Memory and arrays</a>
                        <a href="/learn/goose/control-flow-and-errors">Control flow and errors</a>
                        <a href="/learn/goose/generics-and-interop">Generics and interoperability</a>
                    </div>
                </details>
                <details class="docs-nav-group">
                    <summary>Concepts</summary>
                    <div class="docs-nav-content">
                        <details class="docs-nav-subgroup">
                            <summary>Reactive state</summary>
                            <div class="docs-nav-content">
                                <a href="/learn/concepts/reactivity">Reactivity</a>
                                <a href="/learn/concepts/context">Ancestor context</a>
                                <a href="/learn/concepts/text">Owned values and coherent updates</a>
                                <a href="/learn/concepts/collections">Collections and identity</a>
                                <a href="/learn/concepts/stores">Draft updates and stores</a>
                            </div>
                        </details>
                        <details class="docs-nav-subgroup">
                            <summary>Component composition</summary>
                            <div class="docs-nav-content">
                                <a href="/learn/concepts/components">Components and GSX</a>
                                <a href="/learn/concepts/control-flow">Control flow in GSX</a>
                                <a href="/learn/concepts/fragments">Fragment composition</a>
                                <a href="/learn/concepts/children">Children and slots</a>
                                <a href="/learn/concepts/visibility">Visibility and retained state</a>
                            </div>
                        </details>
                        <details class="docs-nav-subgroup">
                            <summary>Async execution</summary>
                            <div class="docs-nav-content">
                                <a href="/learn/concepts/async-dispatch">How async requests start</a>
                                <a href="/learn/concepts/async">Async dependencies</a>
                                <a href="/learn/concepts/conditional-dependencies">Selected dependencies</a>
                                <a href="/learn/concepts/ownership">Async component lifecycle</a>
                                <a href="/learn/concepts/conditional-children">Conditional async children</a>
                            </div>
                        </details>
                        <details class="docs-nav-subgroup">
                            <summary>Loading, errors and reveal</summary>
                            <div class="docs-nav-content">
                                <a href="/learn/concepts/boundaries">Boundaries</a>
                                <a href="/learn/concepts/loading">First readiness and refresh</a>
                                <a href="/learn/concepts/errored">Typed failure recovery</a>
                                <a href="/learn/concepts/nested-errored">Nested error recovery</a>
                                <a href="/learn/concepts/reveal">Reveal ordering</a>
                                <a href="/learn/concepts/nested-reveal">Nested Reveal groups</a>
                                <a href="/learn/concepts/boundary-composition">Composing async boundaries</a>
                            </div>
                        </details>
                    </div>
                </details>
                <details class="docs-nav-group">
                    <summary>Building Apps</summary>
                    <div class="docs-nav-content">
                        <details class="docs-nav-subgroup">
                            <summary>Project structure and modules</summary>
                            <div class="docs-nav-content">
                                <a href="/learn/building/compiler-output">From GSX to Goose</a>
                                <a href="/learn/building/configuration">Application configuration</a>
                                <a href="/learn/building/modules">Shared modules and helpers</a>
                                <a href="/learn/building/shared-helpers">Transitive Goose helpers</a>
                                <a href="/learn/building/todo">Todo application</a>
                            </div>
                        </details>
                        <details class="docs-nav-subgroup">
                            <summary>Router</summary>
                            <div class="docs-nav-content">
                                <a href="/learn/routing">Routing overview</a>
                                <a href="/learn/routing/setup">Setup</a>
                                <a href="/learn/routing/configuration">Code and filesystem configuration</a>
                                <a href="/learn/routing/route-definitions">Filesystem Routing</a>
                                <a href="/learn/building/layouts">Nested routes and layouts</a>
                                <a href="/learn/routing/navigation">Navigation and URL state</a>
                                <a href="/learn/building/url-query">Typed URL query values</a>
                                <a href="/learn/routing/data">Data loading and mutations</a>
                            </div>
                        </details>
                        <details class="docs-nav-subgroup">
                            <summary>Forms and events</summary>
                            <div class="docs-nav-content">
                                <a href="/learn/building/checkboxes">Checkboxes and typed events</a>
                                <a href="/learn/building/forms">Forms and submission</a>
                                <a href="/learn/concepts/async-checkbox">Checkbox-driven async reads</a>
                                <a href="/learn/concepts/async-choice">Select and radio async choices</a>
                                <a href="/learn/concepts/keyed-checkbox">Checkboxes in keyed rows</a>
                            </div>
                        </details>
                        <details class="docs-nav-subgroup">
                            <summary>Server calls and rendering</summary>
                            <div class="docs-nav-content">
                                <a href="/learn/building/server-functions">Server functions</a>
                                <a href="/learn/building/server-actions">Server actions</a>
                                <a href="/learn/building/full-stack-boundaries">Full-stack async UI</a>
                                <a href="/learn/building/rendering">Rendering and resumption</a>
                                <a href="/learn/building/streaming">Streaming initial HTML</a>
                            </div>
                        </details>
                        <details class="docs-nav-subgroup">
                            <summary>Styling and metadata</summary>
                            <div class="docs-nav-content">
                                <a href="/learn/building/styling">Styling and assets</a>
                                <a href="/learn/building/conditional-classes">Conditional classes</a>
                                <a href="/learn/building/metadata">Head and metadata</a>
                            </div>
                        </details>
                        <details class="docs-nav-subgroup">
                            <summary>Development and testing</summary>
                            <div class="docs-nav-content">
                                <a href="/learn/building/development">Development workflow</a>
                                <a href="/learn/building/testing">Testing and examples</a>
                            </div>
                        </details>
                    </div>
                </details>
                <details class="docs-nav-group">
                    <summary>Contributing</summary>
                    <div class="docs-nav-content">
                        <a href="/learn/contributing/development">Building Gandr and the website</a>
                        <a href="/learn/contributing/documentation">Writing documentation</a>
                    </div>
                </details>
                <details class="docs-nav-group">
                    <summary>First-party extensions</summary>
                    <div class="docs-nav-content">
                        <a href="/extensions">Extensions overview</a>
                        <a href="/extensions/auth/guide">Authentication</a>
                        <a href="/extensions/database">Database</a>
                        <a href="/extensions/i18n/guide">Internationalization</a>
                        <a href="/extensions/ui/guide">UI components</a>
                        <a href="/extensions/search/guide">Static search</a>
                        <a href="/extensions/prompts/guide">CLI prompts</a>
                    </div>
                </details>
                <details class="docs-nav-group">
                    <summary>Further Reading</summary>
                    <div class="docs-nav-content">
                        <a href="/tools">Developer tools</a>
                        <a href="/learn/leptos">Gandr and Leptos</a>
                        <a href="/learn/examples">Code and live examples</a>
                    </div>
                </details>
                <DocsExampleLinks />
            </nav>
            <nav
                class="docs-reference-links"
                aria-label="Reference topics"
            >
                <details class="docs-nav-group">
                    <summary>Language</summary>
                    <div class="docs-nav-content">
                        <a href="/reference">Reference overview</a>
                        <a href="/reference/bindings">let / var</a>
                        <a href="/reference/async">async / await</a>
                        <a href="/reference/text">Text and inputs</a>
                    </div>
                </details>
                <details class="docs-nav-group">
                    <summary>Reactive Operations</summary>
                    <div class="docs-nav-content">
                        <a href="/reference/signal">signal</a>
                        <a href="/reference/effect">effect</a>
                        <a href="/reference/untrack">untrack</a>
                        <a href="/reference/flush">flush</a>
                        <a href="/reference/latest">latest</a>
                        <a href="/reference/update">update</a>
                    </div>
                </details>
                <details class="docs-nav-group">
                    <summary>Components</summary>
                    <div class="docs-nav-content">
                        <details class="docs-nav-subgroup">
                            <summary>Composition</summary>
                            <div class="docs-nav-content">
                                <a href="/reference/components">Components and props</a>
                                <a href="/reference/fragments">Fragments</a>
                                <a href="/reference/children">Children</a>
                                <a href="/reference/context">Context</a>
                                <a href="/reference/refs">DOM refs</a>
                                <a href="/reference/callbacks">Component callbacks</a>
                            </div>
                        </details>
                        <details class="docs-nav-subgroup">
                            <summary>Control flow</summary>
                            <div class="docs-nav-content">
                                <a href="/reference/show">Show</a>
                                <a href="/reference/for">For</a>
                            </div>
                        </details>
                        <details class="docs-nav-subgroup">
                            <summary>Async boundaries</summary>
                            <div class="docs-nav-content">
                                <a href="/reference/ownership">Static async ownership</a>
                                <a href="/reference/loading">Loading</a>
                                <a href="/reference/errored">Errored</a>
                                <a href="/reference/reveal">Reveal</a>
                            </div>
                        </details>
                    </div>
                </details>
                <details class="docs-nav-group">
                    <summary>DOM and forms</summary>
                    <div class="docs-nav-content">
                        <a href="/reference/forms">Forms</a>
                        <a href="/reference/attributes">ARIA, data and visibility</a>
                        <a href="/reference/class">class</a>
                        <a href="/reference/head">Title / Meta</a>
                    </div>
                </details>
                <details class="docs-nav-group">
                    <summary>Server APIs</summary>
                    <div class="docs-nav-content">
                        <a href="/reference/request-context">RequestContext</a>
                        <a href="/reference/actions">Server actions</a>
                        <a href="/reference/resources">Resource contracts</a>
                        <a href="/reference/server-boundaries">Server-function boundaries</a>
                    </div>
                </details>
                <details class="docs-nav-group">
                    <summary>Routing and Tooling</summary>
                    <div class="docs-nav-content">
                        <a href="/reference/routing">Route files</a>
                        <a href="/reference/markdown">Markdown templates</a>
                        <a href="/reference/compiler">Compiler commands</a>
                        <a href="/reference/editor">Editor and language server</a>
                    </div>
                </details>
                <details class="docs-nav-group">
                    <summary>Contributing</summary>
                    <div class="docs-nav-content">
                        <a href="/learn/contributing/development">Building Gandr and the website</a>
                        <a href="/learn/contributing/documentation">Writing documentation</a>
                    </div>
                </details>
                <details class="docs-nav-group">
                    <summary>First-party extensions</summary>
                    <div class="docs-nav-content">
                        <a href="/extensions">Extensions overview</a>
                        <a href="/extensions/auth/guide">Authentication</a>
                        <a href="/extensions/database">Database</a>
                        <a href="/extensions/i18n/guide">Internationalization</a>
                        <a href="/extensions/ui/guide">UI components</a>
                        <a href="/extensions/search/guide">Static search</a>
                        <a href="/extensions/prompts/guide">CLI prompts</a>
                    </div>
                </details>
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
                <p>Goose’s checked
                    <code>return ... from ...</code> mechanism lets a deeply nested parser return an error to its designated caller while intermediate functions keep ordinary signatures. Gandr documentation references this foundation but does not redefine the Goose construct.</p>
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
                    <h2>Goose underneath.<span>Reactivity across the stack.</span>
                    </h2>
                </div>
                <p class="section-intro">A concise language foundation with
                    first-class signals, components and typed async server calls.</p>
            </div>
            <p>Goose supplies native compilation and a checked memory model without
                lifetime annotations or a garbage collector. Gandr adds reactive
                application authoring for the server and browser.</p>
            <div class="section-links">
                <a class="text-link" href="/learn/why-gandr">Why Gandr →</a>
                <a class="text-link" href="/learn/why-goose">Why Goose →</a>
            </div>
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
                    <a href="/extensions/database/async-tasks">Async database tasks</a>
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
