import enum_record_bridge from "./enum_record_bridge";

fn App() {
    signal id = 0;
    signal profile = loadProfile(id);
    return (
        <section>
            <p>Mode: <span>{profile.profile.mode}</span></p>
            <p>Count: <span>{profile.profile.count}</span></p>
            <p>Label: <span>{profile.profile.label}</span></p>
            <p>Active: <span>{profile.active}</span></p>
            <button onClick={() => id++}>Next</button>
            <button onClick={() => refresh(profile)}>Refresh</button>
        </section>
    );
}
