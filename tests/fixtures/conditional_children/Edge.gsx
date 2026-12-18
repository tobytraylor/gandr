fn Danger(input: i64) {
    signal local = 7;
    signal quotient = 100 / input;
    signal result = loadPair(input + local);
    return (
        <p>{quotient}: {local}: {result}</p>
    );
}
fn Wrapper(input: i64) {
    return (
        <section>
            <Danger input={input} />
        </section>
    );
}
fn Empty() {
    return (
        <p>A branch with no stored fields</p>
    );
}
fn App() {
    signal visible = false;
    signal input = 0;
    signal extra = 0;
    signal always = loadPair(input + 20);
    return (
        <main>
            <Show when={visible}>
                <Wrapper input={input} />
            </Show>
            <Show when={extra > 0}>
                <Empty />
            </Show>
            <p>{always}</p>
            <button onClick={() => visible = true}>Show</button>
            <button onClick={() => visible = false}>Hide</button>
            <button onClick={() => input++}>Input</button>
            <button onClick={() => extra++}>Extra</button>
        </main>
    );
}
