fn Page() {
    return (
        <div class="site">
            <Title>Developer tools / Gandr</Title>
            <Meta
                name="description"
                content="Gandr compiler, formatting, binding and editor tools."
            />
            <SiteNav />
            <main id="content" class="container benchmark-page">
                <p class="eyebrow">CORE DEVELOPMENT WORKFLOW</p>
                <h1>Developer tools</h1>
                <p
                    class="docs-lead"
                >Formatting, browser binding generation and editor support for the core platform.</p>
                <section class="benchmark-method">
                    <h2>Available developer tools</h2>
                    <h3>GSX formatter</h3>
                    <p>The Goose-written formatter powers readable source and editor formatting. It preserves source tokens and checks output stability.</p>
                    <p>
                        <a
                            href="/examples/formatting"
                        >Formatter source and usage →</a>
                    </p>
                    <h3>Browser binding generator</h3>
                    <p>Generate matched Goose and JavaScript browser bindings from selected WebIDL definitions. Coverage is deliberately limited; unsupported selections are diagnosed.</p>
                    <p><a
                            href="/reference/bindings"
                        >Binding reference →</a> ·
                        <a
                            href="/examples/bindings"
                        >Source example →</a>
                    </p>
                    <h3>VS Code integration</h3>
                    <p>GSX and Goose highlighting plus a formatter adapter. This is lexical highlighting, not a language server.</p>
                    <p>
                        <a
                            href="/learn/building/development#editor-support"
                        >Editor setup and download →</a>
                    </p>
                </section>
                <p>Looking for optional authentication, database, internationalization, UI or search libraries?
                    <a href="/extensions">Browse extensions →</a>
                </p>
            </main>
            <SiteFooter />
        </div>
    );
}
