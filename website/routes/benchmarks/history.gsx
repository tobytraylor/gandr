fn Page() {
    return (
        <div class="site">
            <Title>Benchmark history / Gandr</Title>
            <Meta
                name="description"
                content="Reproducible local js-framework-benchmark results, methodology and raw samples for Gandr."
            />
            <SiteNav />
            <main id="content" class="container benchmark-page">
                <p class="eyebrow">MEASURED IN THE OPEN</p>
                <h1>Benchmarks, with receipts.</h1>
                <p
                    class="docs-lead"
                >The standard keyed table workload, compiled from GSX to Goose
                    to WebAssembly. Every run keeps its samples, source hashes and environment.</p>
                <p>Our comparison group includes Solid, Leptos, React, Vue and Svelte.
                    Reference entries are locally built adapters of the upstream examples, with
                    versions pinned for each run. Earlier vanilla-JavaScript harness trials
                    remain archived with their raw data.</p>
                <a
                    class="text-link"
                    href="/benchmarks"
                >Open the benchmark comparison →</a>
                <p>Website builds verify the published raw statistics and summaries against
                    the original run manifests. Full recordings, traces and execution artifacts
                    are retained separately; rebuilding this page does not replay those runs
                    or revalidate the complete archives.</p>
                <section class="benchmark-method">
                    <h2>What these numbers mean</h2>
                    <p>These are exploratory local measurements on a shared development machine.
                        They are separate from the upstream project’s official results. Compare
                        implementations within the same run; browser mode, CPU throttling,
                        repetition count and build settings affect the result.</p>
                    <p>We use the pinned upstream driver, correctness checks, warmups and browser
                        trace measurements. Times below are the driver’s total durations in
                        milliseconds; lower is faster. Raw downloads also include script and paint
                        samples. Standard deviations describe sample spread, not confidence bounds.</p>
                    <p>The first integration covers all nine CPU cases. Memory and startup suites
                        are not measured here. This table test does not measure server performance,
                        streaming, hydration or how reliably an LLM authors an application.</p>
                    <p>The Gandr entry uses an experimental client collection profile with one
                        reusable row template, a 20,000-row admission limit and UTF-8 labels bounded
                        to 256 bytes. It does not exercise server-state resumption.</p>
                    <a
                        class="text-link"
                        href="https://github.com/krausest/js-framework-benchmark"
                    >Upstream suite and methodology ↗</a>
                </section>
                <h2 id="history">Run history</h2>
                <p>Tables scroll horizontally on smaller screens. Full build identifiers and
                    standard case IDs are retained in the linked raw data. The archive is
                    emitted as separately routed static pages of at most eight runs so each
                    response stays bounded as more runs accumulate; every run remains represented.</p>
                <BenchmarkResults />
                <section class="benchmark-method">
                    <h2>Run it yourself</h2>
                    <pre class="docs-code">
                        <code>{
                            "cd /path/to/js-framework-benchmark-fork\nexport GANDR_ROOT=/path/to/gandr\npython3 gandr/scripts/setup.py\npython3 gandr/scripts/run.py --mode smoke"
                        }
                        </code>
                    </pre>
                    <p>Runs are on demand. The normal correctness suite does not start lengthy
                        performance measurements. A failed or partial run remains in history and
                        does not become a successful comparison.</p>
                </section>
            </main>
            <SiteFooter />
        </div>
    );
}
