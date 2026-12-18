extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    let first = fetchNumber(id);
    let sibling = fetchNumber(id + 1);
    let next = fetchNumber(first);
    return next + sibling;
}
