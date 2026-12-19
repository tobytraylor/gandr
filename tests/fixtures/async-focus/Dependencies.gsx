fn App() {
    signal input = 3;
    signal focused = false;
    signal doubled = input * 2;
    signal settings = loadSettings(doubled, true);
    return (
        <section>
            <input
                onFocus={() => focused = true}
                onBlur={() => focused = false}
            />
            <p>{focused ? "Editing": "Idle"}</p>
            <p>{settings}</p>
            <button onClick={() => refresh(settings)}>Refresh</button>
            <button onClick={() => input++}>Next input</button>
        </section>
    );
}
