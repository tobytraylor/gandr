fn Panel(input: i64) {
    signal result = loadPair(input);
    return
    <p>Panel result: {result}</p>
    ;
}

fn App() {
    signal visible = false;
    return (
        <main>
            <Reveal order="sequential">
                <Show when={visible}>
                    <Panel input={3} />
                </Show>
                <Loading fallback={
                    <p role="status">Waiting for sibling…</p>
                }>
                    <Panel input={4} />
                </Loading>
            </Reveal>
            <button onClick={() => visible = false}>Hide panel</button>
            <button onClick={() => visible = true}>Show panel</button>
        </main>
    );
}
