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
            <h1>Loading server functions</h1>
            <p>Independent server calls start together. Refresh retains the last coherent result.</p>
            <section>
                <Loading
                    fallback={
                        <p role="status">Guarded panel pending…</p>
                    }
                >
                    <Panel input={input} />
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
