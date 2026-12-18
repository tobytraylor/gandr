fn Panel(input: i64) {
    signal value = loadPair(input);
    return (
        <p>Value: {value}</p>
    );
}
fn App() {
    signal input = 3;
    return (
        <main>
            <Loading
                fallback={
                    <p>First waiting</p>
                }
            >
                <Panel input={input} />
            </Loading>
            <Loading
                fallback={
                    <p>Second waiting</p>
                }
            >
                <Panel input={input + 10} />
            </Loading>
            <button onClick={() => input++}>Change input</button>
        </main>
    );
}
