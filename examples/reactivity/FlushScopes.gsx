// Synchronous flush scopes use Goose trailing blocks and committed reads.
fn App() {
    signal count = 0;
    signal insideSeen = -1;
    signal afterInner = -1;
    signal afterScope = -1;
    signal previewed = -1;
    effect(count) { value => print("effect=", value); }
    return (
        <main>
            <p>Count: {count}</p>
            <p>Committed read inside scope: {insideSeen}</p>
            <p>After inner scope: {afterInner}</p>
            <p>After outer scope: {afterScope}</p>
            <p>Staged preview: {previewed}</p>
            <button
                onClick={
                    () => {
                        count = 1;
                        flush() {
                            insideSeen = count;
                            count = 2;
                            previewed = latest(count);
                            flush() { count = 3; }
                            afterInner = count;
                        }
                        afterScope = count;
                        flush() {}
                    }
                }
            >Nested flush</button>
        </main>
    );
}
