extern async fn fetchNumber(id: i64) -> i64;

async fn loadValue(id: i64) -> i64 {
    let remote = fetchNumber(id);
    return remote;
}
