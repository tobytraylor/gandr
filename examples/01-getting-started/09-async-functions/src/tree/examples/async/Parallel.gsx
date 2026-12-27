// Scalar async functions shared by standalone and component examples.
extern async fn fetchNumber(id: i64) -> i64;

fn twice(value: i64) -> i64 {
    return value * 2;
}

async fn loadPair(id: i64) -> i64 {
    let first = fetchNumber(id);
    let second = fetchNumber(id + 1);
    return twice(first + second);
}

async fn App(id: i64) -> i64 {
    let pair = loadPair(id);
    let extra = fetchNumber(id + 2);
    return pair + extra;
}
