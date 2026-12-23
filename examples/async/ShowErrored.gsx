fn Failure(error: FailureInfo, reset: fn()) {
    return (
        <div role="alert">
            <p>{error.message}</p>
            <button onClick={() => reset()}>Retry</button>
        </div>
    );
}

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
            <Errored fallback={Failure}>
                <Show when={visible}>
                    <Panel input={3} />
                </Show>
            </Errored>
            <button onClick={() => visible = false}>Hide panel</button>
            <button onClick={() => visible = true}>Show panel</button>
        </main>
    );
}
