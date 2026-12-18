// Minimal B234 source: static structure plus two independent async values.
fn Metric(value: i64) {
    return
    <p>{value}</p>
    ;
}

fn App() {
    signal input = 17;
    signal first = loadPair(input);
    signal second = loadPair(input + 10);
    signal total = first + second;
    return
    <main>
        <h1>Streaming output</h1>
        <section>
            <Metric value={first} />
            <Metric value={second} />
            <Metric value={total} />
        </section>
    </main>
    ;
}
