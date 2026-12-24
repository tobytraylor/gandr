extern async fn fetchNumber(id: i64) -> i64;

async fn submitAmount(value: string) -> i64 {
    return await fetchNumber(value.len);
}
