extern async fn fetchNumber(id: i64) -> i64;

async fn readMetric(id: i64) -> i64 {
    return fetchNumber(id);
}
