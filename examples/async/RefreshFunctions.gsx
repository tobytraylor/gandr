extern async fn fetchNumber(id: i64) -> i64;

async fn loadDefaults() -> i64 {
    let value = fetchNumber(9);
    return value;
}

async fn loadPair(id: i64) -> i64 {
    let first = fetchNumber(id);
    let second = fetchNumber(id + 1);
    return first + second;
}
