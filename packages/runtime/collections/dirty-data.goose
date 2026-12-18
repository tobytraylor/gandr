fn dirtySeed(draft: Entry[>..]&) {
    draft.clear();
    for i in 48 { draft.push(Entry { key: 1000 + i, title: gx_collection::text("initial"), score: 0, ready: false }); }
}
fn dirtyEdit(row: Entry&) { row.score++; row.ready = !row.ready; row.title = gx_collection::text("日本語"); }
fn dirtySubset(draft: Entry[>..]&) {
    // Deliberately unsorted, repeated and non-periodic. Calls borrow row fields.
    for index in [31, 2, 17, 2] { dirtyEdit(draft[index]); }
    let key = draft[17].key;
    draft[17] = Entry { key: key, title: gx_collection::text("replacement"), score: draft[17].score, ready: true };
}
var dirty_round: i64 = 0;
fn dirtyRandom(draft: Entry[>..]&) {
    // Reproducible changing subsets with duplicate indices, for a JS model oracle.
    dirty_round++;
    for i in 9 { dirtyEdit(draft[(dirty_round * 13 + i * i * 7) % draft.len]); }
}
fn dirtyNoop(draft: Entry[>..]&) { for &row in draft { row.score++; row.score--; } }
fn dirtyInvalid(draft: Entry[>..]&) { draft[0].key = draft[1].key; draft[47].title = gx_collection::text("discarded"); }
fn dirtyMove(draft: Entry[>..]&) { swap(draft[0], draft[47]); dirtyEdit(draft[12]); }
fn dirtyRebuild(draft: Entry[>..]&) { dirtySeed(draft); for &row in draft { row.score = 42; } }
fn dirtyText(draft: Entry[>..]&) { for index in [1, 35] { draft[index].title = gx_collection::text("INITIAL"); } }
fn dirtyBool(draft: Entry[>..]&) { for index in [3, 44] { draft[index].ready = !draft[index].ready; } }
fn dirtyDense(draft: Entry[>..]&) { for &row in draft { row.score++; } }
fn dirtyCluster(draft: Entry[>..]&) { for i in 32 { draft[(i * 5) % 48].score++; } }
fn dirtyLongText(draft: Entry[>..]&) { let bytes: u8[256] = ['x'; 256]; draft[0].title = gx_collection::text(bytes); }
fn dirtyTailText(draft: Entry[>..]&) { draft[0].title.bytes[255] = 'y'; }
