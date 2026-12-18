// A Show branch owns a fresh async child lifetime while it is visible.
fn Panel(input: i64) {
    signal local = 0;
    signal result = loadPair(input + local);
    effect(result) { value => print("conditional-panel=", value); }
    return (
        <article>
            <p>Panel input: {input}; local: {local}; result: {result}</p>
            <button onClick={() => local++}>Update this panel</button>
        </article>
    );
}

fn App() {
    signal visible = false;
    signal input = 3;
    return (
        <main>
            <h1>Conditional async children</h1>
            <p>Show starts the branch only when it is visible. The sibling stays mounted.</p>
            <section>
                <Show when={visible}>
                    <Panel input={input} />
                </Show>
            </section>
            <section>
                <h2>Always-live sibling</h2>
                <Panel input={input + 20} />
            </section>
            <button
                onClick={() => visible = true}
            >Show conditional child</button>
            <button
                onClick={() => visible = false}
            >Hide conditional child</button>
            <button onClick={() => input++}>Update shared input</button>
        </main>
    );
}
