fn Panel(input: i64) {
    signal value = loadPair(input);
    return (
        <p>
            {value}
            <button onClick={() => refresh(value)}>Refresh</button>
        </p>
    );
}
fn App() {
    signal input = 3;
    return (
        <main>
            <Panel input={input} />
            <Panel input={input + 10} />
            <button onClick={() => input++}>Change shared input</button>
        </main>
    );
}
