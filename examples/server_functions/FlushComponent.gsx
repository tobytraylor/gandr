// B002: server-function async work at an explicit event flush boundary.
fn InlineButton<onChange: fn()>() {
    return
    <button onClick={() => onChange()}>Inline flush</button>
    ;
}
fn RefreshButton<onChange: fn()>() {
    return
    <button onClick={() => onChange()}>Refresh RPC</button>
    ;
}
fn App() {
    signal input = 1;
    signal score = loadScore(input, 3);
    signal local = 0;
    signal seen = 0;

    effect(local) { value => print("rpc-flush-local=", value); }

    fn onChange() {
        local += 1;
        flush();
        local += 1;
        flush();
        seen = local;
    }

    fn changeInput() {
        input += 1;
        flush();
    }

    return (
        <section>
            <p>Input: <span>{input}</span></p>
            <p>Score: <span>{score}</span></p>
            <p>Local: <span>{local}</span></p>
            <p>Seen: <span>{seen}</span></p>
            <InlineButton onChange={onChange} />
            <RefreshButton onChange={changeInput} />
        </section>
    );
}
