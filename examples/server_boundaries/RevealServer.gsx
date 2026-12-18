fn Failure(error: FailureInfo, reset: fn()) {
    return (
        <div role="alert">
            <p>First panel failed: {error.message}</p>
            <button onClick={() => reset()}>Try again</button>
        </div>
    );
}
fn Panel(input: i64) {
    signal result = loadPair(input);
    return (
        <article>
            <h3>Panel {input}</h3>
            <p>Result: {result}</p>
        </article>
    );
}
fn App() {
    signal input = 3;
    signal sibling = 13;
    return (
        <main>
            <h1>Reveal with server functions</h1>
            <p>An error fallback is ready output for its Loading slot. Reveal still controls when that slot becomes visible.</p>
            <Reveal order="sequential">
                <Loading
                    fallback={
                        <p role="status">First panel pending…</p>
                    }
                >
                    <Errored fallback={Failure}>
                        <Panel input={input} />
                    </Errored>
                </Loading>
                <Loading
                    fallback={
                        <p role="status">Second panel pending…</p>
                    }
                >
                    <Panel input={sibling} />
                </Loading>
            </Reveal>
            <button onClick={() => input = -1}>Fail first panel</button>
            <button onClick={() => input = 3}>Use working input</button>
            <button onClick={() => sibling++}>Update sibling</button>
            <a
                href="/server-reveal/error"
            >Open completed initial-error response</a>
        </main>
    );
}
