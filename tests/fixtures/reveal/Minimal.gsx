fn Inner(input: i64) {
    signal result = loadPair(input);
    return (
        <p>Inner result: {result}</p>
    );
}
fn Outer(input: i64) {
    signal result = loadPair(input);
    return (
        <section>
            <p>Outer result: {result}</p>
            <Loading
                fallback={
                    <p>Inner waiting</p>
                }
            >
                <Inner input={input + 10} />
            </Loading>
        </section>
    );
}
fn Static() { return (
        <p>Static content</p>
    );
}
fn App() {
    signal input = 3;
    return (
        <Reveal order="together">
            <Loading
                fallback={
                    <p>Outer waiting</p>
                }
            >
                <Outer input={input} />
            </Loading>
            <Loading
                fallback={
                    <p>Static waiting</p>
                }
            >
                <Static />
            </Loading>
        </Reveal>
    );
}
