fn Failure(error: FailureInfo, reset: fn()) {
    return (
        <div role="alert">
            <p>Panel failed: {error.message}</p>
            <button onClick={() => reset()}>Try again</button>
        </div>
    );
}

fn LeftPanel(input: i64) {
    signal result = loadLeft(input);
    return (
        <article>
            <h3>Panel {input}</h3>
            <p>Result: {result}</p>
        </article>
    );
}

fn RightPanel(input: i64) {
    signal result = loadRight(input);
    return (
        <article>
            <h3>Panel {input}</h3>
            <p>Result: {result}</p>
        </article>
    );
}

fn App() {
    signal left = 3;
    signal right = 13;
    return (
        <main>
            <h1>Two independent server error scopes</h1>
            <section id="left-panel">
                <Loading fallback={
                    <p role="status">Left pending</p>
                }>
                    <Errored fallback={Failure}>
                        <LeftPanel input={left} />
                    </Errored>
                </Loading>
            </section>
            <section id="right-panel">
                <Loading fallback={
                    <p role="status">Right pending</p>
                }>
                    <Errored fallback={Failure}>
                        <RightPanel input={right} />
                    </Errored>
                </Loading>
            </section>
            <button onClick={() => left = -1}>Fail left</button>
            <button onClick={() => left = 3}>Retry left</button>
            <button onClick={() => right = -1}>Fail right</button>
            <button onClick={() => right = 13}>Retry right</button>
            <button onClick={() => right = 14}>Refresh right</button>
        </main>
    );
}
