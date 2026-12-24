// B005: literal scalar props in a pure Loading fallback.
// The same pure definitions are also used by a normal Show branch so the
// fallback expansion must not mutate their ordinary AST lowering.
fn PendingLeaf(label: string, count: i64, active: bool) {
    return
    <span class="pending-mark">{label}:{count}:{active}</span>
    ;
}

fn StaticBadge(css: string) {
    return
    <span class={css}>static badge</span>
    ;
}

fn Pending(text: string, count: i64, active: bool) {
    return (
        <div role="status" class="pending-card">
            <PendingLeaf label={text} count={count} active={active} />
            <StaticBadge css="badge" />
            <p>Loading safely.</p>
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
            <Pending text="Please & hold…" count={-3} active={true} />
        }>
            <Panel input={input} />
        </Loading>
    );
}

fn App() {
    signal visible = false;
    signal normal = false;
    signal input = 3;
    return (
        <main>
            <Show when={visible}>
                <Body input={input} />
            </Show>
            <Show when={normal}>
                <Pending text="Normal" count={1} active={false} />
            </Show>
            <button onClick={() => visible = true}>Show details</button>
            <button onClick={() => visible = false}>Hide details</button>
            <button onClick={() => normal = true}>Show normal</button>
        </main>
    );
}
