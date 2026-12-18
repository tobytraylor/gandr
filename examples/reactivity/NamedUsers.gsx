// B220: bounded keyed records with owned UTF-8 fields.
// Names participate in row equality while integer ids retain row identity.
struct User {
    id: i64,
    name: string,
    enabled: bool,
}

fn userKey(user: User) -> i64 { return user.id; }

fn UserRow(user: User) {
    return (
        <li>
            <strong>{user.name}</strong>
            <span> ({user.id})</span>
            <span>{user.enabled ? " enabled": " disabled"}</span>
        </li>
    );
}

fn App() {
    signal users = [
        User { id: 1, name: "Ada π", enabled: true },
        User { id: 2, name: "Grace & \"Hopper\"", enabled: true },
    ];

    return (
        <section>
            <h1>Named users</h1>
            <button
                onClick={
                    () => users = [
                        User {
                            id: users[0].id,
                            name: "Ada Lovelace 🪿",
                            enabled: users[0].enabled
                        },
                        users[1],
                    ]
                }
            >Rename first</button>
            <button
                onClick={() => users = [users[1], users[0]]}
            >Reverse</button>
            <button
                onClick={
                    () => users = [
                        User { id: 1, name: "Ada π", enabled: true },
                        User {
                            id: 2,
                            name: "Grace & \"Hopper\"",
                            enabled: true
                        },
                    ]
                }
            >Reset</button>
            <ul>
                <For each={users} keyed={userKey}>
                    {user =>
                        <UserRow user={user} />
                    }
                </For>
            </ul>
        </section>
    );
}
