// Insert arguments are evaluated before the draft tail is shifted.
struct User { id: i64, active: bool }
fn App() {
    signal users = [User { id: 1, active: true }, User { id: 2, active: true }];
    return <main>
        <button onClick={() => update(users) { draft => insert_at(draft, 0, draft[1]); }}>Copy second to front</button>
        <p>{users[0].id}</p>
        <p>{users[1].id}</p>
    </main>;
}
