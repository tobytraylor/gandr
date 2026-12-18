fn Zero(input: i64) {
    signal value = zero(input);
    return (
        <p>Zero: {value}</p>
    );
}
fn Pair(input: i64) {
    signal value = loadPair(input);
    return (
        <p>Pair: {value}</p>
    );
}
fn Sync(input: i64) {
    signal seed = untrack(input);
    return (
        <p>Sync: {seed}</p>
    );
}
fn Empty() { return (
        <p>Immediate empty child</p>
    );
}
fn EmptyBoundary() {
    return (
        <Loading
            fallback={
                <p>Never visible</p>
            }
        >
            <Empty />
        </Loading>
    );
}
fn App() {
    signal input = 3;
    signal visible = true;
    return (
        <main>
            <Loading
                fallback={
                    <p>Waiting zero</p>
                }
            >
                <Zero input={input} />
            </Loading>
            <Loading
                fallback={
                    <p>Waiting pair</p>
                }
            >
                <Pair input={input + 10} />
            </Loading>
            <Loading
                fallback={
                    <p>Never waiting sync</p>
                }
            >
                <Sync input={input} />
            </Loading>
            <Show when={visible}>
                <EmptyBoundary />
            </Show>
            <button onClick={() => visible = false}>Hide</button>
            <button onClick={() => visible = true}>Show</button>
            <button onClick={() => input++}>Input</button>
        </main>
    );
}
