fn App() {
    signal count = 0;
    signal settings = loadSettings(7, true);
    return (
        <section>
            <p>Settings: {settings}</p>
            <p>Count: {count}</p>
            <button onClick={() => count++}>Increment</button>
            <button onClick={() => refresh(settings)}>Reload settings</button>
        </section>
    );
}
