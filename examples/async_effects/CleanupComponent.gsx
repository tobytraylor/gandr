fn App() {
    signal input = 1;
    signal result = load(input);

    effect(result) {
        value =>
        let first = subscribe(value);
        cleanup(first) { handle => unsubscribe(handle, value); }
        let second = subscribe(value + 1);
        cleanup(second) { handle => unsubscribe(handle, value + 1); }
    }

    return (<main><p>{input}</p><p>{result}</p><button onClick={() => input += 1}>Change</button><button onClick={() => refresh(result)}>Refresh</button></main>);
}
