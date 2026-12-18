// Bounded keyed records. NamedUsers.gsx also demonstrates owned UTF-8 fields.
struct User {
    id: i64,
    age: i64,
    enabled: bool,
}

fn userKey(user: User) -> i64 {
    return user.id;
}

fn UserRow(user: User) {
    signal clicks = 0;
    signal initialAge = untrack(user.age);
    signal adult = user.age >= 18;

    effect(user.age) { age => print("user ", user.id, " age ", age); }

    return (
        <li title={user.id}>
            <strong>User {user.id}</strong>
            <span>Age: {user.age}</span>
            <span>{adult ? "Adult": "Minor"}</span>
            <span>Initial age: {initialAge}</span>
            <button onClick={() => clicks++}>Local clicks: {clicks}</button>
            <input
                value="Keep my notes"
                disabled={!user.enabled}
            />
        </li>
    );
}

fn App() {
    signal users = [
        User { id: 1, age: 20, enabled: true },
        User { id: 2, age: 30, enabled: true },
    ];

    return (
        <section>
            <h1>Keyed users</h1>
            <p>Each record has its own live child. Reordering keeps local state and notes.</p>
            <p>Count: {users.len}</p>
            <button
                disabled={users.len != 2}
                onClick={
                    () => users = [
                        User {
                            id: users[0].id,
                            age: users[0].age + 1,
                            enabled: users[0].enabled
                        },
                        users[1],
                    ]
                }
            >Edit first</button>
            <button
                disabled={users.len != 2}
                onClick={() => users = [users[1], users[0]]}
            >Reverse</button>
            <button
                disabled={users.len != 2}
                onClick={() => users = [users[1]]}
            >Remove first</button>
            <button
                disabled={users.len != 1}
                onClick={
                    () => users = [
                        users[0],
                        User { id: 3, age: 12, enabled: false }
                    ]
                }
            >Add third</button>
            <button
                onClick={
                    () => users = [
                        User { id: 1, age: 20, enabled: true },
                        User { id: 2, age: 30, enabled: true }
                    ]
                }
            >Reset records</button>
            <button onClick={() => users = []}>Clear</button>
            <button
                disabled={users.len == 0}
                onClick={() => users = [users[0], users[0]]}
            >Try duplicate key</button>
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
