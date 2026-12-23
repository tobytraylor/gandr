import helpers from "./helpers";

fn App() {
    // Imported record constructors expose nominal field names and types to LSP
    // completion while preserving the ordinary GSX source form.
    let profile = helpers::Profile {
        count: helpers::adjust(2),
        label: "π 🪿"
    };
    return
    <section>
        <p>Count: {profile.count}</p>
        <p>Label: {profile.label}</p>
    </section>
    ;
}
