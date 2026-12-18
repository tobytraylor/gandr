fn Keyboard() {
    signal lastKey = "";
    return (
        <main>
            <label>Last key
                <input onKeyDown={(event) => lastKey = event.key} />
            </label>
            <p>{lastKey}</p>
            <button onClick={() => lastKey = ""}>Reset</button>
        </main>
    );
}
fn App() { return (
        <Keyboard />
    );
}
