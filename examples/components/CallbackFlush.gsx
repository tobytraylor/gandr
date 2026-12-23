fn Child<onChange: fn(i64)>() {
    return
    <button onClick={() => onChange(1)}>Run callback</button>
    ;
}

fn App() {
    signal count = 0;
    signal seen = -1;
    signal label = "old";
    signal labelSeen = "none";
    effect(seen) { value => print("effect=", value); }
    fn parentChange(value: i64) {
        count = value;
        flush() { count = 1; }
        seen = flush() {
            count = 2;
            latest(count)
        };
        labelSeen = flush() { label = "π 🪿"; label };
    }
    return (
        <section>
            <p>Count: {count}</p>
            <p>Projected number: {seen}</p>
            <p>Current text: {label}</p>
            <p>Committed text: {labelSeen}</p>
            <Child onChange={parentChange} />
        </section>
    );
}
