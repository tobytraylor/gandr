// Independent binding dependencies: keyed equality, general predicates and branches.
struct Item { key: i64, title: string, hidden: string, ready: bool }
fn itemKey(item: Item) -> i64 { return item.key; }
fn App() {
    signal items: Item[>..] = [];
    signal chosen = 99;
    signal alternate = 99;
    signal expanded = false;
    signal broad = 0;
    signal unrelated = 0;
    return (
        <section>
            <button
                id="seed"
                onClick={() => update(items) { draft => seedItems(draft); }}
            >Seed</button>
            <button id="zero" onClick={() => chosen = 0}>Zero</button>
            <button id="negative" onClick={() => chosen = -4}>Negative</button>
            <button id="missing" onClick={() => chosen = 500}>Missing</button>
            <button
                id="alternate"
                onClick={() => alternate = 0}
            >Alternate</button>
            <button
                id="expand"
                onClick={() => expanded = !expanded}
            >Expand</button>
            <button id="broad" onClick={() => broad = 100}>Broad</button>
            <button
                id="unrelated"
                onClick={() => unrelated = unrelated + 1}
            >Unrelated</button>
            <button
                id="edit"
                onClick={() => update(items) { draft => editItems(draft); }}
            >Edit</button>
            <button
                id="invalid"
                onClick={
                    () => update(items) { draft => duplicateItems(draft); }
                }
            >Invalid</button>
            <button
                id="rekey"
                onClick={() => update(items) { draft => rekeyItems(draft); }}
            >Rekey</button>
            <button
                id="snapshot"
                onClick={
                    () => {
                        update(items) {
                            draft => appendSnapshot(draft, items.len);
                        };
                        update(items) {
                            draft => markSnapshot(draft, items.len);
                        };
                    }
                }
            >Committed snapshot</button>
            <p id="unrelated-value">{unrelated}</p>
            <ul>
                <For each={items} keyed={itemKey}>
                    {
                        item =>
                        <li
                            title={chosen == item.key ? "active": "idle"}
                            class={item.key != alternate ? "outside": "inside"}
                        >
                            <span
                                class="label"
                            >{expanded ? item.title: item.hidden}</span>
                            <span
                                class="predicate"
                            >{item.key < broad ? "before": "after"}</span>
                            <span class="count">{items.len + item.key}</span>
                            <button
                                disabled={expanded ? item.ready: false}
                                onClick={() => chosen = item.key}
                            >Choose</button>
                            <input value="retained" />
                        </li>
                    }
                </For>
            </ul>
        </section>
    );
}
