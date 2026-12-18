extern async fn readNumber(id: i64) -> i64;
fn addOne(value: i64) -> i64 { return value + 1; }
async fn dependent(id: i64) -> i64 {
    let first = readNumber(id);
    let next = readNumber(addOne(first));
    let independent = readNumber(id + 2);
    return next + independent;
}
async fn sequence(id: i64) -> i64 {
    let first = await readNumber(id);
    print(addOne(first));
    let second = readNumber(id + 1);
    return first + second;
}
async fn ownedJoin(id: i64) -> i64 {
    let ignored = readNumber(id);
    let used = readNumber(id + 1);
    return used;
}
async fn selected(id: i64) -> i64 {
    let condition = id > 0 && readNumber(77) > 0;
    return condition ? readNumber(88): readNumber(99);
}
async fn barrier(id: i64) -> i64 {
    let condition = readNumber(id);
    if condition > 0 { await readNumber(50); }
    else { await readNumber(60); }
    let after = readNumber(70);
    return after;
}
async fn App(mode: i64) -> i64 {
    if mode == 0 { return dependent(10); }
    if mode == 1 { return sequence(20); }
    if mode == 2 { return ownedJoin(30); }
    if mode == 3 { return selected(0); }
    if mode == 4 { return barrier(40); }
    return 0;
}
