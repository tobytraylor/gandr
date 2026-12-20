fn Page() {
    return (
        <div class="site">
            <Title>Gandr UI plan / Roadmap</Title>
            <Meta
                name="description"
                content="The preserved design plan for a first-party Gandr UI package."
            />
            <SiteNav />
            <main id="content" class="container benchmark-page">
                <article class="docs-content">
                    <p class="eyebrow"><a
                            href="/roadmap"
                        >ROADMAP</a> / UI PACKAGE</p>
                    <h1>Gandr UI</h1>
                    <p
                        class="docs-lead"
                    >The optional component package has its first native primitives; broader component and behavior work remains.</p>
                    <section class="benchmark-method">
                        <h2>Status</h2>
                        <p>
                            <strong>First primitives implemented · package at extensions/ui/</strong>
                        </p>
                        <p>Button, IconButton, ToggleButton, Switch, Checkbox, TextField, Progress and Accordion have a source-backed preview and focused native/browser checks. See the current package at
                            <a href="/extensions/ui">Gandr UI</a>. This is not a complete headless component suite.</p>
                    </section>
                    <section class="benchmark-method">
                        <h2>Preserved scope</h2>
                        <p>The package would own component source, interaction behavior, styles, tests, examples and documentation. Button, IconButton and native Accordion are implemented. Tabs, Tooltip, Dialog and richer focus/dismissal behavior remain planned.</p>
                        <p>Ordinary CSS, semantic classes, shared theme tokens and selected Lucide SVGs follow Gandr's styling direction. shadcn/ui, Radix and Base UI remain behavior and authoring references, not dependencies.</p>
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
