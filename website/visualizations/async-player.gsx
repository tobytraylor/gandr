// The source-backed diagram runs in its own GSX/Wasm page.
fn AsyncIllustrationPlayer() {
    return (
        <div
            class="async-illustration-player"
            data-example-player="ExampleAsyncAnimationSource"
        >
            <iframe
                class="async-illustration-frame"
                loading="lazy"
                title="Async dispatch and rendering animation"
                src="/demos/async-execution"
            ></iframe>
            <p class="illustration-links">
                <a
                    href="/demos/async-execution"
                >Open illustration ↗</a>
                <a
                    href="/source/page/demos/async-execution"
                >View illustration source ↗</a>
            </p>
        </div>
    );
}

fn AsyncComparisonPlayer() {
    return (
        <div
            class="async-comparison-player"
            data-example-player="ExampleAsyncComparisonSource"
        >
            <section class="comparison-case">
                <h3>JavaScript · sequential await</h3>
                <p>The second request starts after the first resolves.</p>
                <pre>
                    <ExampleAsyncComparisonFile1Source />
                </pre>
            </section>
            <section class="comparison-case">
                <h3>JavaScript · explicit parallel requests</h3>
                <p>Promise.all starts both requests before waiting for their results.</p>
                <pre>
                    <ExampleAsyncComparisonFile2Source />
                </pre>
            </section>
            <section class="comparison-case comparison-gsx">
                <h3>GSX · independent async let bindings</h3>
                <p>The compiler starts both calls; their consumer waits for both values.</p>
                <pre>
                    <ExampleAsyncComparisonSource />
                </pre>
            </section>
        </div>
    );
}
