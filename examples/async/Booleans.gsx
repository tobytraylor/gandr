extern async fn fetchNumber(id: i64) -> i64;

fn both(a: bool, b: bool) -> bool {
    return a && b;
}

async fn check(value: i64, minimum: i64, enabled: bool) -> bool {
    let fetched = fetchNumber(value);
    return enabled && fetched >= minimum;
}

async fn constant(flag: bool) -> bool {
    return flag;
}

async fn choose(flag: bool) -> i64 {
    return flag ? 7: 9;
}

async fn App(id: i64) -> bool {
    let first = check(id, 10, true);
    let second = check(id + 1, 100, true);
    print(first);
    return both(first, !second);
}
