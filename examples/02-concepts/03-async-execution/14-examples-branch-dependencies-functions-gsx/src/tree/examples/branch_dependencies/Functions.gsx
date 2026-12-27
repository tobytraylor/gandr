extern async fn fetchNumber(id: i64) -> i64;

async fn loadLeft(id: i64) -> i64 {
    let value = fetchNumber(id);
    return value * 10;
}

async fn loadRight(id: i64) -> i64 {
    let value = fetchNumber(id);
    return value * 100;
}
