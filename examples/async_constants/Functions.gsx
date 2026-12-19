extern async fn fetchNumber(id: i64) -> i64;

async fn loadSettings(id: i64, enabled: bool) -> i64 {
    let value = fetchNumber(id);
    return enabled ? value: 0;
}
