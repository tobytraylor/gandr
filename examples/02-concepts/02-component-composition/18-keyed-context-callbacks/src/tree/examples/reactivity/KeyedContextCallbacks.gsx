// A keyed row can resolve a parent-owned callback through output ancestry.
// The callback remains owned by the nearest public row prop.
struct User { id: i64, amount: i64 }

fn userKey(user: User) -> i64 { return user.id; }

fn Inherited() from(onChange: fn(i64)) {
    return
    <button onClick={() => onChange(1)}>Inherited</button>
    ;
}

fn LocalInherited() from(onLocal: fn(i64)) {
    return
    <button onClick={() => onLocal(1)}>Inherited local</button>
    ;
}

fn LocalProvider<onLocal: fn(i64)>(children: Children) {
    return <>{children}</>;
}

fn Outer<onChange: fn(i64)>(children: Children) {
    return
    <section>{children}</section>
    ;
}

fn UserRow<onChange: fn(i64)>(user: User) {
    signal clicks = 0;
    fn rowLocal(value: i64) { clicks += value; }
    return
    <li>
        <span>{user.amount}</span>
        <button onClick={() => clicks++}>Local {clicks}</button>
        <Inherited />
        <LocalProvider onLocal={rowLocal}>
            <LocalInherited />
        </LocalProvider>
    </li>
    ;
}

fn App() {
    signal total = 0;
    signal users = [User { id: 1, amount: 10 }, User { id: 2, amount: 20 }];
    fn outerChange(value: i64) { total += value * 100; }
    fn rowChange(value: i64) { total += value * 10; }
    return
    <Outer onChange={outerChange}>
        <section>
            <p>Total {total}</p>
            <button
                disabled={users.len < 2}
                onClick={() => users = [users[1], users[0]]}
            >Reverse</button>
            <button disabled={users.len < 2} onClick={() => users = [users[1]]}>Remove first</button>
            <ul>
                <For each={users} keyed={userKey}>
                    {user =>
                        <UserRow user={user} onChange={rowChange} />
                    }
                </For>
            </ul>
        </section>
    </Outer>
    ;
}
