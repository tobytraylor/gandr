fn App() {
    signal id = 7;
    signal value = load(id);
    return (<p>{value}</p>);
}
