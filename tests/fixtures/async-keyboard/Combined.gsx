fn App() {
    signal value = "";
    signal lastKey = "";
    signal response = keyLength(value);
    return
    <section>
        <input
            value={value}
            onInput={(event) => value = event.currentTarget.value}
            onKeyDown={(event) => lastKey = event.key}
        />
        <p>{lastKey}: {response}</p>
    </section>
    ;
}
