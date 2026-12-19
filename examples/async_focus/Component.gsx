fn App() {
    signal focused = false;
    signal settings = loadSettings(7, true);
    return (
        <section>
            <label>
                Notes
                <input
                    onFocus={() => focused = true}
                    onBlur={() => focused = false}
                />
            </label>
            <p>{focused ? "Editing": "Idle"}</p>
            <p>Settings: {settings}</p>
            <button onClick={() => refresh(settings)}>Reload settings</button>
        </section>
    );
}
