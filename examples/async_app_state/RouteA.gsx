fn RouteA<increment: fn()>(value: i64, remoteValue: i64, updated: bool) {
    signal local = 0;
    return
    <section id="view-a">
        <h2>View A</h2>
        <p>{value}</p>
        <RemoteSummary />
        <button onClick={() => increment()}>Increment shared from A</button>
        <button onClick={() => local++}>{local}</button>
    </section>
    ;
}

fn RemoteSummary() from(remoteValue: i64, updated: bool) {
    return
    <aside>Remote value
        <span data-remote-value="true" class={updated ? "updated": "initial"}>{
            remoteValue
        }
        </span>
    </aside>
    ;
}
