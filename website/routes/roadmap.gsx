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
                <nav
                    class="release-jumps"
                    aria-label="Release phases"
                >
                    <a href="#core">0.1 Core Language</a>
                    <a
                        href="#framework"
                    >0.2 Framework and Workflow</a>
                    <a href="#extensions">0.3 Extensions</a>
                    <a href="#performance">0.4 Benchmarks</a>
                    <a href="#one">1.0 Stabilizing</a>
                    <a href="#proposals">Proposals</a>
                    <a href="#later">Later / research</a>
                </nav>
                <div id="burndown">
                    <ReleaseRoadmap />
                </div>
                <p class="roadmap-links">
                    <a
                        href="/roadmap/details"
                    >Pending work and release criteria</a>
                    <a href="/features">Features</a>
                </p>
            </main>
            <SiteFooter />
        </div>
    );
}
