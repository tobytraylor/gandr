fn App() {
    signal focused = false;
    signal touched = false;
    return (
        <main>
            <label>Name</label>
            <input
                type="text"
                onFocus={() => focused = true}
                onBlur={() => { focused = false; touched = true; }}
            />
            <p>Focused: {focused}</p>
            <p>Touched: {touched}</p>
        </main>
    );
}
