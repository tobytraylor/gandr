fn Page() {
    return (
        <div class="site">
            <Title>Async language direction / Roadmap</Title>
            <Meta
                name="description"
                content="Preserved design sketch for future async GSX lowering."
            />
            <SiteNav />
            <main id="content" class="container benchmark-page">
                <article class="docs-content">
                    <p class="eyebrow"><a
                            href="/roadmap"
                        >ROADMAP</a> / DESIGN SKETCH</p>
                    <h1>Async language direction</h1>
                    <p
                        class="docs-lead"
                    >This page preserves an exploratory syntax sketch. It is not an implemented Gandr feature or a runnable preview.</p>
                    <pre class="source-code">
                        <DocAsyncSource />
                    </pre>
                    <p>This unrestricted authoring sketch is exploratory. Bounded concurrent requests and generated continuations already work in the documented compiler profiles. The implemented async profiles and their limits are listed
                        in the
                        <a href="/features">feature overview</a>.</p>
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
