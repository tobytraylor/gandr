fn TargetBar(value: i64, target: i64, label: string) {
    return (
        <div class="target-bar">
            <div class="target-caption">
                <span>Demo target {target}</span>
                <strong>{value >= target ? "Target reached": "Below target"}
                </strong>
            </div>
            <progress
                aria-label={label}
                max={target}
                value={value}
            />
        </div>
    );
}
fn Failure(error: FailureInfo, reset: fn()) {
    return (
        <div class="error" role="alert">
            <h3>Revenue unavailable</h3>
            <p>{error.message}</p>
            <button onClick={() => reset()}>Try again</button>
        </div>
    );
}
fn Revenue(input: i64) {
    signal result = loadPair(input);
    signal local = 0;
    return (
        <article>
            <h2>Revenue</h2>
            <p class="metric">{result}</p>
            <TargetBar
                value={result}
                target={100}
                label="Revenue toward its demo target"
            />
            <p>Local adjustments: {local}</p>
            <button onClick={() => local++}>Adjust locally</button>
            <button onClick={() => refresh(result)}>Refresh revenue</button>
        </article>
    );
}
fn Orders(input: i64) {
    signal result = loadPair(input);
    return (
        <article>
            <h2>Orders</h2>
            <p class="metric">{result}</p>
            <TargetBar
                value={result}
                target={150}
                label="Orders toward their demo target"
            />
            <button onClick={() => refresh(result)}>Refresh orders</button>
        </article>
    );
}
fn Visitors(input: i64) {
    signal result = loadPair(input);
    return (
        <article>
            <h2>Visitors</h2>
            <p class="metric">{result}</p>
            <TargetBar
                value={result}
                target={220}
                label="Visitors toward their demo target"
            />
            <button onClick={() => refresh(result)}>Refresh visitors</button>
        </article>
    );
}
fn Inventory(input: i64) {
    signal result = loadPair(input);
    return (
        <article>
            <h2>Inventory</h2>
            <p class="metric">{result}</p>
            <TargetBar
                value={result}
                target={240}
                label="Inventory toward its demo target"
            />
            <button onClick={() => refresh(result)}>Refresh inventory</button>
        </article>
    );
}
fn MetricLookup() {
    signal query = "revenue";
    signal result = loadMetric(query);
    return (
        <article class="lookup">
            <h2>Look up a metric</h2>
            <label>Metric name<input
                    type="search"
                    value={query}
                    onInput={(event) => query = event.currentTarget.value}
                />
            </label>
            <p>Try revenue, orders, visitors or inventory.</p>
            <p>{result == 0 ? "No matching metric": "Metric value"}: {result}
            </p>
            <button onClick={() => query = ""}>Clear lookup</button>
        </article>
    );
}
fn App() {
    signal input = 3;
    signal sibling = 13;
    return (
        <main class="dashboard">
            <header>
                <p>Gandr full-stack sample</p>
                <h1>Operations dashboard</h1>
                <p>Native rendering, concurrent server functions and fine-grained Wasm updates.</p>
            </header>
            <nav aria-label="Dashboard controls">
                <button onClick={() => input++}>Next revenue input</button>
                <button onClick={() => input = -1}>Fail revenue</button>
                <button onClick={() => input = 3}>Restore revenue</button>
                <button onClick={() => sibling++}>Update other panels</button>
            </nav>
            <section class="panels" aria-label="Dashboard panels">
                <Reveal order="natural">
                    <Loading fallback={
                        <article>
                            <h2>Revenue</h2>
                            <p role="status">Loading revenue…</p>
                        </article>
                    }>
                        <Errored fallback={Failure}>
                            <Revenue input={input} />
                        </Errored>
                    </Loading>
                    <Loading fallback={
                        <article>
                            <h2>Orders</h2>
                            <p role="status">Loading orders…</p>
                        </article>
                    }>
                        <Orders input={sibling} />
                    </Loading>
                    <Loading fallback={
                        <article>
                            <h2>Visitors</h2>
                            <p role="status">Loading visitors…</p>
                        </article>
                    }>
                        <Visitors input={sibling + 10} />
                    </Loading>
                    <Loading fallback={
                        <article>
                            <h2>Inventory</h2>
                            <p role="status">Loading inventory…</p>
                        </article>
                    }>
                        <Inventory input={sibling + 20} />
                    </Loading>
                </Reveal>
            </section>
            <section aria-label="Metric lookup">
                <Loading fallback={
                    <p role="status">Loading metric lookup…</p>
                }>
                    <MetricLookup />
                </Loading>
            </section>
            <p>The service returns deterministic demonstration data. No database, authentication or persisted business data is included.</p>
        </main>
    );
}
