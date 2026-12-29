// A selected record memo is read-only; the list remains the mutation owner.
struct Address { city: string, active: bool }
struct User { id: i64, address: Address }

fn App() {
    signal selectedIndex = 0;
    signal users = [
        User { id: 1, address: Address { city: "Denver", active: false } },
        User { id: 2, address: Address { city: "Austin", active: true } }
    ];
    signal selectedUser = users[selectedIndex];
    signal selectedActive = users[selectedIndex].address.active == true;
    fn selectThenReject(next: i64) {
        selectedIndex = next;
        flush();
        selectedIndex = 9;
    }
    return (
        <main>
            <p>{selectedUser.address.city}</p>
            <p>{selectedActive}</p>
            <button onClick={() => selectedIndex = 1}>Select second</button>
            <button onClick={() => selectThenReject(1)}>Callback flush then bad index</button>
            <button onClick={() => users = [users[1], users[0]]}>Reverse list</button>
            <button onClick={
                () => update(users) {
                    draft => draft[selectedIndex].address.city = "Boulder";
                }
            }>Update selected owner</button>
            <button onClick={
                () => users = [
                    User {
                        id: 3,
                        address: Address { city: "Reno", active: false }
                    },
                    users[1]
                ]
            }>Replace list</button>
            <button onClick={() => selectedIndex = 9}>Bad index</button>
            <button onClick={
                () => update(users) { draft => remove_at(draft, 1); }
            }>Shrink list</button>
            <button onClick={() => selectedIndex = 0}>Recover index</button>
        </main>
    );
}
