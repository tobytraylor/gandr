// Indexed edits on a bounded flat record list.
struct User { id: i64, name: string, active: bool }

fn userKey(user: User) -> i64 { return user.id; }

fn UserRow(user: User) {
    signal clicks = 0;
    return (
        <li>
            <span>{user.name} ({user.active ? "active": "inactive"})</span>
            <button onClick={() => clicks++}>Row clicks: {clicks}</button>
        </li>
    );
}

fn App() {
    signal selected = 0;
    signal users = [
        User { id: 1, name: "Ada", active: true },
        User { id: 2, name: "Grace", active: true },
    ];
    return (
        <main>
            <p>Selected row: {selected}</p>
            <button onClick={() => selected = 0}>Select Ada</button>
            <button onClick={() => selected = 1}>Select Grace</button>
            <button
                onClick={
                    () => update(users) {
                        draft => draft[selected].active = !draft[selected].active;
                    }
                }
            >Toggle selected</button>
            <button
                onClick={
                    () => update(users) {
                        draft => draft[selected].active = draft[1 - selected].active;
                    }
                }
            >Copy other state</button>
            <ul>
                <For each={users} keyed={userKey}>
                    {user =>
                        <UserRow user={user} />
                    }
                </For>
            </ul>
        </main>
    );
}
