extern async fn fetchNumber(id: i64) -> i64;

fn sumFour(a: i64, b: i64, c: i64, d: i64) -> i64 {
    return a + b + c + d;
}

async fn combine(a: i64, b: i64, c: i64, d: i64) -> i64 {
    return sumFour(a, b, c, d);
}

async fn waiting(a: i64, b: i64, c: i64, d: i64) -> i64 {
    let value = fetchNumber(a);
    return sumFour(value, b, c, d);
}

async fn App(id: i64) -> i64 {
    let combined = combine(
        fetchNumber(id),
        fetchNumber(id + 1),
        fetchNumber(id + 2),
        fetchNumber(id + 3)
    );
    let ready = combine(id, 2, 3, 4);
    return sumFour(combined, ready, 5, 6);
}
