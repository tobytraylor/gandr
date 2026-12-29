fn RouteA<increment: fn()>(value: i64) {
    signal local = 0;
    return
    <section id="view-a">
        <h2>View A</h2>
        <p>{value}</p>
        <button onClick={() => increment()}>Increment shared from A</button>
        <button onClick={() => local++}>{local}</button>
    </section>
    ;
}
