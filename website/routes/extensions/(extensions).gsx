fn Page() {
    return (
        <div class="site">
            <Title>Extensions / Gandr</Title>
            <Meta
                name="description"
                content="Optional Gandr packages with their own introduction, documentation and examples."
            />
            <SiteNav />
            <main id="content" class="container benchmark-page">
                <p
                    class="eyebrow"
                >OPTIONAL / REPLACEABLE / SOURCE</p>
                <h1>Extensions</h1>
                <p
                    class="docs-lead"
                >Optional packages, separate from the core platform. Each has its own introduction, documentation and examples. Choose a first-party extension, another library, or your own implementation.</p>
                <div class="extension-cards">
                    <a
                        class="extension-card"
                        href="/extensions/database"
                    >
                        <h2>Typed ORM</h2>
                        <p
                            class="extension-status"
                        >Experimental native proof</p>
                        <p>Schema-checked SQLite queries and owned async reads through the native server. This is a bounded ORM foundation, not a complete ORM yet.</p>
                        <span>Explore ORM →</span>
                    </a>
                    <a
                        class="extension-card"
                        href="/extensions/i18n"
                    >
                        <h2>Internationalization</h2>
                        <p
                            class="extension-status"
                        >Experimental package</p>
                        <p>Typed message functions, interpolation, plural and select examples shared by native and Wasm.</p>
                        <span>Explore Internationalization →</span>
                    </a>
                    <a
                        class="extension-card"
                        href="/extensions/auth"
                    >
                        <h2>Authentication</h2>
                        <p
                            class="extension-status"
                        >Experimental native package</p>
                        <p>Native sessions, password verification and a working authenticated application.</p>
                        <span>Explore Authentication →</span>
                    </a>
                    <a class="extension-card" href="/extensions/ui">
                        <h2>UI components</h2>
                        <p
                            class="extension-status"
                        >Experimental primitives</p>
                        <p>Native buttons, switches, labeled text input, progress and accordion disclosure. Typed callbacks and package-owned CSS; no React dependency.</p>
                        <span>Explore UI package →</span>
                    </a>
                    <a
                        class="extension-card"
                        href="/extensions/search"
                    >
                        <h2>Documentation search</h2>
                        <p
                            class="extension-status"
                        >Experimental index library</p>
                        <p>Goose-built static token postings and the same bounded query library on native and Wasm. The website search box is separate.</p>
                        <span>Explore static search →</span>
                    </a>
                    <a
                        class="extension-card"
                        href="/extensions/prompts"
                    >
                        <h2>CLI prompts</h2>
                        <p
                            class="extension-status"
                        >Experimental native package</p>
                        <p>Inline text, confirmation and single-select questions with typed outcomes and deterministic fixtures.</p>
                        <span>Explore CLI prompts →</span>
                    </a>
                </div>
                <p>Each package documents its current source, checks and supported scope. These packages are optional and replaceable; applications may use them, another library, or their own implementation.</p>
                <p>
                    <a href="/tools">Core developer tools →</a>
                </p>
                <p>
                    <a href="/roadmap">Release roadmap →</a>
                </p>
            </main>
            <SiteFooter />
        </div>
    );
}
