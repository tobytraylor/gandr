// B010 bounded owned-UTF8 keyed identity.
struct User {
    slug: string,
    name: string,
    enabled: bool,
}

fn userKey(user: User) -> string { return user.slug; }

fn UserRow(user: User) {
    signal clicks = 0;
    return (
        <li>
            <strong>{user.slug}</strong>
            <span>{user.name}</span>
            <button onClick={() => clicks++}>Clicks: {clicks}</button>
        </li>
    );
}

fn App() {
    signal users = [
        User { slug: "ada π", name: "Ada", enabled: true },
        User { slug: "grace 🪿", name: "Grace", enabled: true },
    ];
    return (
        <section>
            <button onClick={() => users = [users[1], users[0]]}>Reverse</button>
            <button onClick={() => users = [User { slug: "ada renamed π", name: "Lovelace", enabled: true }, users[0]]}>Rename key</button>
            <button onClick={() => users = [users[0], users[0]]}>Duplicate key</button>
            <ul>
                <For each={users} keyed={userKey}>
                    {user => <UserRow user={user} />}
                </For>
            </ul>
        </section>
    );
}
