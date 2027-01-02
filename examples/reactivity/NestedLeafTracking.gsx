struct Address { city: string, zip: i64 }
struct Profile { home: Address, office: Address, active: bool }

fn App() {
    signal profile = Profile {
        home: Address { city: "Boulder", zip: 80302 },
        office: Address { city: "Denver", zip: 80202 },
        active: true
    };
    signal localZip = profile.home.zip - 80000;
    return (
        <main>
            <button onClick={
                () => profile = Profile {
                    home: Address { city: "Golden", zip: 80302 },
                    office: Address { city: "Denver", zip: 80202 },
                    active: true
                }
            }>Home city</button>
            <button onClick={
                () => profile = Profile {
                    home: Address { city: "Boulder", zip: 80401 },
                    office: Address { city: "Denver", zip: 80202 },
                    active: true
                }
            }>Home zip</button>
            <button onClick={
                () => profile = Profile {
                    home: Address { city: "Boulder", zip: 80302 },
                    office: Address { city: "Golden", zip: 80202 },
                    active: true
                }
            }>Office city</button>
            <button onClick={
                () => profile = Profile {
                    home: Address { city: "Boulder", zip: 80302 },
                    office: Address { city: "Denver", zip: 80202 },
                    active: false
                }
            }>Deactivate</button>
            <p>{profile.home.city}</p>
            <p>{profile.home.zip}</p>
            <p>{profile.office.city}</p>
            <p>{profile.active}</p>
            <p>{localZip}</p>
        </main>
    );
}
