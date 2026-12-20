fn Page() {
    return (
        <div class="site">
            <Title>Optimization roadmap / Gandr</Title>
            <Meta
                name="description"
                content="Implemented Gandr rendering optimizations and measured dirty-row refresh results."
            />
            <SiteNav />
            <main id="content" class="container benchmark-page">
                <p
                    class="eyebrow"
                >IMPLEMENTATION / EVIDENCE / NEXT STEPS</p>
                <h1>Optimization roadmap</h1>
                <p
                    class="docs-lead"
                >Make ordinary applications faster while preserving concise Goose code,
                    keyed identity and coherent publication.</p>
                <p><a
                        href="/benchmarks"
                    >Benchmark measurements →</a> ·
                    <a
                        href="/learn/leptos"
                    >Gandr and Leptos tradeoffs →</a>
                </p>
                <section id="implemented" class="benchmark-method">
                    <h2>Implemented</h2>
                    <CompletedOptimizations />
                    <p>Batching and templates account for much of the earlier creation improvement.
                        Key routing improved selection. The latest completed bookkeeping comparison
                        reduced update script time from 3.9 to 3.5 ms, and swap script time from
                        3.2 to 1.7 ms; swap total time remained slightly higher.</p>
                    <p>Structural benefits do not establish separate timing wins for every mechanism.
                        Read the
                        <a
                            href="/benchmarks"
                        >immutable runs and methodology</a> alongside
                        the
                        <a
                            href="/benchmarks"
                        >complete comparison matrix</a>.</p>
                </section>
                <section id="current" class="benchmark-method">
                    <h2>Latest measured change</h2>
                    <DirtyRowResults />
                </section>
                <p>Planned investigations are tracked on the
                    <a href="/roadmap/optimizations">roadmap</a>; this page reports implemented
                    optimizations and measured evidence only.</p>
            </main>
            <SiteFooter />
        </div>
    );
}
