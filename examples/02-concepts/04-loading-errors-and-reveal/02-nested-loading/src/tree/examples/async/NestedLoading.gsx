fn Inner(input: i64) {
    signal local = 0;
    signal result = loadPair(input + local);
    effect(result) { value => print("inner-ready=", value); }
    return (
        <article>
            <p>Inner result: {result}</p>
            <button onClick={() => local++}>Update inner</button>
        </article>
    );
}

fn Outer(input: i64) {
    signal result = loadPair(input);
    effect(result) { value => print("outer-ready=", value); }
    return (
        <section>
            <p>Outer result: {result}</p>
            <Loading
                fallback={
                    <p role="status">Waiting for inner…</p>
                }
            >
                <Inner input={input + 10} />
            </Loading>
            <p>Outer content continues after the nested boundary.</p>
        </section>
    );
}

fn Details(input: i64) {
    return (
        <Loading
            fallback={
                <p role="status">Waiting for outer…</p>
            }
        >
            <Outer input={input} />
        </Loading>
    );
}

fn App() {
    signal visible = false;
    signal input = 3;
    signal clicks = 0;
    return (
        <main>
            <h1>Nested readiness without a request waterfall</h1>
            <p>Shell clicks: {clicks}</p>
            <Show when={visible}>
                <Details input={input} />
            </Show>
            <button onClick={() => visible = true}>Open nested content</button>
            <button
                onClick={() => visible = false}
            >Close nested content</button>
            <button onClick={() => input++}>Update shared input</button>
            <button onClick={() => clicks++}>Update shell</button>
        </main>
    );
}
