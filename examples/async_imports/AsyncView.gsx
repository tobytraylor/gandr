fn App() {
    signal id = 7;
    signal value = loadAdjusted(id);
    return
    <main>
        <p>{value}</p>
        <button onClick={() => id++}>Increment</button>
    </main>
    ;
}
