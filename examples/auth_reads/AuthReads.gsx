fn AuthReads() {
    signal value = 1;
    signal user = currentUser();
    signal direct = loadViewer(value);
    signal wrapped = viewer(value);

    return (
        <section>
            <h1>Authenticated async reads</h1>
            <p>User: <strong>{user}</strong></p>
            <p>Input: <strong>{value}</strong></p>
            <p>Direct read: <strong>{direct}</strong></p>
            <p>Wrapped read: <strong>{wrapped}</strong></p>
            <button onClick={() => value += 1}>Refresh reads</button>
        </section>
    );
}
