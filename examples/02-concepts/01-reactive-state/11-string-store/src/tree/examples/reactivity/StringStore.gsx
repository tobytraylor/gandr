// Focused proof: owned UTF-8 fields in a default flat record draft.
// This stays in the resumable default profile; it is not a collection store.
struct Profile { display_name: string, visits: i64, active: bool }

fn ProfileSummary(profile: Profile) {
    return (
        <p>{profile.display_name}</p>
    );
}

fn App() {
    signal profile: Profile = Profile {
        display_name: "Ada π",
        visits: 1,
        active: true,
    };

    return (
        <section>
            <ProfileSummary profile={profile} />
            <p>{profile.display_name}</p>
            <p>{profile.visits}</p>
            <button
                onClick={
                    () => update(profile) {
                        draft =>
                        draft.display_name = "Ada Lovelace 🪿";
                        draft.visits += 1;
                    }
                }
            >Update profile</button>
            <button
                onClick={
                    () => update(profile) {
                        draft =>
                        draft.display_name = profile.display_name;
                    }
                }
            >Keep profile</button>
        </section>
    );
}
