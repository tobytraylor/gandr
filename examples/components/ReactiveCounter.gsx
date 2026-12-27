// One owner, live values flowing down, and an increment request flowing back up.
fn App() {
    signal x = 0;
    fn increment() { x++; }
    return
    <CounterView x={x} onIncrement={increment} />
    ;
}

// Forwarding a prop preserves its connection to the parent's signal.
fn CounterView<onIncrement: fn()>(x: i64) {
    return (
        <section>
            <p>x = {x}</p>
            <Doubled x={x} />
            <IncrementButton onIncrement={onIncrement} />
        </section>
    );
}

// This derivation updates whenever the live x prop changes.
fn Doubled(x: i64) {
    signal doubled = x * 2;
    return
    <p>x * 2 = {doubled}</p>
    ;
}

// The child requests a change; App still owns and updates x.
fn IncrementButton<onIncrement: fn()>() {
    return
    <button onClick={() => onIncrement()}>Increment</button>
    ;
}
