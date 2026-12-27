fn App() {
    signal id = 1;
    signal name = loadName(id);
    signal label = displayName(true, name);

    return
    <section>
        <p>Name: {label}</p>
        <button onClick={() => id = 0}>Guest</button>
        <button onClick={() => id = 1}>Ada</button>
    </section>
    ;
}
