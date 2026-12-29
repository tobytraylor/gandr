fn CounterReadout(count: i64) {
    return <p data-count={count}>{count}</p>;
}

fn CounterDouble(doubled: i64) {
    return <p data-doubled={doubled}>Doubled value: {doubled}</p>;
}

fn CounterActions<onIncrement: fn(), onDecrement: fn(), onReset: fn()>(canDecrement: bool) {
    return (
        <div role="group" class="counter-actions" aria-label="Counter controls">
            <button onClick={() => onIncrement()}>Increment</button>
            <button disabled={canDecrement == false} onClick={() => onDecrement()}>Decrement</button>
            <button onClick={() => onReset()}>Reset</button>
        </div>
    );
}

fn Page() {
    signal count = 0;
    signal doubled = count * 2;

    fn increment() { count++; }
    fn decrement() { count--; }
    fn reset() { count = 0; }

    return (
        <main>
            <h1>Counter</h1>
            <p><a href="/">Back home</a></p>
            <CounterReadout count={count} />
            <CounterDouble doubled={doubled} />
            <CounterActions
                canDecrement={count > 0}
                onIncrement={increment}
                onDecrement={decrement}
                onReset={reset}
            />
        </main>
    );
}
