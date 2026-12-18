// Nested records are value types in the default synchronous profile.
struct Address { city: string, active: bool }
struct User { name: string, address: Address }

fn AddressView(user: User) {
    return (
        <p>{user.address.city}</p>
    );
}

fn App() {
    signal user = User {
        name: "Ada",
        address: Address { city: "Denver", active: true }
    };
    return (
        <main>
            <AddressView user={user} />
            <button
                onClick={
                    () => update(user) {
                        draft => draft.address = Address {
                            city: "Boulder",
                            active: true
                        };
                    }
                }
            >Move</button>
        </main>
    );
}
