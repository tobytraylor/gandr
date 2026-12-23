fn App() {
    signal id = 0;
    signal profile = loadProfile(id);
    return (
        <section>
            <p>Mode: <span>{profile.mode}</span></p>
            <p>Count: <span>{profile.count}</span></p>
            <p>Label: <span>{profile.label}</span></p>
            <p>Detail mode: <span>{profile.detail.mode}</span></p>
            <button onClick={() => id++}>Next</button>
        </section>
    );
}
