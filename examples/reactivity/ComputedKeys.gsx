// B010 bounded computed integer keyed identity.
struct Row {
    group: i64,
    rank: i64,
    label: string,
    value: i64,
}

fn rowKey(row: Row) -> i64 {
    return row.group * -100 + row.rank * 2 - 1;
}

fn RowView(row: Row) {
    signal clicks = 0;
    return (
        <li>
            <strong>{row.label}</strong>
            <span>{row.value}</span>
            <button onClick={() => clicks++}>Clicks: {clicks}</button>
        </li>
    );
}

fn App() {
    signal rows = [
        Row { group: 1, rank: 2, label: "Ada", value: 10 },
        Row { group: 2, rank: 3, label: "Grace", value: 20 },
    ];
    return (
        <section>
            <button onClick={() => rows = [rows[1], rows[0]]}>Reverse</button>
            <button onClick={
                () => rows = [
                    Row { group: 2, rank: 52, label: "Ada updated", value: 99 },
                    rows[1]
                ]
            }>Same key update</button>
            <button onClick={
                () => rows = [
                    Row { group: 9, rank: 9, label: "Ada remounted", value: 77 },
                    rows[1]
                ]
            }>Change key</button>
            <button onClick={
                () => rows = [
                    Row { group: 1, rank: 2, label: "Ada duplicate", value: 11 },
                    Row {
                        group: 2,
                        rank: 52,
                        label: "Grace duplicate",
                        value: 22
                    }
                ]
            }>Duplicate key</button>
            <ul>
                <For each={rows} keyed={rowKey}>
                    {row =>
                        <RowView row={row} />
                    }
                </For>
            </ul>
        </section>
    );
}
