import typed_signal_helpers from "./typed_signal_helpers";

fn App() {
    signal label: string = "π";
    signal mode: typed_signal_helpers::Mode = typed_signal_helpers::Mode.warm;
    signal profile: typed_signal_helpers::Profile = typed_signal_helpers::Profile {
        active: mode == typed_signal_helpers::Mode.warm
    };
    signal title: string = typed_signal_helpers::label(mode);
    return (
        <section>
            <button onClick={
                () => {
                    label = "updated 🪿";
                    mode = typed_signal_helpers::Mode.cold;
                }
            }>Change values</button>
            <p>{label}</p>
            <p>{title}</p>
            <p>{profile.active}</p>
        </section>
    );
}
