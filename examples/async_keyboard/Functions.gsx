extern async fn fetchNumber(id: i64) -> i64;

async fn keyLength(key: string) -> i64 {
    return fetchNumber(key.len);
}
