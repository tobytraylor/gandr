fn seedItems(draft: Item[>..]&) {
    draft.clear();
    draft.push(Item { key: 0, title: gx_collection::text("zero"), hidden: gx_collection::text("hidden"), ready: true });
    draft.push(Item { key: -4, title: gx_collection::text("negative"), hidden: gx_collection::text("hidden"), ready: false });
    draft.push(Item { key: 99, title: gx_collection::text("last"), hidden: gx_collection::text("hidden"), ready: true });
}
fn editItems(draft: Item[>..]&) { draft[0].title = gx_collection::text("changed 日本語"); draft[0].ready = false; }
fn duplicateItems(draft: Item[>..]&) { draft[2].key = draft[0].key; }
fn rekeyItems(draft: Item[>..]&) { draft[0].key = 7; }
fn appendSnapshot(draft: Item[>..]&, committed_count: i64) {
    draft.push(Item { key: 1000 + committed_count, title: gx_collection::text("appended"), hidden: gx_collection::text("hidden"), ready: false });
}
fn markSnapshot(draft: Item[>..]&, committed_count: i64) {
    assert(draft.len == 4 && committed_count == 3);
    draft[0].title = gx_collection::text("committed snapshot");
}
