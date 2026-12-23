struct User { id: i64 }

fn userKey(user: User) -> i64 { return user.id; }

fn Forward<onChange: fn(i64)>() {
    return
    <button onClick={() => onChange(1)}>Run</button>
    ;
}

fn Row<onChange: fn(i64)>(user: User) {
    signal local = 0;
    effect(local) { value => print("row-effect=", value); }
    fn rowLocal(value: i64) {
        local = value;
        local = flush() {
            local = value + 1;
            flush() { local = value + 2; } local
        };
    }
    return
    <li>
        <span>{local}</span>
        <Forward onChange={onChange} />
        <Forward onChange={rowLocal} />
        <button onClick={() => { onChange(1); local = 99; }}>Retire</button>
    </li>
    ;
}

fn App() {
    signal total = 0;
    signal users = [User { id: 1 }, User { id: 2 }];
    fn parentChange(value: i64) {
        total = value;
        flush() { users = [User { id: 3 }]; total = value + 2; }
        total = value + 4;
    }
    return
    <main>
        <p>{total}</p>
        <button
            disabled={users.len < 2}
            onClick={() => users = [users[1], users[0]]}
        >Reverse</button>
        <button disabled={users.len < 2} onClick={() => users = [users[1]]}>Remove</button>
        <ul>
            <For each={users} keyed={userKey}>
                {user =>
                    <Row user={user} onChange={parentChange} />
                }
            </For>
        </ul>
    </main>
    ;
}
