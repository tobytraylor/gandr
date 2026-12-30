fn Page() {
    return (
        <div class="site">
            <Title>Features / Gandr</Title>
            <Meta
                name="description"
                content="A concise guide to Gandr language, reactivity, async, full-stack and tooling features."
            />
            <SiteNav />
            <main id="content" class="container features-page">
                <p class="eyebrow">WHAT WORKS TODAY</p>
                <h1>Features</h1>
                <p class="docs-lead">A signal-native language, native server code and browser Wasm. Explore the implemented capabilities below, with links to available guides, reference pages and examples. Each entry describes its supported profile; broader combinations remain on the roadmap.</p>
                <p>Optional packages are listed separately at the end. Choose first-party extensions, another library or your own implementation.</p>
                <p>
                    <a href="/roadmap">Release roadmap →</a>
                </p>
                <nav
                    class="core-comparison-jumps"
                    aria-label="Feature sections"
                >
                    <a href="#core-status">Works now and pending</a>
                    <a href="#implemented-features">All implemented features</a>
                </nav>
                <CoreFeatureComparison />
                <h2 id="implemented-features">All implemented features</h2>
                <FeatureListing />
            </main>
            <SiteFooter />
        </div>
    );
}
