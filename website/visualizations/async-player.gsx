// The lesson owns its GSX/Wasm animation; no separate preview route.
fn AsyncIllustrationPlayer() {
    return
    <div
        class="async-illustration-player"
        data-example-player="ExampleAsyncAnimationSource"
    >
        <AsyncIllustration />
    </div>
    ;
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
