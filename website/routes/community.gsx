fn Page() {
    return (
        <div class="site">
            <Title>Community / Gandr</Title>
            <Meta
                name="description"
                content="Join the Gandr community on Discord to ask questions and share what you are building."
            />
            <SiteNav />
            <main id="content" class="container community-page">
                <p class="eyebrow">BUILD WITH US</p>
                <h1>Community</h1>
                <p class="docs-lead">Ask questions, share what you are building, and help shape Gandr.</p>
                <a
                    class="community-discord"
                    href="https://discord.gg/Nm4duM7B4Q"
                >
                    <span class="discord-mark" aria-hidden="true"></span>
                    <span>
                        <strong>Join Discord</strong>
                        <span>Talk with the Gandr community →</span>
                    </span>
                </a>
            </main>
            <SiteFooter />
        </div>
    );
}
