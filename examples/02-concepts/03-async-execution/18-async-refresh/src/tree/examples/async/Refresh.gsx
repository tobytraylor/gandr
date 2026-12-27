// Refresh is a quiet same-input retry; the completed page remains visible.
fn App() {
    signal input = 3;
    signal pair = loadPair(input);
    signal defaults = loadDefaults();
    effect(pair) { value => print("pair=", value); }
    effect(defaults) { value => print("defaults=", value); }
    return (
        <main>
            <p>Pair: {pair}</p>
            <p>Defaults: {defaults}</p>
            <button onClick={() => refresh(pair)}>Retry pair</button>
            <button onClick={() => refresh(defaults)}>Retry defaults</button>
            <button onClick={() => input++}>Next input</button>
            <button
                onClick={() => { input++; refresh(pair); }}
            >Next input and retry pair</button>
        </main>
    );
}
