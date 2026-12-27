// B002: an ordinary event publishes inline flush scopes while an action RPC is held.
fn App() {
    signal draft = 1;
    signal proposal = 0;
    signal confirmed = 0;
    signal local = 0;
    signal seen = 0;

    effect(local) { value => print("action-flush-local=", value); }

    return (
        <main>
            <p>Draft: {draft}</p>
            <p>Confirmed: {confirmed}</p>
            <p>Pending: {isPending(confirmed)}</p>
            <p>Local: {local}</p>
            <p>Seen: {seen}</p>
            <button onClick={
                () => { proposal += 1; confirmed = saveCount(draft); }
            }>Save</button>
            <button onClick={
                () => {
                    local = 1;
                    flush();
                    seen = flush() { local = 2; latest(local) };
                }
            }>Flush local</button>
        </main>
    );
}
