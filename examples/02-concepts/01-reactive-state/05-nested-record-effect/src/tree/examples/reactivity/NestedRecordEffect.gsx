struct Address { city: string, active: bool, visits: i64 }
struct Profile { address: Address }

fn App() {
    signal profile = Profile {
        address: Address { city: "Denver", active: false, visits: 0 }
    };
    effect(profile) {
        value => print(
            "whole=",
            value.address.city,
            " active=",
            value.address.active,
            " visits=",
            value.address.visits
        );
    }
    effect(profile.address.visits) { value => print("visits=", value); }
    return (
        <main>
            <button
                onClick={
                    () => update(profile) {
                        draft => draft.address.city = "Boulder";
                    }
                }
            >Rename</button>
            <button
                onClick={
                    () => update(profile) {
                        draft => draft.address.city = "Boulder";
                    }
                }
            >Repeat</button>
            <button
                onClick={
                    () => update(profile) {
                        draft => draft.address.visits += 1;
                    }
                }
            >Increment</button>
            <button
                onClick={
                    () => update(profile) {
                        draft => draft.address.active = true;
                    }
                }
            >Activate</button>
            <p>{profile.address.city}, {profile.address.active}, {
                profile.address.visits
            }
            </p>
        </main>
    );
}
