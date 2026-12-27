import typed_signal_helpers from "./typed_signal_helpers";

fn App() {
    signal count = 1;
    let seed: i64 = untrack(count);
    let label: string = "snapshot π";
    let mode: typed_signal_helpers::Mode = typed_signal_helpers::Mode.warm;
    let profile: typed_signal_helpers::Profile = typed_signal_helpers::Profile {
        active: true
    };
    return (
        <section>
            <button onClick={() => count = 2}>Set count</button>
            <p>{seed}</p>
            <p>{count}</p>
            <p>{label}</p>
            <p>{mode == typed_signal_helpers::Mode.warm}</p>
            <p>{profile.active}</p>
        </section>
    );
}
