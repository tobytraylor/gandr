fn App() {
    signal input = 5000;
    signal result = loadContinuation(input);
    return (
        <main>
            <p>Input: {input}</p>
            <p>Result: {result}</p>
            <button onClick={() => input++}>Run continuation</button>
        </main>
    );
}
