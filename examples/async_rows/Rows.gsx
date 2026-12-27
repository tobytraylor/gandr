struct RowUser { id: i64, label: i64 }

fn rowKey(user: RowUser) -> i64 { return user.id; }

fn Row(user: RowUser) {
    signal result = load(user.id);
    return
    <li title={user.id}>
        <span>{user.label}</span>
        <Loading fallback={
            <span class="loading">Loading...</span>
        }>
            <span class="result">{result}</span>
        </Loading>
        <button class="refresh" onClick={() => refresh(result)}>Refresh</button>
    </li>
    ;
}

fn App() {
    signal users: RowUser[>..] = [];
    return
    <main>
        <button
            id="add12"
            onClick={
                () => update(users) {
                    draft => {
                        draft.push(RowUser { id: 1, label: 10 });
                        draft.push(RowUser { id: 2, label: 20 });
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
            id="rename2"
            onClick={
                () => update(users) {
                    draft => {
                        for i in draft.len {
                            if draft[i].id == 2 {
                                draft[i] = RowUser { id: 2, label: 22 };
                            }
                        }
                    }
                }
            }
        >Rename second</button>
        <button
            id="remove1"
            onClick={
                () => update(users) {
                    draft => {
                        for i in draft.len {
                            if draft[i].id == 1 { remove_at(draft, i); break; }
                        }
                    }
                }
            }
        >Remove first</button>
        <button
            id="reinsert1"
            onClick={
                () => update(users) {
                    draft => {
                        draft.push(RowUser { id: 1, label: 11 });
                    }
                }
            }
        >Reinsert first</button>
        <button
            id="add3"
            onClick={
                () => update(users) {
                    draft => {
                        draft.push(RowUser { id: 3, label: 30 });
                    }
                }
            }
        >Add third</button>
        <For each={users} keyed={rowKey}>
            {user =>
                <Row user={user} />
            }
        </For>
    </main>
    ;
}
