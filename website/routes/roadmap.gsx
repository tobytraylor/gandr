fn Page() {
    return (
        <div class="site">
            <Title>Roadmap / Gandr</Title>
            <Meta
                name="description"
                content="Pending Gandr features grouped by release phase, with backlog IDs and short descriptions."
            />
            <SiteNav />
            <main
                id="content"
                class="container release-page roadmap-page"
            >
                <h1>Roadmap</h1>
                <p>
                    Partial items describe what already works and the remaining release scope.
                    Follow an item for its contracts, examples and completion checks.
                </p>
                <p>
                    Verified December 23:
                    <a href="/roadmap/B004">action and server continuations</a>,
                    <a href="/roadmap/B005">literal Loading fallback props</a>,
                    <a href="/roadmap/B006">conditional dependency fixes</a> and
                    <a href="/roadmap/B007">nested task ownership</a>.
                    These bounded increments are complete; their broader roadmap items remain partial.
                </p>
                <nav
                    class="release-jumps"
                    aria-label="Roadmap navigation"
                >
                    <a href="#core">0.1 Core Language</a>
                    <a href="#framework">0.2 Framework and Workflow</a>
                    <a href="#extensions">0.3 Extensions</a>
                    <a href="#performance">0.4 Benchmarks</a>
                    <a href="#one">1.0 Stabilizing</a>
                    <a href="#proposals">Proposals</a>
                    <a href="#later">Later / research</a>
                    <a href="#upstream-contributions">Upstream contributions</a>
                </nav>
                <div id="burndown">
                    <ReleaseRoadmap />
                </div>
                <section
                    id="upstream-contributions"
                    class="release-section"
                    aria-labelledby="upstream-heading"
                >
                    <h2 id="upstream-heading">Upstream contributions</h2>
                    <p>Fixes and pull requests for projects Gandr builds on.</p>
                    <article
                        class="upstream-contribution"
                        data-upstream-project="goose-to-wasm"
                        data-upstream-status="pre-pr"
                    >
                        <div class="roadmap-item-meta">
                            <a href="https://github.com/mewhhaha/goose-to-wasm">Goose-to-Wasm</a>
                            <span>Pre PR</span>
                        </div>
                        <h3>Remove unused constant data from WebAssembly</h3>
                        <p>
                            Avoid including unused standard-library numeric tables in
                            compiled WebAssembly while preserving tables the program uses.
                            The fix and regression checks are prepared locally; a pull
                            request has not been opened yet.
                        </p>
                        <a href="/roadmap/B343">Contribution background</a>
                    </article>
                </section>
                <p class="roadmap-links">
                    <a href="/features">Features</a>
                </p>
            </main>
            <SiteFooter />
        </div>
    );
}
