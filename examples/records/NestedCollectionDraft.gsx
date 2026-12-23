// A bounded synchronous collection can stage nested record leaf updates.
struct Address { city: string, active: bool }
struct User { id: i64, address: Address }

fn App() {
    signal selected = 0;
    signal users = [
        User { id: 1, address: Address { city: "Denver", active: false } },
        User { id: 2, address: Address { city: "Austin", active: true } }
    ];
    return (
        <main>
            <p>{users[selected].address.city}</p>
            <p>{users[selected].address.active}</p>
            <button onClick={
                () => update(users) {
                    draft => draft[selected].address.city = "Boulder";
                    draft[selected].address.active = true;
                }
            }>Update nested item</button>
        </main>
    );
}
