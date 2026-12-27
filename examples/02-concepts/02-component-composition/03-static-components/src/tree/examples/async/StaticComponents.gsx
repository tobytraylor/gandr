// Bounded static composition with compiler-assigned child lifetimes.
// A shared input stays coherent; dynamic mounts and child output streams are pending.
fn Child(input: i64) {
    signal pair = loadPair(input);
    effect(pair) { value => print("child=", value); }
    return (
        <p>Child: {pair}</p>
    );
}

fn Independent() {
    signal input = 17;
    signal pair = loadPair(input);
    effect(pair) { value => print("independent=", value); }
    return (
        <p>Independent: {pair}</p>
    );
}

fn App() {
    signal input = 3;
    return (
        <main>
            <h1>Static async components</h1>
            <Child input={input} />
            <Independent />
            <button onClick={() => input++}>Next input</button>
            <button onClick={() => input = -10}>Fail input</button>
        </main>
    );
}
