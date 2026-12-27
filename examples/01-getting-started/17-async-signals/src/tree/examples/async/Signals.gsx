// Async calls and synchronous derivations share signal declarations and bare reads.
// Functions are compiled from Parallel.gsx; the host capability adapter is separate.
fn App() {
    signal input = 17;
    signal pair = loadPair(input);
    signal extra = loadPair(input + 10);
    signal total = pair + extra;
    signal doubled = total * 2;
    signal seen = -1;

    effect(total) { value => print("total=", value); }

    return (
        <section>
            <h1>Async signals, ordinary components</h1>
            <p>Input: <strong>{input}</strong></p>
            <p>Pair: <span>{pair}</span></p>
            <p>Second pair: <span>{extra}</span></p>
            <p>Total: <span>{total}</span></p>
            <p>Doubled: <span>{doubled}</span></p>
            <p>Event read: <span>{seen}</span></p>
            <button onClick={() => input++}>Next input</button>
            <button onClick={() => { input++; input++; }}>Next twice</button>
            <button onClick={() => input = -10}>Fail input</button>
            <button onClick={() => input = 40}>Load input 40</button>
            <button onClick={() => input = 17}>Reset input</button>
            <button
                onClick={() => { input = input + 1; input = input + 1; }}
            >Assign twice</button>
            <button
                onClick={() => { input++; input = input; }}
            >Queue then restore</button>
            <button
                onClick={() => { input++; seen = input; }}
            >Read committed</button>
            <button
                onClick={() => { input++; seen = latest(input); }}
            >Read latest input</button>
        </section>
    );
}
