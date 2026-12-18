// Static components get compiler-assigned lifetimes. No manual owner declarations.
fn Panel(input: i64) {
    signal local = 3;
    signal result = loadPair(input + local);
    effect(result) { value => print("panel=", value); }
    return (
        <section>
            <p>Local input: {local}; result: {result}</p>
            <button onClick={() => local++}>Update this panel</button>
            <button onClick={() => refresh(result)}>Refresh this panel</button>
        </section>
    );
}

fn App() {
    signal shared = 10;
    return (
        <main>
            <h1>Independent async children</h1>
            <p>Each panel owns its requests. A shared input change stays coherent.</p>
            <Panel input={shared} />
            <Panel input={shared} />
            <button onClick={() => shared++}>Update both together</button>
        </main>
    );
}
