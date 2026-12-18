fn Page() {
    signal count = 0;
    return (
        <main>
            <p data-count={count}>{count}</p>
            <button onClick={() => count++}>Increment</button>
        </main>
    );
}
