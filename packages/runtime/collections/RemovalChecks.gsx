// A list shares its parent with static controls; clear must preserve those nodes.
struct Entry { key: i64, title: string }
fn entryKey(entry: Entry) -> i64 { return entry.key; }
fn App() {
    signal items: Entry[>..] = [];
    return (
        <section>
            <button
                id="seed-removal"
                onClick={() => update(items) { draft => seedRemoval(draft); }}
            >Seed</button>
            <button
                id="remove-runs"
                onClick={() => update(items) { draft => retainRemoval(draft); }}
            >Keep four</button>
            <button
                id="clear-removal"
                onClick={() => update(items) { draft => draft.clear(); }}
            >Clear</button>
            <p id="removal-size">{items.len}</p>
            <ul>
                <li>
                    <input id="static-before" value="before" />
                </li>
                <For each={items} keyed={entryKey}>
                    {
                        entry =>
                        <li title={entry.key}>
                            <input value="row state" />
                            <span>{entry.title}</span>
                            <button
                                onClick={
                                    () => update(items) {
                                        draft => removeRemoval(draft, entry.key);
                                    }
                                }
                            >Remove</button>
                        </li>
                    }
                </For>
                <li>
                    <input id="static-after" value="after" />
                </li>
            </ul>
        </section>
    );
}
