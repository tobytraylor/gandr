fn App() {
    signal lastKey = "";
    signal response = keyLength(lastKey);

    return
    <section>
        <input onKeyDown={(event) => lastKey = event.key} />
        <p>Key: {lastKey}</p>
        <p>Response: {response}</p>
    </section>
    ;
}
