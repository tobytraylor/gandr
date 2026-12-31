fn Page() {
    return (
        <div class="site">
            <Title>Gandr — Think in signals. Ship in binaries.</Title>
            <Meta
                name="description"
                content="A full-stack fine-grained reactive framework built on Goose, with first-class signals and concise code for people and LLMs."
            />
            <SiteNav />
            <main id="content">
                <Hero />
                <LiveExample />
                <HeroFeatures />
                <FoundationStrip />
                <WhyGandr />
                <ExploreSite />
                <Language />
                <Architecture />
                <AgentSection />
                <Influences />
                <GetStarted />
            </main>
            <SiteFooter />
            <p
                class="boot-status"
                id="solid-boot"
            >Server rendered</p>
        </div>
    );
}
