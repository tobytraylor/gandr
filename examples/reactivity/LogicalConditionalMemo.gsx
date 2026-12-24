import conditional_helpers from "./conditional_helpers";

fn LogicalChild(selector: bool, left: bool) {
    signal child = selector && left;
    return <p>{child}</p>;
}

fn ContextLogicalChild() from(selector: bool, left: bool) {
    signal child = selector && left;
    return <p>{child}</p>;
}

fn Provider(selector: bool, left: bool, children: Children) {
    return <aside>{children}</aside>;
}

fn App() {
    signal gate = true;
    signal left = true;
    signal right = false;
    signal divisor = 0;
    signal both = gate && left;
    signal either = gate || right;
    signal nested = gate && (left || right);
    signal guarded = gate || ((10 / divisor > 0) ? true : false);
    signal untracked = untrack(gate) && left;
    signal opaque = conditional_helpers::trace(gate) && left;
    return (
        <section>
            <p>Both: <strong>{both}</strong></p>
            <p>Either: <strong>{either}</strong></p>
            <p>Nested: <strong>{nested}</strong></p>
            <p>Guarded: <strong>{guarded}</strong></p>
            <p>Untracked: <strong>{untracked}</strong></p>
            <p>Opaque: <strong>{opaque}</strong></p>
            <LogicalChild selector={gate} left={left} />
            <Provider selector={gate} left={left}>
                <ContextLogicalChild />
            </Provider>
            <button onClick={() => left = !left}>Change left</button>
            <button onClick={() => right = !right}>Change right</button>
            <button onClick={() => divisor = divisor + 1}>Prime divisor</button>
            <button onClick={() => gate = !gate}>Switch gate</button>
        </section>
    );
}
