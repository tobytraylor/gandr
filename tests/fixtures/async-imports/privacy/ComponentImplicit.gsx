fn App() {
    signal id = 7;
    signal value = load(id);
    signal stolen = secret::hidden(id);
    return <>
        <p>{value}</p>
        <p>{stolen}</p>
    </>;
}
