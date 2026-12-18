// Nested Show branches inherit their parent's lifetime.
fn Panel(input: i64) {
    signal value = loadPair(input);
    return
    <p>{value}</p>
    ;
}

fn Inner(input: i64, enabled: bool) {
    return (
        <Show when={enabled}>
            <Panel input={input + 1} />
        </Show>
    );
}

fn App() {
    signal visible = false;
    signal nested = true;
    signal input = 3;
    return (
        <main>
            <Show when={visible}>
                <Inner input={input} enabled={nested} />
            </Show>
            <button onClick={() => visible = !visible}>Toggle parent</button>
            <button onClick={() => nested = !nested}>Toggle child</button>
        </main>
    );
}
