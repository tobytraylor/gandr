// A runtime-sized collection exposes a read-only record and its scalar fields.
struct User { id: i64, active: bool, name: string }
fn userKey(user: User) -> i64 { return user.id; }
fn Selected(user: User, label: string, doubled: i64) {
    return
    <span>
        <span>{user.id}</span>
        <span>{label}</span>
        <span>{doubled}</span>
    </span>
    ;
}
fn Forward(selected: User, name: string) {
    signal doubled = selected.id * 2;
    return
    <Selected user={selected} label={name} doubled={doubled} />
    ;
}

fn App() {
    signal users: User[>..] = loadUsers();
    signal selectedIndex = 0;
    signal selectedUser = users[selectedIndex];
    signal selectedId = selectedUser.id;
    signal selectedActive = selectedUser.active;
    signal selectedName: string = selectedUser.name;
    return (
        <main>
            <p>{selectedId}</p>
            <p>{selectedActive}</p>
            <p>{selectedName}</p>
            <button id="next" onClick={() => selectedIndex = selectedIndex + 1}>Next</button>
            <button id="bad" onClick={() => selectedIndex = 99}>Invalid</button>
            <button id="reset" onClick={() => selectedIndex = 0}>Reset</button>
            <button
                id="shrink"
                onClick={() => update(users) { draft => remove_at(draft, 1); }}
            >Shrink</button>
            <For each={users} keyed={userKey}>
                {
                    user =>
                    <Forward selected={selectedUser} name={selectedName} />
                }
            </For>
        </main>
    );
}
