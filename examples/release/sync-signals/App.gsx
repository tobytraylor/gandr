fn App() {
    signal count = 1;
    signal doubled = count * 2;
    signal positive = count > 0;
    effect(doubled) { value => print("doubled=", value); }
    return (
        <main>
            <p>Count: <span>{count}</span></p>
            <p>Doubled: <span>{doubled}</span></p>
            <p>Positive: <span>{positive}</span></p>
            <button onClick={() => count++}>Increment</button>
        </main>
    );
}
