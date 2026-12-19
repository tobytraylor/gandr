extern async fn fetchNumber(id: i64) -> i64;

async fn submittedLength(query: string) -> i64 {
    return fetchNumber(query.len);
}
