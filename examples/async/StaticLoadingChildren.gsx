// B005: compile-time Children projection in a pure Loading fallback.
fn Leaf(label: string, children: Children) {
    return
    <section class="pending">
        <span>leaf:</span>
        {children}
        <p>{label}</p>
    </section>
    ;
}

fn Middle(label: string, css: string, children: Children) {
    return
    <Leaf label="inner">
        <span class={css} title={label}>{label}</span>
        {children}
    </Leaf>
    ;
}

fn Pending(label: string, children: Children) {
    return
    <Middle label={label} css="forwarded">{children}</Middle>
    ;
}

fn Default(children: Children =
    <></>) {
    return
    <aside class="default">{children}</aside>
    ;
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
            <Pending label="Please & hold…">
                <strong>static & safe</strong>
            </Pending>
        }>
            <Panel input={input} />
        </Loading>
    );
}

fn BodyDefault(input: i64) {
    return
    <Loading fallback={
        <Default />
    }>
        <Panel input={input} />
    </Loading>
    ;
}

fn BodyExplicit(input: i64) {
    return
    <Loading fallback={
        <Pending
            label="Attr"
            children={
                <em>explicit & safe</em>
            }
        />
    }>
        <Panel input={input} />
    </Loading>
    ;
}

fn Normal(input: i64) {
    return
    <div>
        <BodyDefault input={input} />
        <BodyExplicit input={input} />
        <Default />
        <Pending
            label="Attr"
            children={
                <em>explicit & safe</em>
            }
        />
    </div>
    ;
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
                <Normal input={input} />
            </Show>
            <button onClick={() => visible = true}>Show details</button>
            <button onClick={() => visible = false}>Hide details</button>
            <button onClick={() => normal = true}>Show normal</button>
        </main>
    );
}
