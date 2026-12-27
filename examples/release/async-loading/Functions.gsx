extern async fn fetchNumber(id: i64) -> i64;
async fn loadPair(id: i64) -> i64 {
    let first = fetchNumber(id);
    let second = fetchNumber(id + 1);
    return first + second;
}
