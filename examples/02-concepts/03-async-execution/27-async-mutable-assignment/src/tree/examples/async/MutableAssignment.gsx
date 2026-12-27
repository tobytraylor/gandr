// Ordinary `=` replacement is bounded to mutable i64/bool cells.
extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    var value = 0;
    value = await fetchNumber(id);
    let snapshot = value;
    var ready = false;
    ready = true;
    let next = await fetchNumber(id + 1);
    value = next;
    if ready { return snapshot + value; }
    return 0;
}

async fn loopReplace(id: i64) -> i64 {
    var total = 0;
    for i in 2 {
        var current = 0;
        current = await fetchNumber(id + i + current);
        total = await fetchNumber(id + i + 10) + total;
    }
    return total;
}

async fn boolValue(id: i64) -> bool {
    let value = await fetchNumber(id);
    return value != 0;
}

async fn boolReplace(id: i64) -> i64 {
    var ready = true;
    ready = await boolValue(id);
    if ready { return 1; }
    return 0;
}

async fn plusEquals(id: i64) -> i64 {
    var total = 0;
    total += fetchNumber(id);
    return total;
}
