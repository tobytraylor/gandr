fn Page() {
    return (
        <div class="site">
            <Title>Static search plan / Roadmap</Title>
            <Meta
                name="description"
                content="The preserved design plan for build-time documentation search."
            />
            <SiteNav />
            <main id="content" class="container benchmark-page">
                <article class="docs-content">
                    <p class="eyebrow"><a
                            href="/roadmap"
                        >ROADMAP</a> / SEARCH PACKAGE</p>
                    <h1>Static search</h1>
                    <p
                        class="docs-lead"
                    >Build a text index once, then search static documentation files in the browser.</p>
                    <section class="benchmark-method">
                        <h2>Status</h2>
                        <p>
                            <strong>Index/query foundation implemented · website integration pending</strong>
                        </p>
                        <p>The optional Goose package builds static token postings and queries the same bytes on native and Wasm. See the current
                            <a
                                href="/extensions/search"
                            >package guide</a>. The site does not yet have a search field or public package installation command.</p>
                    </section>
                    <section class="benchmark-method">
                        <h2>Preserved scope</h2>
                        <p>The next integration step is an on-demand website search interface loading the generated static index, using the existing query library. Preserve public content provenance, heading links and native/Wasm query agreement. Broader incremental builds, multilingual normalization and ranking remain follow-ups.</p>
                        <p>A future runtime indexer may reuse the library; that is separate from the first build-time integration.</p>
                    </section>
                    <p>
                        <a
                            href="/roadmap"
                        >Return to the release roadmap →</a>
                    </p>
                </article>
            </main>
            <SiteFooter />
        </div>
    );
}
