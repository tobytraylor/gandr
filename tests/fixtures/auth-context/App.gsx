fn App() {
    signal result = 0;
    return (
        <main>
            <button onClick={() => result = lookup(1)}>Lookup</button>
            <p>{result}</p>
        </main>
    );
}
