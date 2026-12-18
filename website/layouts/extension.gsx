// Static Markdown template. Metadata is validated and substituted during build.
struct ExtensionDocumentationMeta {
    title: string,
    description: string,
    eyebrow: string,
}

fn Layout(children: Children, page: ExtensionDocumentationMeta) {
    return (
        <div class="site">
            <Title>{page.title}</Title>
            <Meta name="description" content={page.description} />
            <SiteNav />
            <main id="content" class="container docs-layout">
                <ExtensionsSidebar />
                <article class="docs-content">
                    <p class="eyebrow">{page.eyebrow}</p>
                    {children}
                </article>
                <DocsOnThisPage />
            </main>
            <SiteFooter />
        </div>
    );
}
