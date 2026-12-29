fn Page() {
    return (
        <div class="site">
            <Title>Benchmarks / Gandr</Title>
            <Meta
                name="description"
                content="Same-machine measurements for Gandr and nine browser frameworks, with raw samples and recorded build provenance."
            />
            <SiteNav />
            <main
                id="content"
                class="container benchmark-page benchmark-layout"
            >
                <article class="docs-content">
                    <p class="eyebrow">OPEN BENCHMARKS</p>
                    <h1>Benchmarks</h1>
                    <p class="docs-lead">Gandr, Solid, Leptos, React, Vue, Svelte, Vanilla JS, Vue Vapor, Dioxus and Marko. The same workload,
                        browser and machine, with every measurement kept for review.</p>
                    <p class="benchmark-repositories">Source and reproduction:
                        <a href="https://github.com/tobytraylor/gandr-js-framework-benchmark">Browser benchmark repository</a>
                        <span> · </span>
                        <a href="https://github.com/tobytraylor/gandr-framework-benchmarks">Server-side rendering benchmark repository</a>.
                    </p>
                    <PerformanceResults />
                    <section id="wasm-size" class="benchmark-method">
                        <h2>Wasm delivery size</h2>
                        <p>The same table workload, using saved Gandr and Leptos build artifacts.
                            Gandr has
                            <strong>55% smaller gzipped Wasm</strong> and a
                            <strong>46% smaller combined Wasm and JavaScript payload</strong> in these builds.</p>
                        <div class="benchmark-table-scroll">
                            <table class="benchmark-table wasm-size-matrix">
                                <caption>Application payload sizes in KiB (1,024 bytes).</caption>
                                <thead>
                                    <tr>
                                        <th>Payload</th>
                                        <th>Gandr prototype</th>
                                        <th>Leptos 0.8.23</th>
                                    </tr>
                                </thead>
                                <tbody>
                                    <tr>
                                        <th>Wasm, uncompressed</th>
                                        <td>113.6</td>
                                        <td>198.9</td>
                                    </tr>
                                    <tr>
                                        <th>Wasm, gzip</th>
                                        <td>31.9</td>
                                        <td>70.9</td>
                                    </tr>
                                    <tr>
                                        <th>Supporting JavaScript, gzip</th>
                                        <td>8.6</td>
                                        <td>4.7</td>
                                    </tr>
                                    <tr>
                                        <th>Wasm + JavaScript, uncompressed</th>
                                        <td>140.3</td>
                                        <td>213.3</td>
                                    </tr>
                                    <tr>
                                        <th>Wasm + JavaScript, gzip</th>
                                        <td>40.5</td>
                                        <td>75.6</td>
                                    </tr>
                                </tbody>
                            </table>
                        </div>
                        <p>Gzip sizes are calculated consistently at level 9 from the saved files;
                            they are not observed network transfers. JavaScript includes the bridge,
                            runtime helpers and statically imported application modules. HTML, shared
                            benchmark CSS/fonts, HTTP headers and cache effects are excluded.</p>
                        <p>The Gandr artifact is from build 20261209T214100Z-e8e5f2d2; the Leptos
                            artifact is from build 20261209T090313Z-4d338aa2. Leptos uses its recorded
                            release, LTO and wasm-opt O4 build. These are application results;
                            Gandr currently supports a narrower experimental client feature set.</p>
                        <p>
                            <a href="/benchmarks/data/20261209T214100Z-e8e5f2d2/manifest.json">Gandr build manifest</a>
                            <span> · </span>
                            <a href="/benchmarks/data/20261209T090313Z-4d338aa2/manifest.json">Leptos build manifest</a>
                        </p>
                    </section>
                    <section
                        id="optimizations"
                        class="benchmark-method"
                    >
                        <h2>What we've done</h2>
                        <p>These mechanisms are implemented in the client collection renderer.
                            The timing matrix above uses one complete ten-framework run.
                            Earlier optimization experiments retain their separate evidence.</p>
                        <CompletedOptimizations />
                        <h3>Compiler, build and native foundations</h3>
                        <p>These are completed mechanisms and correctness improvements. A speedup is claimed only where the linked evidence records a measurement.</p>
                        <CompletedBenchmarkHistory />
                        <div id="latest-optimizations">
                            <DirtyRowResults />
                        </div>
                        <p>
                            <a href="/learn/leptos">Gandr versus Leptos: implementation benefits and tradeoffs →</a>
                        </p>
                    </section>
                    <section
                        id="planned-optimizations"
                        class="benchmark-method"
                    >
                        <h2>What we're going to do</h2>
                        <p>These pending backlog items cover benchmark coverage, build speed and
                            future optimization investigations. They are plans, not measured gains;
                            open an item for its proposal, examples and completion checks.</p>
                        <BenchmarkPlannedWork />
                        <p>See the full
                            <a
                                class="text-link"
                                href="/roadmap#performance"
                            >benchmarks and optimization milestone</a>.
                            Iteration runs compare Gandr builds only; a full reference-framework refresh
                            uses the complete run above.</p>
                    </section>
                    <section class="benchmark-method">
                        <h2>How we measure</h2>
                        <p>We build production versions of the keyed entries and run the pinned
                            js-framework-benchmark driver. Every implementation passes its keyed
                            correctness checks before timing. Standard warmups and per-case CPU
                            throttling are retained; each sample gets a fresh browser.</p>
                        <p>Vue Vapor is a prerelease (3.6.0-rc.5). Dioxus 0.7.2 uses the pinned
                            upstream committed Wasm build, rather than a local rebuild. The manifest
                            records each entry’s source, build and artifact provenance.</p>
                        <p>These are exploratory headless measurements on a shared development
                            machine. Background activity and run-to-run variation limit precision.
                            They are separate from upstream official scores.</p>
                        <p>This comparison covers client table operations. It does not measure
                            server performance, hydration, memory use or startup. The Gandr client
                            profile currently has a 20,000-row admission limit and 256-byte UTF-8
                            labels, with no server-state resumption in this profile.</p>
                        <a
                            class="text-link"
                            href="/benchmarks/history"
                        >Run history, methodology and reproduction commands →</a>
                    </section>
                </article>
                <DocsOnThisPage />
            </main>
            <SiteFooter />
        </div>
    );
}
