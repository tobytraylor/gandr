extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    let condition = fetchNumber(id);
    if condition > 0 {
        return fetchNumber(id + 1);
    }
    return fetchNumber(id + 2);
}
