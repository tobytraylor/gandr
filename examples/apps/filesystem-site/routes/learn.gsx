fn Layout(children: Children) {
    return (
        <section class="learn-shell">
            <p class="eyebrow">Learn</p>
            <nav>
                <a href="/learn">Overview</a>
                <a href="/learn/counter">Counter</a>
                <a href="/learn/article">Article</a>
            </nav>
            {children}
        </section>
    );
}
