extern async fn fetchNumber(id: i64) -> i64;

fn twice(value: i64) -> i64 {
    return value * 2;
}

async fn App(id: i64) -> i64 {
    let a = twice(fetchNumber(id));
    let b = fetchNumber(id + 1);
    return a + b;
}
