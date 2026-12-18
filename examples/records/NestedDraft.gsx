struct Address { city: string, active: bool, visits: i64 }
struct Profile { address: Address }

fn App() {
    signal profile: Profile = Profile {
        address: Address { city: "Denver", active: false, visits: 0 }
    };
    return
    <section>
        <p>{profile.address.city}, {profile.address.active}, {
            profile.address.visits
        }
        </p>
        <button
            onClick={
                () => update(profile) {
                    draft =>
                    draft.address.city = "Boulder";
                    draft.address.active = true;
                    draft.address.visits = draft.address.visits + 1;
                }
            }
        >Update nested profile</button>
    </section>
    ;
}
