fn Page() {
    return (
        <div class="site">
            <Title>Optimization plan / Roadmap</Title>
            <Meta
                name="description"
                content="Planned Gandr performance investigations preserved alongside measured results."
            />
            <SiteNav />
            <main id="content" class="container benchmark-page">
                <p class="eyebrow"><a href="/roadmap">ROADMAP</a> / PERFORMANCE</p>
                <h1>Optimization plan</h1>
                <p
                    class="docs-lead"
                >These are investigations, not claims of completed behavior or promised gains.</p>
                <section class="benchmark-method">
                    <h2>Planned investigations</h2>
                    <PlannedOptimizations />
                    <p>Each investigation needs independent evidence before adoption. Broader stores,
                        nested lists, resumable runtime-sized rows and async GSX integration are
                        framework work beyond this optimization list.</p>
                </section>
                <p><a
                        href="/optimizations"
                    >Implemented optimization evidence →</a> ·
                    <a
                        href="/benchmarks"
                    >Benchmark measurements →</a> ·
                    <a
                        href="/roadmap"
                    >Return to the release roadmap →</a>
                </p>
            </main>
            <SiteFooter />
        </div>
    );
}
