// Async-view proof source: independent CPU continuations and external work
// publish together as one coherent view. The controls intentionally create a
// newer generation while the previous generation is still pending.
fn App() {
    signal input = 5000;
    signal left = loadLeft(input);
    signal right = loadRight(input);
    signal total = left + right;

    return (
        <section>
            <p>Input: <span>{input}</span></p>
            <p>Left: <span>{left}</span></p>
            <p>Right: <span>{right}</span></p>
            <p>Total: <span>{total}</span></p>
            <button id="next" onClick={() => input++}>Next</button>
            <button id="replace" onClick={() => input = 5000}>Replace</button>
            <button id="invalid" onClick={() => input = -1}>Invalid input</button>
        </section>
    );
}
