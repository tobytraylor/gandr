fn App() {
    signal seed = 17;
    signal request = Request { id: seed, name: "Gandr", active: true };
    signal loaded = readRequest(request);

    return (
        <section>
            <h1>Local async record arguments</h1>
            <p>Request ID: <span>{request.id}</span></p>
            <p>Loaded ID: <span>{loaded}</span></p>
            <button onClick={() => seed++}>Next request</button>
        </section>
    );
}
