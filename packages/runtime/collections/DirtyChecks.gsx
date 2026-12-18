// Dirty discovery must work for arbitrary helpers/subsets, not a fixed stride.
struct Entry { key: i64, title: string, score: i64, ready: bool }
fn entryKey(entry: Entry) -> i64 { return entry.key; }
fn App() {
    signal items: Entry[>..] = [];
    signal chosen = 999;
    return (
        <section>
            <button
                id="seed"
                onClick={() => update(items) { draft => dirtySeed(draft); }}
            >Seed</button>
            <button
                id="subset"
                onClick={() => update(items) { draft => dirtySubset(draft); }}
            >Arbitrary subset</button>
            <button
                id="random"
                onClick={() => update(items) { draft => dirtyRandom(draft); }}
            >Changing subset</button>
            <button
                id="noop"
                onClick={() => update(items) { draft => dirtyNoop(draft); }}
            >Net zero</button>
            <button
                id="reject"
                onClick={
                    () => {
                        update(items) { draft => dirtySubset(draft); };
                        update(items) { draft => dirtyInvalid(draft); };
                    }
                }
            >Reject second draft</button>
            <button
                id="combined"
                onClick={
                    () => {
                        update(items) { draft => dirtySubset(draft); };
                        chosen = 1047;
                    }
                }
            >Data and selection</button>
            <button
                id="move"
                onClick={() => update(items) { draft => dirtyMove(draft); }}
            >Move and edit</button>
            <button
                id="rebuild"
                onClick={() => update(items) { draft => dirtyRebuild(draft); }}
            >Same keys, new records</button>
            <button
                id="text-only"
                onClick={() => update(items) { draft => dirtyText(draft); }}
            >Text only</button>
            <button
                id="bool-only"
                onClick={() => update(items) { draft => dirtyBool(draft); }}
            >Boolean only</button>
            <button
                id="dense"
                onClick={() => update(items) { draft => dirtyDense(draft); }}
            >Every row</button>
            <button
                id="cluster"
                onClick={() => update(items) { draft => dirtyCluster(draft); }}
            >Dense subset</button>
            <button
                id="long-text"
                onClick={() => update(items) { draft => dirtyLongText(draft); }}
            >Maximum text</button>
            <button
                id="tail-text"
                onClick={() => update(items) { draft => dirtyTailText(draft); }}
            >Last byte</button>
            <ul>
                <For each={items} keyed={entryKey}>
                    {
                        entry =>
                        <li
                            title={entry.key}
                            class={chosen == entry.key ? "chosen": "idle"}
                        >
                            <strong>{entry.title}</strong>
                            <span>{entry.score}</span>
                            <button disabled={entry.ready}>Ready</button>
                            <input value="retained" />
                        </li>
                    }
                </For>
            </ul>
        </section>
    );
}
