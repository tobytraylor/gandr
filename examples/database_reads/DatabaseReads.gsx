fn DatabaseReads() {
    signal id = 1;
    signal user = loadUser(id);
    signal name = user.found ? user.name: "No matching user";

    return (
        <section>
            <h1>Async SQLite reads</h1>
            <p>Requested user: <strong>{id}</strong></p>
            <p>Name: <strong>{name}</strong></p>
            <p>Active: <strong>{user.active}</strong></p>
            <button onClick={() => id = id == 1 ? 2: 1}>Next user</button>
            <button onClick={() => id = 99}>Missing user</button>
            <button onClick={() => refresh(user)}>Refresh</button>
        </section>
    );
}
