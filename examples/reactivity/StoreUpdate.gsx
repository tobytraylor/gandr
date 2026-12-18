// First slice: owner-controlled draft updates for a flat record signal.
struct Profile { age: i64, active: bool }

fn App() {
    signal profile: Profile = Profile { age: 20, active: false };
    return (
        <section>
            <p>{profile.age}</p>
            <button
                onClick={
                    () => update(profile) {
                        draft =>
                        draft.age += 1;
                        draft.active = true;
                    }
                }
            >Update profile</button>
        </section>
    );
}
