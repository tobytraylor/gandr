struct Address { city: string, active: bool, visits: i64 }
struct Profile { address: Address }

fn ProfileEditor<onChange: fn(Profile)>(profile: Profile) {
    return (
        <section>
            <button
                onClick={
                    () => onChange(
                        Profile {
                            address: Address {
                                city: "Boulder",
                                active: true,
                                visits: profile.address.visits + 1
                            }
                        }
                    )
                }
            >Send changed profile</button>
            <button onClick={() => onChange(profile)}>Repeat profile</button>
        </section>
    );
}

fn App() {
    signal profile: Profile = Profile {
        address: Address { city: "Denver", active: false, visits: 0 }
    };
    fn receive(next: Profile) {
        profile = next;
    }
    return (
        <section>
            <p>City: {profile.address.city}</p>
            <p>Active: {profile.address.active}</p>
            <p>Visits: {profile.address.visits}</p>
            <ProfileEditor profile={profile} onChange={receive} />
        </section>
    );
}
