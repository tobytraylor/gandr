fn Panel(input: i64) {
    signal local = 0;
    signal result = loadPair(input + local);
    effect(result) { value => print("loading-panel=", value); }
    return (
        <article>
            <p>Input: {input}; local: {local}; result: {result}</p>
            <button onClick={() => local++}>Update this panel</button>
            <button onClick={() => refresh(result)}>Refresh this panel</button>
        </article>
    );
}

fn Details(input: i64) {
    return (
        <Loading
            fallback={
                <p role="status">Loading details…</p>
            }
        >
            <Panel input={input} />
        </Loading>
    );
}

fn App() {
    signal visible = false;
    signal input = 3;
    signal clicks = 0;
    return (
        <main>
            <h1>First readiness and retained refresh</h1>
            <p>Shell clicks: {clicks}</p>
            <section>
                <Show when={visible}>
                    <Details input={input} />
                </Show>
            </section>
            <section>
                <Loading
                    fallback={
                        <p role="status">Loading sibling…</p>
                    }
                >
                    <Panel input={input + 20} />
                </Loading>
            </section>
            <button onClick={() => visible = true}>Open details</button>
            <button onClick={() => visible = false}>Close details</button>
            <button onClick={() => input++}>Update shared input</button>
            <button onClick={() => clicks++}>Update shell</button>
        </main>
    );
}
