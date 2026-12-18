extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    let unused = fetchNumber(id);
    let used = fetchNumber(id + 1);
    return used;
}
