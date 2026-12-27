// A bounded list draft can clear all rows transactionally and repopulate later.
struct User { id: i64, active: bool }
fn userKey(user: User) -> i64 { return user.id; }
fn UserRow(user: User) {
    signal clicks = 0;
    return
    <li>
        <span>{user.id}</span>
        <button onClick={() => clicks++}>{clicks}</button>
    </li>
    ;
}
fn App() {
    signal users = [User { id: 1, active: true }];
    return
    <main>
        <button onClick={() => update(users) { draft => draft.clear(); }}>Clear rows</button>
        <button
            disabled={users.len > 0}
            onClick={
                () => update(users) {
                    draft => draft.push(User { id: 1, active: true });
                }
            }
        >Repopulate key 1</button>
        <For each={users} keyed={userKey}>
            {user =>
                <UserRow user={user} />
            }
        </For>
    </main>
    ;
}
