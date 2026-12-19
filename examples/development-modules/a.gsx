fn Page() {
    signal count = 1;
    signal doubled = count * 2;
    return
    <section>
        <h1>Route A version one</h1>
        <p>{doubled}</p>
        <button onClick={() => count++}>Increment</button>
    </section>
    ;
}
