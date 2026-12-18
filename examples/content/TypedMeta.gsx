struct Meta { title: string, draft: bool, order: i64 }

fn Layout(children: Children, page: Meta) {
    return (
        <article data-draft={page.draft}>
            <h1>{page.order}: {page.title}</h1>
            <p hidden={!page.draft}>Draft content</p>
            {children}
        </article>
    );
}
