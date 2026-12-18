// Independent schema/markup fixture for the general collection compiler/runtime.
struct Entry { key: i64, title: string, ready: bool }
fn entryKey(entry: Entry) -> i64 { return entry.key; }
fn EntryView(value: Entry) {
    return (
        <div title={value.key}>Before <em>static</em>
            <strong>{value.title}</strong> after <input value="keep me" />
            <button
                class="row-ready"
                disabled={readyValue(value.ready)}
            >Ready</button>
        </div>
    );
}
fn App() {
    signal items: Entry[>..] = [];
    signal continued = false;
    return (
        <section>
            <button
                id="seed"
                onClick={() => update(items) { draft => seedEntries(draft); }}
            >Seed</button>
            <button
                id="reverse"
                onClick={
                    () => update(items) { draft => reverseEntries(draft); }
                }
            >Reverse</button>
            <button
                id="toggle"
                onClick={() => update(items) { draft => toggleEntries(draft); }}
            >Toggle ready</button>
            <button
                id="mixed"
                onClick={() => update(items) { draft => mixedEntries(draft); }}
            >Mixed insertion runs</button>
            <button
                id="invalid"
                onClick={
                    () => {
                        update(items) { draft => editEntry(draft); };
                        update(items) { draft => duplicateEntry(draft); };
                        continued = true;
                    }
                }
            >Reject only invalid draft</button>
            <p id="continued">{continued}</p>
            <p id="size">{items.len}</p>
            <button
                id="boolean"
                disabled={continued}
            >Conditional boolean attribute</button>
            <ul>
                <For each={items} keyed={entryKey}>
                    {
                        entry =>
                        <li title={entry.key}>
                            <EntryView value={entry} />
                            <button
                                onClick={
                                    () => {
                                        update(items) {
                                            draft => removeEntry(
                                                draft,
                                                entry.key
                                            );
                                        };
                                        flush();
                                        continued = true;
                                    }
                                }
                            >Remove and flush</button>
                        </li>
                    }
                </For>
            </ul>
        </section>
    );
}
