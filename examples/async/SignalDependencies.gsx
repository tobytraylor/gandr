fn App() {
    signal input = 2;
    signal first = loadPair(input);
    signal key = first + 1;
    signal second = loadPair(key);
    signal total = first + second;
    return (
        <button onClick={() => input++}>{total}</button>
    );
}
