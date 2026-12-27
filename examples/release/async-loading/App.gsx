// The Loading/Errored boundary is a static async-view profile example.
fn Failure(error: FailureInfo, reset: fn()) {
    return (
        <div role="alert">
            <p>{error.message}</p>
            <button onClick={() => reset()}>Retry</button>
        </div>
    );
}
fn Panel(input: i64) {
    signal result = loadPair(input);
    return (
        <article>
            <h2>{input}</h2>
            <p>{result}</p>
        </article>
    );
}
fn App() {
    signal input = 3;
    return (
        <main>
            <Loading fallback={
                <p role="status">Loading…</p>
            }>
                <Errored fallback={Failure}>
                    <Panel input={input} />
                </Errored>
            </Loading>
            <button onClick={() => input = -1}>Fail</button>
            <button onClick={() => input = 3}>Retry input</button>
        </main>
    );
}
