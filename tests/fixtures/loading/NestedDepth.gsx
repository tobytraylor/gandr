fn Inner(input: i64) {
    signal value = loadPair(input + 10);
    return (
        <p>Inner: {value}</p>
    );
}
fn After() {
    signal marker = 7;
    return (
        <p>After nested: {marker}</p>
    );
}
fn Middle(input: i64) {
    signal value = loadPair(input);
    return (
        <section>
            <p>Middle: {value}</p>
            <Loading
                fallback={
                    <p>Inner waiting</p>
                }
            >
                <Inner input={input} />
            </Loading>
            <After />
        </section>
    );
}
fn Wrapper(input: i64) {
    return (
        <Loading
            fallback={
                <p>Middle waiting</p>
            }
        >
            <Middle input={input} />
        </Loading>
    );
}
fn Sibling(input: i64) {
    signal value = loadPair(input + 20);
    return (
        <p>Sibling: {value}</p>
    );
}
fn App() {
    signal input = 3;
    return (
        <main>
            <Loading
                fallback={
                    <p>Outer must not flash</p>
                }
            >
                <Wrapper input={input} />
            </Loading>
            <Loading
                fallback={
                    <p>Sibling waiting</p>
                }
            >
                <Sibling input={input} />
            </Loading>
        </main>
    );
}
