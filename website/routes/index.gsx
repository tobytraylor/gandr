fn Page() {
    return (
        <div class="site">
            <Title>Gandr — Full-stack reactivity, built for agents.</Title>
            <Meta
                name="description"
                content="A full-stack fine-grained reactive framework for agents and the people who love them. First-class signals and async work on Goose, native servers and browser Wasm."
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
