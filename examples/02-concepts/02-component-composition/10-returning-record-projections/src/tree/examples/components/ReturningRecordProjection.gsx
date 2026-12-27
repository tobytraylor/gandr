// A pure returning projection may inspect a nominal record input. The record
// remains owned by the parent; only the scalar projection result is rendered.
struct Identity { name: string }
struct Profile { identity: Identity, age: i64 }

fn ProfileBadge<check: fn(Profile) -> bool>(profile: Profile) {
    return
    <p>{check(profile) ? "adult": "minor"}</p>
    ;
}

fn ProfileName<nameOf: fn(Profile) -> string>(profile: Profile) {
    return <p>{nameOf(profile)}</p>;
}

fn ProfileNameLength<lengthOf: fn(Profile) -> i64>(profile: Profile) {
    return <p>{lengthOf(profile)}</p>;
}

fn App() {
    signal profile = Profile { identity: Identity { name: "Ada" }, age: 17 };
    signal threshold = 18;
    fn isAdult(value: Profile) -> bool {
        return value.age >= threshold && value.identity.name.len > 0;
    }
    fn profileName(value: Profile) -> string { return value.identity.name; }
    fn profileNameLength(value: Profile) -> i64 { return value.identity.name.len; }
    return (
        <main>
            <ProfileBadge profile={profile} check={isAdult} />
            <ProfileName profile={profile} nameOf={profileName} />
            <ProfileNameLength profile={profile} lengthOf={profileNameLength} />
            <button onClick={
                () => profile = Profile {
                    identity: Identity { name: "Bea π 🪿" },
                    age: 21
                }
            }>Promote</button>
            <button onClick={() => threshold = 16}>Lower threshold</button>
        </main>
    );
}
