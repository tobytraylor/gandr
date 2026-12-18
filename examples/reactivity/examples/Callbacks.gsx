// Typed synchronous callbacks are specialized into the owner's event graph.
struct User { id: i64, age: i64 }

fn UserRow<onBirthday: fn(i64)>(user: User) {
    return (
        <li>
            <span>{user.age}</span>
            <button onClick={() => onBirthday(user.id)}>Birthday</button>
        </li>
    );
}

fn App() {
    signal count = 0;
    signal user = User { id: 7, age: 32 };
    fn birthday(id: i64) { count += id; }
    return (
        <main>
            <p>{count}</p>
            <UserRow user={user} onBirthday={birthday} />
        </main>
    );
}
