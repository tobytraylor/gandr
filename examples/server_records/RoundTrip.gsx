fn App() {
    signal seed = 3;
    signal profile = roundTrip(seed);
    return (
        <section>
            <p>Count: <span>{profile.count}</span></p>
            <p>Label: <span>{profile.label}</span></p>
            <p>Active: <span>{profile.active}</span></p>
            <button onClick={() => seed++}>Next</button>
            <button onClick={() => refresh(profile)}>Retry</button>
        </section>
    );
}
