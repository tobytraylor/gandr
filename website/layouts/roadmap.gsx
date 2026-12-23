// Typed layout for generated pending roadmap item pages.
struct RoadmapMeta {
    title: string,
    description: string,
    eyebrow: string,
    status: string,
    milestone: string,
    category: string,
    index: i64,
}

fn Layout(children: Children, page: RoadmapMeta) {
    return (
        <div class="site">
            <Title>{page.title}</Title>
            <Meta name="description" content={page.description} />
            <SiteNav />
            <main id="content" class="container docs-layout roadmap-item-page">
                <article class="docs-content">
                    <p class="eyebrow">{page.eyebrow}</p>
                    <p class="roadmap-item-meta">
                        <span class="roadmap-item-status">{page.status}</span>
                        <span>{page.milestone}</span>
                        <span>{page.category}</span>
                    </p>
                    {children}
                    <p class="roadmap-item-back">
                        <a href="/roadmap">← Back to the roadmap</a>
                    </p>
                </article>
            </main>
            <SiteFooter />
        </div>
    );
}
