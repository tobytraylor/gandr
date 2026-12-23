// Bounded synchronous drafts can append matching records and remove by index.
struct User { id: i64, active: bool }

fn App() {
    signal users = [User { id: 1, active: true }, User { id: 2, active: false }];
    return (
        <main>
            <p>{users.len}</p>
            <p>{users[0].id}</p>
            <button disabled={users.len >= 8} onClick={() => update(users) {
                draft =>
                draft.push(users[0]);
            }}>Duplicate first</button>
            <button disabled={users.len <= 1} onClick={() => update(users) {
                draft =>
                remove_at(draft, 0);
            }}>Remove first</button>
        </main>
    );
}
