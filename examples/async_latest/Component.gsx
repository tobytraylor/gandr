// Async-dependent latest uses the current ready value and retains the last
// coherent sibling value while that sibling is still pending.
fn Control(value: string, disabled: bool) {
    return
    <input type="text" value={value} disabled={disabled} />
    ;
}

fn PendingStatus(fast: i64, fastPositive: bool, id: i64) {
    return (
        <>
            <span class="pending-fast">{isPending(fast)}</span>
            <span class="pending-positive">{isPending(fastPositive)}</span>
            <span class="pending-id">{isPending(id)}</span>
        </>
    );
}

fn App() {
    signal id = 17;
    signal fast = loadPair(id);
    signal slow = loadPair(id + 1);
    signal seen = 0;
    signal retained = 0;
    signal doubled = id * 2;
    signal sourceSeen = 0;
    signal text = "seed";
    signal fastPositive = fast > 0;

    return (
        <>
            <button onClick={
                () => {
                    refresh(fast);
                    refresh(slow);
                    seen = latest(fast);
                    retained = latest(slow);
                }
            }>Refresh and preview</button>
            <button onClick={
                () => {
                    id++;
                    text = "next";
                    seen = latest(fast);
                    sourceSeen = latest(doubled);
                }
            }>Queue source and preview</button>
            <p>Fast preview: {seen}</p>
            <p>Retained sibling: {retained}</p>
            <p>Queued memo: {sourceSeen}</p>
            <Control value={latest(text)} disabled={latest(fastPositive)} />
            <PendingStatus fast={fast} fastPositive={fastPositive} id={id} />
        </>
    );
}
