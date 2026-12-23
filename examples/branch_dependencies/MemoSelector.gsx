fn MemoSelector() {
    signal mode = 1;
    signal useLeft = mode > 0;
    signal left = 1;
    signal right = 2;
    signal result = useLeft ? loadLeft(left) : loadRight(right);

    return (
        <section>
            <p>Mode: <strong>{mode}</strong></p>
            <p>Selected: <strong>{useLeft}</strong></p>
            <p>Result: <strong>{result}</strong></p>
            <button onClick={() => mode = -mode}>Switch</button>
            <button onClick={() => left++}>Left</button>
            <button onClick={() => right++}>Right</button>
            <button onClick={() => mode++}>Increase mode</button>
        </section>
    );
}
