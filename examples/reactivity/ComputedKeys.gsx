// B010 bounded computed integer keyed identity.
struct Identity {
    group: i64,
    rank: i64,
}

struct Row {
    identity: Identity,
    label: string,
    value: i64,
}

fn rowKey(row: Row) -> i64 {
    return row.identity.group * -100 + row.identity.rank * 2 - 1;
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

fn RowsView(rows: Row[>..]) {
    return (
        <ul>
            <For
                each={rows}
                keyed={rowKey}
                fallback={
                    <li class="empty">No users yet</li>
                }
            >
                {row =>
                    <RowView row={row} />
                }
            </For>
        </ul>
    );
}

fn ForwardedRows(rows: Row[>..]) {
    return
    <RowsView rows={rows} />
    ;
}

fn App() {
    signal rows = [
        Row {
            identity: Identity { group: 1, rank: 2 },
            label: "Ada",
            value: 10
        },
        Row {
            identity: Identity { group: 2, rank: 3 },
            label: "Grace",
            value: 20
        },
    ];
    return (
        <section>
            <button onClick={() => rows = [rows[1], rows[0]]}>Reverse</button>
            <button onClick={
                () => rows = [
                    Row {
                        identity: Identity { group: 2, rank: 52 },
                        label: "Ada updated",
                        value: 99
                    },
                    rows[1]
                ]
            }>Same key update</button>
            <button onClick={
                () => rows = [
                    Row {
                        identity: Identity { group: 9, rank: 9 },
                        label: "Ada remounted",
                        value: 77
                    },
                    rows[1]
                ]
            }>Change key</button>
            <button onClick={
                () => rows = [
                    Row {
                        identity: Identity { group: 1, rank: 2 },
                        label: "Ada duplicate",
                        value: 11
                    },
                    Row {
                        identity: Identity { group: 2, rank: 52 },
                        label: "Grace duplicate",
                        value: 22
                    }
                ]
            }>Duplicate key</button>
            <button onClick={() => rows = []}>Clear</button>
            <button onClick={
                () => rows = [
                    Row {
                        identity: Identity { group: 1, rank: 2 },
                        label: "Ada",
                        value: 10
                    },
                    Row {
                        identity: Identity { group: 2, rank: 3 },
                        label: "Grace",
                        value: 20
                    }
                ]
            }>Reset</button>
            <ForwardedRows rows={rows} />
        </section>
    );
}
