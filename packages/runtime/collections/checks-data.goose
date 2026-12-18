fn readyValue(value: bool) -> bool { return value; }
fn seedEntries(draft: Entry[>..]&) {
    draft.clear();
    draft.push(Entry { key: 0, title: gx_collection::text("zero"), ready: true });
    draft.push(Entry { key: -4, title: gx_collection::text("<日本語 & café>"), ready: false });
    draft.push(Entry { key: 99, title: gx_collection::text("last"), ready: true });
}
fn reverseEntries(draft: Entry[>..]&) { swap(draft[0], draft[2]); }
fn editEntry(draft: Entry[>..]&) { draft[1].title = gx_collection::text("valid prior draft"); }
fn duplicateEntry(draft: Entry[>..]&) { draft[2].key = draft[1].key; }
fn removeEntry(draft: Entry[>..]&, key: i64) {
    for item, i in draft {
        if item.key != key { continue; }
        for j in draft.len - i - 1 { draft[i + j] = draft[i + j + 1]; }
        draft.resize(draft.len - 1); return;
    }
}
// Fresh runs cross the insertion batch limit, with retained/moved rows between.
fn mixedEntries(draft: Entry[>..]&) {
    let first = draft[0]; let second = draft[1]; draft.clear();
    for i in 130 { draft.push(Entry { key: 1000 + i, title: gx_collection::text("<added & café>"), ready: true }); }
    draft.push(second);
    for i in 129 { draft.push(Entry { key: 2000 + i, title: gx_collection::text("middle"), ready: false }); }
    draft.push(first);
    for i in 2 { draft.push(Entry { key: 3000 + i, title: gx_collection::text("tail"), ready: true }); }
}

fn toggleEntries(draft: Entry[>..]&) { for &entry in draft { entry.ready = !entry.ready; } }
