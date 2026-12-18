fn App() {
    signal id = 1;
    signal row = loadRow(id);
    return (
        <section>
            <p>{row.name}</p>
            <p>{row.active}</p>
        </section>
    );
}
