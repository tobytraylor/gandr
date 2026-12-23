extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    var value = await fetchNumber(id);
    let saved = value;
    let other = await fetchNumber(id + 1);
    value += other;
    return saved + value;
}
