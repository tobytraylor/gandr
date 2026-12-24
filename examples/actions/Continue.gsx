// B004 continuation fixture: the action owner must drain CPU turns through
// CONTINUE work without confusing them with external request completions.
fn App() {
    signal input = 5000;
    signal result = 0;
    return (
        <main>
            <p>Input: {input}</p>
            <p>Result: {result}</p>
            <button onClick={() => result = runContinuation(input)}>Run continuation</button>
        </main>
    );
}
