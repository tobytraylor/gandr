fn seedRemoval(draft: Entry[>..]&) {
    draft.clear();
    for i in 260 { draft.push(Entry { key: i, title: gx_collection::text("row") }); }
}
fn retainRemoval(draft: Entry[>..]&) {
    var count: i64 = 0;
    for entry in draft {
        if entry.key == 0 || entry.key == 1 || entry.key == 130 || entry.key == 259 { draft[count] = entry; count++; }
    }
    draft.resize(count);
}
fn removeRemoval(draft: Entry[>..]&, key: i64) {
    var count: i64 = 0;
    for entry in draft { if entry.key != key { draft[count] = entry; count++; } }
    draft.resize(count);
}
