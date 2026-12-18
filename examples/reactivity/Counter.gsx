// Goose component syntax with a deliberately small Solid-style reactive surface.
fn Counter(start: i64) {
    signal count = untrack(start);
    signal step: i64 = 1;
    signal doubled = count * 2;
    signal score = doubled + step;
    signal isZero = count == 0;

    return (
        <section>
            <h2>Counter starting at {start}</h2>
            <p>Count: <strong>{count}</strong></p>
            <p>Doubled: <span>{doubled}</span> · Score: <span>{score}</span></p>
            <p>Step: <span>{step}</span></p>
            <div>
                <button onClick={() => count += step}>Increment</button>
                <button
                    onClick={() => count -= step}
                    disabled={isZero}
                >Decrement</button>
                <button onClick={() => step++}>Increase step</button>
                <button
                    onClick={() => { count = 0; step = 1; }}
                >Reset together</button>
                <button onClick={() => count = count}>Same value</button>
            </div>
        </section>
    );
}

fn App() {
    return (
        <section>
            <h1>Components authored. Wiring generated.</h1>
            <p>Two instances, independent signals, derived values and targeted DOM updates.</p>
            <Counter start={2} />
            <Counter start={10} />
        </section>
    );
}
