// A zero-argument callback is useful when a child only signals an intent.
// The parent owns the mutable signal; the child only receives the callback.
fn ResetButton<onReset: fn()>() {
    return (
        <button onClick={() => onReset()}>Reset</button>
    );
}

fn App() {
    signal count = 3;
    fn reset() { count = 0; }
    return (
        <main>
            <p>{count}</p>
            <button onClick={() => count++}>Increment</button>
            <ResetButton onReset={reset} />
        </main>
    );
}
