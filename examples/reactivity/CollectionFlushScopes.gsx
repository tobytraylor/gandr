// Collection event scopes surround staged updates; they do not keep a raw
// draft borrow alive across a drain. Results read the committed preflush value.
struct User { id: i64, active: bool }
fn userKey(user: User) -> i64 { return user.id; }
fn App() {
    signal users: User[>..] = [];
    signal count = 0;
    signal flag = false;
    return
    <main>
        <p>{count}</p>
        <p>{flag}</p>
        <p>{users.len}</p>
        <button
            id="add"
            onClick={
                () => {
                    update(users) {
                        draft => draft.push(
                            User { id: users.len + 1, active: true }
                        );
                    };
                    flush() { count += 1; flush() { count += 1; }; count += 1; };
                }
            }
        >Add and drain</button>
        <button
            id="number"
            onClick={() => count = flush() { count += 10; count + users.len; }}
        >Capture number before drain</button>
        <button
            id="boolean"
            onClick={() => flag = flush() { flag = true; flag; }}
        >Return old flag</button>
        <button
            id="reject"
            onClick={
                () => {
                    flush() {
                        update(users) {
                            draft => draft.push(User { id: 2, active: true });
                        };
                        update(users) {
                            draft => draft.push(User { id: 1, active: false });
                        };
                        count = 777;
                    };
                    count = 888;
                }
            }
        >Retain valid draft</button>
        <For each={users} keyed={userKey}>
            {
                user =>
                <li>
                    <button
                        id="remove"
                        onClick={
                            () => {
                                flush() {
                                    update(users) {
                                        draft => remove_at(draft, 0);
                                    };
                                    count += 1;
                                };
                                count = 999;
                            }
                        }
                    >{user.id}
                    </button>
                </li>
            }
        </For>
    </main>
    ;
}
