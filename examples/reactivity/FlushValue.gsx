fn App() {
    signal count = 0;
    signal ordinary = -1;
    signal seen = -1;
    signal after = -1;
    signal label = "old";
    signal labelOld = "none";
    signal labelSeen = "none";
    signal flag = false;
    signal flagSeen = false;
    effect(after) { value => print("effect=", value); }
    return (
        <section>
            <p>Count: {count}</p>
            <p>Committed number: {ordinary}</p>
            <p>Projected number: {seen}</p>
            <p>After the drain: {after}</p>
            <p>Current text: {label}</p>
            <p>Committed text: {labelOld}</p>
            <p>Projected text: {labelSeen}</p>
            <p>Current flag: {flag}</p>
            <p>Committed flag: {flagSeen}</p>
            <button onClick={
                () => {
                    count = 1;
                    ordinary = flush() {
                        count = 2;
                        count
                    };
                    seen = flush() {
                        count = 3;
                        flush() { count = 4; }
                        latest(count)
                    };
                    after = count;
                    labelOld = flush() {
                        label = "queued";
                        label
                    };
                    labelSeen = flush() {
                        label = "π 🪿";
                        latest(label)
                    };
                    flagSeen = flush() {
                        flag = true;
                        flag
                    };
                }
            }>Flush value</button>
        </section>
    );
}
