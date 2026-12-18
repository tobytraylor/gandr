fn App() {
    signal input = 3;
    signal first = loadPair(input);
    signal second = loadPair(input + 10);
    return (
        <main>
            <p>{input}: {first}; {second}</p>
            <button onClick={() => refresh(first)}>Refresh first</button>
            <button onClick={() => input++}>Change shared input</button>
        </main>
    );
}
