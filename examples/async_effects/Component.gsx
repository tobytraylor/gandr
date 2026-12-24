fn App() {
    signal input = 1;
    signal result = load(input);
    signal isEven = result % 2 == 0;

    effect(result) { current => observe_value(current); }
    effect(isEven) { flag => observe_flag(flag); }

    return (
        <main>
            <p>Input: <span>{input}</span></p>
            <p>Result: <span>{result}</span></p>
            <p>Even: <span>{isEven}</span></p>
            <button onClick={() => input++}>Change input</button>
            <button onClick={() => refresh(result)}>Refresh result</button>
        </main>
    );
}
