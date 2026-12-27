// B002 lifecycle callback proof: onFlush publishes each registration inline;
// onSettled observes the next coherent owner publication.
fn App() {
    signal input = 1;
    signal value = loadValue(input);
    signal local = 0;
    signal order = 0;
    signal settled = 0;
    signal seen = -1;
    signal setup = 0;

    effect(local) { current => print("lifecycle-local=", current); }
    onSettled() { setup += 1; }

    fn change() {
        input += 1;
        onFlush() { local = 1; order = order * 10 + 1; }
        onFlush() { local = 2; order = order * 10 + 2; }
        onSettled() { settled += 1; seen = settled; }
    }

    return (
        <section>
            <p>Input: {input}</p>
            <p>Value: {value}</p>
            <p>Local: {local}</p>
            <p>Order: {order}</p>
            <p>Settled: {settled}</p>
            <p>Seen: {seen}</p>
            <p>Setup: {setup}</p>
            <button onClick={() => change()}>Change</button>
        </section>
    );
}
