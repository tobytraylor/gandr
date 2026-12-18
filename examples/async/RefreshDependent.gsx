// Refresh dependency coverage: dependent work must be cancelled when its
// upstream async signal is refreshed while the dependent request is in flight.
fn App() {
    signal input = 3;
    signal pair = loadPair(input);
    signal dependent = loadPair(pair);
    signal independent = loadDefaults();
    effect(dependent) { value => print("dependent=", value); }
    return (
        <main>
            <p>{pair}</p>
            <p>{dependent}</p>
            <p>{independent}</p>
            <button onClick={() => refresh(pair)}>Refresh pair</button>
            <button onClick={() => input++}>Next input</button>
        </main>
    );
}
