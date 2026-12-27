import messages from "./messages";

struct User {
    id: i64,
    locale: messages::Locale,
    enabled: bool,
}

fn userKey(user: User) -> i64 { return user.id; }

fn UserRow(user: User) {
    signal clicks = 0;
    return <li><span>{user.id}: {user.locale}</span><button onClick={() => clicks++}>{clicks}</button></li>;
}

fn App() {
    signal users = [
        User { id: 1, locale: messages::Locale.en, enabled: true },
        User { id: 2, locale: messages::Locale.fr, enabled: true },
    ];
    return <main>
        <button onClick={() => users = [User { id: 1, locale: messages::Locale.es, enabled: true }, users[1]]}>Update enum</button>
        <button onClick={() => users = [users[1], users[0]]}>Reverse</button>
        <For each={users} keyed={userKey}>{ user => <UserRow user={user} /> }</For>
    </main>;
}
