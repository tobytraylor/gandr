fn Panel(input: i64) {
    signal result = loadPair(input);
    return
    <p>Panel result: {result}</p>
    ;
}

fn App() {
    signal visible = false;
    signal input = 3;
    return (
        <main>
            <Loading fallback={
                <p role="status">Waiting for panel…</p>
            }>
                <Show when={visible}>
                    <Panel input={input} />
                </Show>
            </Loading>
            <button onClick={() => visible = false}>Hide panel</button>
            <button onClick={() => visible = true}>Show panel</button>
            <button onClick={() => input++}>Change input</button>
        </main>
    );
}
