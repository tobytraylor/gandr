struct User { id: i64, start: i64 }

fn userKey(user: User) -> i64 {
    return user.id;
}

fn CounterRow(user: User) {
    signal count = untrack(user.start);
    signal doubled = count * 2;

    return (
        <li class="keyed-counters__row" title={user.id}>
            <strong>Counter {user.id}</strong>
            <span>Seed: {user.start}</span>
            <span>Count: {count}</span>
            <span>Doubled: {doubled}</span>
            <button onClick={() => count++}>Increment row</button>
        </li>
    );
}

fn Page() {
    signal users = [
        User { id: 1, start: 10 },
        User { id: 2, start: 20 },
    ];

    return (
        <main class="keyed-counters">
            <h1>Layout counter</h1>
            <p>Each keyed row keeps its local count when reordered; reinserting a key starts a fresh lifetime.</p>
            <div class="keyed-counters__controls" role="group" aria-label="Counter row controls">
                <button disabled={users.len != 2} onClick={() => users = [users[1], users[0]]}>Reverse rows</button>
                <button disabled={users.len != 2} onClick={() => users = [users[1]]}>Remove first</button>
                <button
                    disabled={users.len != 2}
                    onClick={() => users = [
                        User { id: users[0].id, start: users[0].start + 1 },
                        users[1]
                    ]}
                >Update first seed</button>
                <button
                    disabled={users.len != 1}
                    onClick={() => users = [
                        users[0],
                        users[0].id == 1
                            ? User { id: 2, start: 200 }
                            : User { id: 1, start: 100 }
                    ]}
                >Reinsert removed</button>
            </div>
            <ul class="keyed-counters__list">
                <For each={users} keyed={userKey}>
                    {user => <CounterRow user={user} />}
                </For>
            </ul>
        </main>
    );
}
