struct ArticleMeta { title: string }

fn Layout(children: Children, page: ArticleMeta) {
    return (
        <article>
            <h1>{page.title}</h1>
            {children}
        </article>
    );
}
