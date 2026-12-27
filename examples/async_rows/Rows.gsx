struct RowUser { id: i64, input: i64, label: i64 }

fn rowKey(user: RowUser) -> i64 { return user.id; }

fn Failure(error: FailureInfo, reset: fn()) {
    return
    <div class="row-error" role="alert">
        <p class="message">{error.message}</p>
        <span class="category">{error.category}</span>
        <span class="code">{error.code}</span>
        <button class="retry" onClick={() => reset()}>Retry</button>
    </div>
    ;
}

fn Panel(user: RowUser) {
    signal result = load(user.input);
    signal local = 0;
    signal doubled = local * 2;
    signal weighted = result + local;
    signal setupRuns = 0;
    signal setupSeen = -1;
    signal afterFlush = -1;
    signal afterSettled = -1;
    onSettled() { setupRuns += 1; setupSeen = result; }
    fn lifecycle() {
        local += 1;
        onFlush() { afterFlush = local; }
        onSettled() { afterSettled = result; }
    }
    effect(doubled) { value => print(value); }
    effect(weighted) {
        value =>
        let subscription = subscribe(value);
        cleanup(subscription) { handle => unsubscribe(handle, value); }
    }
    return
    <section>
        <span>{user.label}</span>
        <span class="request-input">{user.input}</span>
        <small class="setup">{setupRuns}</small>
        <small class="setup-seen">{setupSeen}</small>
        <small class="after-flush">{afterFlush}</small>
        <small class="after-settled">{afterSettled}</small>
        <span class="local">{local}</span>
        <span class="doubled">{doubled}</span>
        <Loading fallback={
            <span class="loading">Loading...</span>
        }>
            <span class="result">{result}</span>
        </Loading>
        <button class="refresh" onClick={() => refresh(result)}>Refresh</button>
        <button class="local-inc" onClick={() => local++}>Increment local</button>
        <button class="lifecycle" onClick={() => lifecycle()}>Lifecycle</button>
    </section>
    ;
}

fn Row(user: RowUser) {
    return
    <li title={user.id}>
        <Errored fallback={Failure}>
            <Panel user={user} />
        </Errored>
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
                        draft.push(RowUser { id: 1, input: 1, label: 10 });
                        draft.push(RowUser { id: 2, input: 2, label: 20 });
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
                                draft[i] = RowUser {
                                    id: 2,
                                    input: draft[i].input,
                                    label: 22
                                };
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
                        draft.push(RowUser { id: 1, input: 1, label: 11 });
                    }
                }
            }
        >Reinsert first</button>
        <button
            id="add3"
            onClick={
                () => update(users) {
                    draft => {
                        draft.push(RowUser { id: 3, input: 3, label: 30 });
                    }
                }
            }
        >Add third</button>
        <button
            id="input1"
            onClick={
                () => update(users) {
                    draft => {
                        for i in draft.len {
                            if draft[i].id == 1 { draft[i].input += 1; }
                        }
                    }
                }
            }
        >Change input 1</button>
        <button
            id="input2"
            onClick={
                () => update(users) {
                    draft => {
                        for i in draft.len {
                            if draft[i].id == 2 { draft[i].input += 1; }
                        }
                    }
                }
            }
        >Change input 2</button>
        <For each={users} keyed={rowKey}>
            {user =>
                <Row user={user} />
            }
        </For>
    </main>
    ;
}
