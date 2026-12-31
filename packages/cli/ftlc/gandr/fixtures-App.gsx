fn App() {
    signal count = 2;
    signal doubled = count * 2;
    return <section><h1>Gandr source-linked server</h1><p>Derived value: {doubled}</p></section>;
}
