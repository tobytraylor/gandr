fn Toggle<onChange: fn(bool)>(active: bool) {
    return (
        <label>
            <input
                type="checkbox"
                checked={active}
                onChange={(event) => onChange(event.currentTarget.checked)}
            />
            <span>{active}</span>
        </label>
    );
}

fn Forward<onChange: fn(bool)>(active: bool) {
    return (
        <Toggle active={active} onChange={onChange} />
    );
}

fn Owner() {
    signal active = false;
    fn setActive(value: bool) {
        active = value;
    }
    return (
        <section>
            <Forward active={active} onChange={setActive} />
            <p>Enabled: {active}</p>
        </section>
    );
}

fn App() {
    return (
        <main>
            <Owner />
            <Owner />
        </main>
    );
}
