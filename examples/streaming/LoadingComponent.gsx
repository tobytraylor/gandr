// Bounded streaming boundary proof: the static fallback is sent when the
// shared render deadline expires, then replaced by the completed child.
fn Panel(value: i64) {
    signal result = loadPair(value);
    return
    <section>
        <p>{result}</p>
    </section>
    ;
}

fn App() {
    signal input = 3;
    return (
        <main>
            <h1>Loading boundary</h1>
            <Loading
                fallback={
                    <p>Loading…</p>
                }
            >
                <Panel value={input} />
            </Loading>
        </main>
    );
}
