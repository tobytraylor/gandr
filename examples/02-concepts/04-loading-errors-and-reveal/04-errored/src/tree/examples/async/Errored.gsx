// First Errored boundary slice: one async child, a typed named fallback and
// an explicit reset action. The boundary owns the failure image; cancellation
// and disposal are not rendered as failures.
fn Failure(error: FailureInfo, reset: fn()) {
    return (
        <div role="alert">
            <p>Could not load the panel: {error.message}</p>
            <button onClick={() => reset()}>Try again</button>
        </div>
    );
}

fn Panel(input: i64) {
    signal local = 0;
    signal result = loadPair(input);
    effect(result) { value => print("panel=", value); }
    return (
        <article>
            <h2>Panel</h2>
            <p>Input: {input}; local: {local}; result: {result}</p>
            <button onClick={() => local++}>Update panel</button>
            <button onClick={() => refresh(result)}>Refresh panel</button>
        </article>
    );
}

fn Waiting(input: i64) {
    return (
        <Loading
            fallback={
                <p role="status">Loading panel…</p>
            }
        >
            <Panel input={input} />
        </Loading>
    );
}

fn App() {
    signal input = 3;
    signal failOnly = 3;
    signal shell = 0;
    return (
        <main>
            <h1>Typed async failure recovery</h1>
            <section>
                <Errored fallback={Failure}>
                    <Waiting input={input + failOnly - 3} />
                </Errored>
            </section>
            <section>
                <Loading
                    fallback={
                        <p role="status">Loading sibling…</p>
                    }
                >
                    <Panel input={input} />
                </Loading>
            </section>
            <button onClick={() => input++}>Change shared input</button>
            <button onClick={() => failOnly = -100}>Fail panel</button>
            <button onClick={() => shell++}>Update shell ({shell})</button>
            <button onClick={() => failOnly = 3}>Restore input</button>
        </main>
    );
}
