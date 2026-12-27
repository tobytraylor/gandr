// B002 collection row state: each runtime row owns a counter seeded once.
struct User { id: i64, start: i64 }
fn userKey(user: User) -> i64 { return user.id; }
fn Doubled(count: i64) {
    signal doubled = count * 2;
    effect(doubled) {
        value =>
        let subscription = subscribe(value);
        cleanup(subscription) { handle => unsubscribe(handle, value); }
    }
    return
    <span>{doubled}</span>
    ;
}
fn Forward(value: i64) { return
    <Doubled count={value} />
    ;
}
fn Counter(user: User) {
    signal count = untrack(user.start);
    signal setupRuns = 0;
    signal seen = -1;
    signal queued = 0;
    signal afterFlush = 0;
    signal afterSettled = 0;
    effect(afterFlush) { value => tracePhase(value); }
    onSettled() {
        let setupFirst = setupSubscribe(count);
        cleanup(setupFirst) { handle => setupUnsubscribe(handle, count); }
        let setupSecond = setupSubscribe(setupRuns);
        cleanup(setupSecond) { handle => setupUnsubscribe(handle, setupRuns); }
        setupRuns += 1;
        seen = setupRuns;
    }
    return
    <li title={user.id}>
        <span>{count}</span>
        <Forward value={count} />
        <small>{setupRuns}</small>
        <em>{seen}</em>
        <p>{queued}</p>
        <p>{afterFlush}</p>
        <p>{afterSettled}</p>
        <button id="inc" onClick={() => count++}>Increment</button>
        <button
            id="lifecycle"
            onClick={
                () => {
                    queued += 1;
                    onFlush() { afterFlush = afterFlush * 10 + 1; }
                    onFlush() { afterFlush = afterFlush * 10 + 2; }
                    onSettled() { afterSettled = afterFlush; afterFlush += 1; }
                }
            }
        >Lifecycle</button>
        <button
            id="queue-one"
            onClick={() => {
                queued += 1;
                onFlush() { afterFlush += 1; }
            }}
        >Queue one</button>
        <button
            id="queue-two"
            onClick={
                () => {
                    queued = 999;
                    onFlush() { afterFlush += 1; }
                    onFlush() { afterFlush += 10; }
                }
            }
        >Queue two</button>
    </li>
    ;
}
fn App() {
    signal users: User[>..] = [];
    return
    <main>
        <button
            id="add"
            onClick={
                () => update(users) {
                    draft => {
                        draft.push(User { id: 1, start: 10 });
                        draft.push(User { id: 2, start: 20 });
                    }
                }
            }
        >Add rows</button>
        <button
            id="reverse"
            onClick={
                () => update(users) {
                    draft => {
                        let first = draft[0];
                        draft[0] = draft[1];
                        draft[1] = first;
                    }
                }
            }
        >Reverse</button>
        <button
            id="refresh"
            onClick={
                () => update(users) {
                    draft => {
                        draft[0] = User { id: draft[0].id, start: 100 };
                    }
                }
            }
        >Refresh prop</button>
        <button
            id="remove"
            onClick={() => update(users) { draft => remove_at(draft, 0); }}
        >Remove first</button>
        <button
            id="reinsert"
            onClick={
                () => update(users) {
                    draft => draft.push(User { id: 2, start: 100 });
                }
            }
        >Reinsert</button>
        <For each={users} keyed={userKey}>
            {user =>
                <Counter user={user} />
            }
        </For>
    </main>
    ;
}
