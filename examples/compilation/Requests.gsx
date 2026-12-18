// Canonical async request pipeline for the compilation comparison.
extern async fn fetchNumber(id: i64) -> i64;

async fn loadPair(id: i64) -> i64 {
    let first = fetchNumber(id);
    let second = fetchNumber(id + 1);
    return (first + second) * 2;
}

async fn App(id: i64) -> i64 {
    return loadPair(id);
}
