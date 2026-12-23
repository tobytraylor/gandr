extern async fn load(id: i64) -> i64;

async fn predicate(id: i64) -> bool {
    let value = await load(id);
    return value > 0;
}

async fn App(id: i64) -> i64 {
    while predicate(id) {}
    return 42;
}
