fn InnerFailure(error: FailureInfo, reset: fn()) {
    return (
        <div role="alert">
            <p>Inner panel: {error.message}</p>
            <button onClick={() => reset()}>Retry inner</button>
        </div>
    );
}
fn OuterFailure(error: FailureInfo, reset: fn()) {
    return (
        <div role="alert">
            <p>Outer panel: {error.message}</p>
            <button onClick={() => reset()}>Retry outer</button>
        </div>
    );
}
fn PeerFailure(error: FailureInfo, reset: fn()) {
    return (
        <div role="alert">
            <p>Sibling panel: {error.message}</p>
            <button onClick={() => reset()}>Retry sibling</button>
        </div>
    );
}
fn Inner(input: i64) {
    signal local = 0;
    signal result = loadPair(input);
    return (
        <article>
            <h3>Inner panel</h3>
            <p>Result: {result}; local: {local}</p>
            <button onClick={() => local++}>Update inner</button>
        </article>
    );
}
fn Group(outer: i64, inner: i64) {
    signal result = loadPair(outer);
    return (
        <section>
            <h2>Outer result: {result}</h2>
            <Loading
                fallback={
                    <p role="status">Loading inner…</p>
                }
            >
                <Errored fallback={InnerFailure}>
                    <Inner input={inner} />
                </Errored>
            </Loading>
        </section>
    );
}
fn Peer(input: i64) {
    signal local = 0;
    signal result = loadPair(input);
    return (
        <article>
            <h2>Sibling panel</h2>
            <p>Result: {result}; local: {local}</p>
            <button onClick={() => local++}>Update sibling</button>
        </article>
    );
}
fn App() {
    signal outer = 3;
    signal inner = 13;
    signal peer = 23;
    return (
        <main>
            <h1>Nested error recovery</h1>
            <Errored fallback={OuterFailure}>
                <Loading
                    fallback={
                        <p role="status">Loading outer…</p>
                    }
                >
                    <Group outer={outer} inner={inner} />
                </Loading>
            </Errored>
            <Errored fallback={PeerFailure}>
                <Loading
                    fallback={
                        <p role="status">Loading sibling…</p>
                    }
                >
                    <Peer input={peer} />
                </Loading>
            </Errored>
            <button onClick={() => inner = -13}>Fail inner</button>
            <button onClick={() => inner = 13}>Restore inner</button>
            <button onClick={() => outer = -3}>Fail outer</button>
            <button onClick={() => outer = 3}>Restore outer</button>
            <button onClick={() => peer = -23}>Fail sibling</button>
            <button onClick={() => peer = 23}>Restore sibling</button>
        </main>
    );
}
