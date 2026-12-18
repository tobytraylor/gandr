extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    let first = await fetchNumber(id);
    let second = fetchNumber(id + 1);
    return first + second;
}
