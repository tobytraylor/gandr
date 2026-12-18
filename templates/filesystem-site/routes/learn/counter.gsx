fn Page() {
    signal count = 0;
    return (
        <main>
            <h1>Layout counter</h1>
            <p>Count: {count}</p>
            <button onClick={() => count++}>Increment</button>
        </main>
    );
}
