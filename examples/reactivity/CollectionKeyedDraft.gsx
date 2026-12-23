// Structural drafts preserve keyed rows when records are added or removed.
struct User { id: i64, active: bool }
fn userKey(user: User) -> i64 { return user.id; }
fn UserRow(user: User) {
    signal clicks = 0;
    return <li><span>{user.id}</span><button onClick={() => clicks++}>{clicks}</button></li>;
}
fn App() {
    signal users = [User { id: 1, active: true }, User { id: 2, active: true }];
    return (
        <main>
            <button disabled={users.len >= 8} onClick={() => update(users) { draft => draft.push(User { id: draft[draft.len - 1].id + 1, active: true }); }}>Add next key</button>
            <button disabled={users.len <= 1} onClick={() => update(users) { draft => remove_at(draft, 0); }}>Remove first</button>
            <For each={users} keyed={userKey}>{ user => <UserRow user={user} /> }</For>
        </main>
    );
}
