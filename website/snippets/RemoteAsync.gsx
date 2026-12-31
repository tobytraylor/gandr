fn Failure(error: FailureInfo, reset: fn()) {
    return
    <div role="alert">
        <p>{error.message}</p>
        <button onClick={() => reset()}>Try again</button>
    </div>
    ;
}

fn Result(value: i64) { return
    <p>{value}</p>
    ;
}

fn Panel(input: i64) {
    signal result = loadValue(input);
    signal doubled = result * 2;
    return
    <Result value={doubled} />
    ;
}

fn Boundary(input: i64) {
    return
    <Loading fallback={
        <p role="status">Loading…</p>
    }>
        <Panel input={input} />
    </Loading>
    ;
}

fn App() {
    return
    <Errored fallback={Failure}>
        <Boundary input={1} />
    </Errored>
    ;
}
