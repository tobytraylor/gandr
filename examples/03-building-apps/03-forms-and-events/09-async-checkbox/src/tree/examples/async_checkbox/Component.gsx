fn App() {
    signal enabled = true;
    signal result = loadChecked(enabled);
    return (
        <main>
            <label>
                <input
                    type="checkbox"
                    checked={enabled}
                    onChange={(event) => enabled = event.currentTarget.checked}
                />
                Enabled
            </label>
            <p>{result}</p>
        </main>
    );
}
