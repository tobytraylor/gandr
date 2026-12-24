extern async fn fetchValue(id: i64) -> i64;

async fn load(id: i64) -> i64 {
    let value = fetchValue(id);
    return value;
}
