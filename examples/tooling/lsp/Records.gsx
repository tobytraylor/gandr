import helpers from "./helpers";

struct Local { count: i64 }

fn App() {
    // Constructors and typechecked member reads expose field hover and definitions.
    // The outline includes Local and these immutable bindings; adjust has parameter hints.
    let profile: helpers::Profile = helpers::Profile {
        count: helpers::adjust(2,),
        label: "π 🪿"
    };
    let local: Local = Local { count: profile.count };
    return
    <section>
        <p>Count: {profile.count}</p>
        <ProfileLabel profile={profile} mode={helpers::Mode.warm} />
        <p>Local: {local.count}</p>
    </section>
    ;
}

fn ProfileLabel(profile: helpers::Profile, mode: helpers::Mode) {
    // Field completion after profile. uses this declared record prop type.
    return
    <p>Label: {profile.label} ({mode == helpers::Mode.warm ? "warm": "cold"})</p>
    ;
}
