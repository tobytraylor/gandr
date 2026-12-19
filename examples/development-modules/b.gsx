fn Page() {
    signal count = 1;
    signal doubled = count * 2;
    return
    <section>
        <h1>Route B unchanged</h1>
        <p>{doubled}</p>
        <button onClick={() => count++}>Increment</button>
    </section>
    ;
}
