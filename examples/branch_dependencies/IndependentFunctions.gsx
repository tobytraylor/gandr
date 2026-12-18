extern async fn fetchNumber(id: i64) -> i64;

async fn loadLeft(id: i64) -> i64 {
    let value = fetchNumber(id);
    return value * 10;
}

async fn loadRight(id: i64) -> i64 {
    let value = fetchNumber(id);
    return value * 100;
}

async fn loadPrimaryStock(id: i64) -> i64 {
    let value = fetchNumber(id);
    return value * 1000;
}

async fn loadBackupStock(id: i64) -> i64 {
    let value = fetchNumber(id);
    return value * 10000;
}
