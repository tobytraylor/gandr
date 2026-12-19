fn enabled(flag: bool) -> i64 {
    return flag ? 1: 0;
}

async fn App(id: i64) -> i64 {
    return enabled(id > 0);
}
