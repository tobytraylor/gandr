fn App() {
    signal value = 3;
    signal user = loadUser(value);
    signal wrapped = loadWrapped(value);
    return (
        <section>
            <p>{user}</p>
            <p>{wrapped}</p>
            <button onClick={() => value += 1}>Refresh</button>
        </section>
    );
}
