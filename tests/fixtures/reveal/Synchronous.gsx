fn Static() { return (
        <p>Immediate content</p>
    );
}
fn Panel(input: i64) {
    signal result = loadPair(input);
    return (
        <p>Result: {result}</p>
    );
}
fn App() {
    signal input = 3;
    return (
        <Reveal collapsed={true}>
            <Loading
                fallback={
                    <p>First fallback</p>
                }
            >
                <Static />
            </Loading>
            <Loading
                fallback={
                    <p>Frontier fallback</p>
                }
            >
                <Panel input={input} />
            </Loading>
            <Loading
                fallback={
                    <p>Tail fallback</p>
                }
            >
                <Static />
            </Loading>
        </Reveal>
    );
}
