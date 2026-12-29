fn RouteB<increment: fn()>(value: i64) {
    signal local = 0;
    return
    <section id="view-b">
        <h2>View B</h2>
        <p>{value}</p>
        <button onClick={() => increment()}>Increment shared from B</button>
        <button onClick={() => local++}>{local}</button>
    </section>
    ;
}
