// A pure component can be expanded into Loading's static fallback.  Pending
// owns no signals, handlers, context, refs, props, or async work.
fn PendingLeaf() {
    return (
        <>
            <span class="pending-mark">Please wait & hold…</span>
            <em class="pending-note">Check back soon.</em>
        </>
    );
}

fn Pending() {
    return (
        <div role="status" class="pending-card">
            <PendingLeaf />
            <p>Loading <strong>details</strong> safely.</p>
        </div>
    );
}

fn Panel(input: i64) {
    signal result = loadPair(input);
    return
    <p class="ready">Ready result: {result}</p>
    ;
}

fn Body(input: i64) {
    return (
        <Loading fallback={
            <Pending />
        }>
            <Panel input={input} />
        </Loading>
    );
}

fn App() {
    signal visible = false;
    signal input = 3;
    return (
        <main>
            <Show when={visible}>
                <Body input={input} />
            </Show>
            <button onClick={() => visible = true}>Show details</button>
            <button onClick={() => visible = false}>Hide details</button>
            <button onClick={() => input++}>Change input</button>
        </main>
    );
}
