// Typed callbacks remain owned by the parent while keyed rows retain local state.
struct User { id: i64, amount: i64 }

fn userKey(user: User) -> i64 { return user.id; }

fn Forward<onChange: fn(i64)>() {
    return
    <button onClick={() => onChange(1)}>Forward</button>
    ;
}

fn UserRow<onChange: fn(i64)>(user: User) {
    signal clicks = 0;
    fn rowLocal(value: i64) { clicks += value; }
    return (
        <li title={user.id}>
            <span>{user.amount}</span>
            <button onClick={() => clicks++}>Local {clicks}</button>
            <Forward onChange={onChange} />
            <Forward onChange={rowLocal} />
        </li>
    );
}

fn App() {
    signal total = 0;
    signal users = [User { id: 1, amount: 10 }, User { id: 2, amount: 20 }];
    fn parentChange(value: i64) { total += value; }
    return (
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
                        <UserRow user={user} onChange={parentChange} />
                    }
                </For>
            </ul>
        </section>
    );
}
