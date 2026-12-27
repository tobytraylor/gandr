// Format with scripts/gsxfmt or VS Code's Format Document command.
fn App() {
    signal count = 0;
    signal doubled = count * 2;

    return (
        <section class="formatting-example">
            <h1>Readable GSX</h1>
            <p>Count: <strong>{count}</strong> · doubled:
                <span>{doubled}</span>.</p>
            <div>
                <button onClick={() => count++}>Increment</button>
                <button onClick={() => { count = 0; }}>Reset</button>
            </div>
        </section>
    );
}
