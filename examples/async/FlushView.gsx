// A ready flush publishes before the event continues. Pending work retains the
// last coherent view; subsequent writes remain queued for the replacement.
fn App() {
    signal input = 1;
    signal result = loadValue(input);
    signal local = 0;
    signal seen = -1;
    signal tail = -1;
    signal label = "Ada π 🪿";
    signal saved = "";

    effect(local) { value => print("local=", value); }

    return (
        <section>
            <h1>Flush across an async view</h1>
            <p>Input: <span>{input}</span></p>
            <p>Result: <span>{result}</span></p>
            <p>Local: <span>{local}</span></p>
            <p>Committed read: <span>{seen}</span></p>
            <p>Tail read: <span>{tail}</span></p>
            <p>Label: <span>{label}</span></p>
            <p>Saved label: <span>{saved}</span></p>
            <button onClick={() => {
                local = 1;
                flush();
                seen = local;
                local = 2;
                flush();
                tail = local;
            }}>Flush ready work twice</button>
            <button onClick={() => {
                input = 2;
                flush();
                seen = input;
                input = 3;
            }}>Flush pending work then replace</button>
            <button onClick={() => {
                input = 4;
                flush();
                input = 5;
            }}>Start another replacement</button>
            <button onClick={() => {
                flush() {
                    local = 4;
                    flush() { local = 5; }
                    seen = local;
                }
                tail = flush() {
                    local = 7;
                    local
                };
            }}>Nested and returning scopes</button>
            <button onClick={() => {
                saved = flush() {
                    label = "Bea π 🪿";
                    label
                };
            }}>Capture an owned text result</button>
        </section>
    );
}
