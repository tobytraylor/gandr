// Work starts together. Reveal changes when ready Loading content becomes visible.
fn Panel(input: i64) {
    signal local = 0;
    signal result = loadPair(input + local);
    effect(result) { value => print("reveal-panel=", value); }
    return (
        <article>
            <h2>Panel {input}</h2>
            <p>Local: {local}; result: {result}</p>
            <button onClick={() => local++}>Update panel</button>
            <button onClick={() => refresh(result)}>Refresh panel</button>
        </article>
    );
}

fn Ordered(input: i64) {
    return (
        <Reveal order="sequential" collapsed={true}>
            <Loading
                fallback={
                    <p role="status">Loading first…</p>
                }
            >
                <Panel input={input} />
            </Loading>
            <Loading
                fallback={
                    <p role="status">Loading second…</p>
                }
            >
                <Panel input={input + 10} />
            </Loading>
        </Reveal>
    );
}

fn App() {
    signal open = false;
    signal input = 3;
    signal shell = 0;
    return (
        <main>
            <h1>Reveal ordering</h1>
            <section aria-label="Ordered panels">
                <Show when={open}>
                    <Ordered input={input} />
                </Show>
            </section>
            <section aria-label="Independent panel">
                <Loading
                    fallback={
                        <p role="status">Loading sibling…</p>
                    }
                >
                    <Panel input={40} />
                </Loading>
            </section>
            <button onClick={() => open = !open}>Toggle ordered panels</button>
            <button onClick={() => input++}>Update shared input</button>
            <button onClick={() => shell++}>Update shell ({shell})</button>
        </main>
    );
}
