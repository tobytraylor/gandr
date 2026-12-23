// Structural draft insertion shifts rows while preserving keyed identity.
struct User { id: i64, active: bool }
fn userKey(user: User) -> i64 { return user.id; }
fn UserRow(user: User) {
    signal clicks = 0;
    return
    <li>
        <span>{user.id}</span>
        <button onClick={() => clicks++}>{clicks}
        </button>
    </li>
    ;
}
fn App() {
    signal users = [User { id: 1, active: true }, User { id: 2, active: true }];
    return (
        <main>
            <button
                disabled={users.len >= 3}
                onClick={
                    () => update(users) {
                        draft => insert_at(
                            draft,
                            1,
                            User { id: 3, active: true }
                        );
                    }
                }
            >Insert key 3</button>
            <For each={users} keyed={userKey}>
                {user =>
                    <UserRow user={user} />
                }
            </For>
        </main>
    );
}
