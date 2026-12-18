extern async fn fetchNumber(id: i64) -> i64;

fn add(left: i64, right: i64) -> i64 {
    return left + right;
}

async fn App(id: i64) -> i64 {
    return add(fetchNumber(id), fetchNumber(id + 1));
}
