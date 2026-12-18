fn Failure(error: FailureInfo, reset: fn()) {
    return (
        <div role="alert">
            <p>Panel failed: {error.message}</p>
            <button onClick={() => reset()}>Try again</button>
        </div>
    );
}
fn Panel(input: i64) {
    signal local = 0;
    signal result = loadPair(input);
    return (
        <article>
            <h3>Panel {input}</h3>
            <p>Local: {local}; result: {result}</p>
            <button onClick={() => local++}>Update local</button>
            <button onClick={() => refresh(result)}>Refresh panel</button>
        </article>
    );
}
fn App() {
    signal input = 3;
    signal sibling = 13;
    return (
        <main>
            <h1>Server functions and Errored</h1>
            <p>A handled failure is output. Loading shows the error fallback instead of waiting forever.</p>
            <section>
                <Loading
                    fallback={
                        <p role="status">Guarded panel pending…</p>
                    }
                >
                    <Errored fallback={Failure}>
                        <Panel input={input} />
                    </Errored>
                </Loading>
            </section>
            <section>
                <Loading
                    fallback={
                        <p role="status">Sibling pending…</p>
                    }
                >
                    <Panel input={sibling} />
                </Loading>
            </section>
            <button onClick={() => input = -1}>Fail guarded panel</button>
            <button onClick={() => input = 3}>Use working input</button>
            <button onClick={() => sibling++}>Update sibling</button>
        </main>
    );
}
