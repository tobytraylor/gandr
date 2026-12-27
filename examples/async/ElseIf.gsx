extern async fn fetchNumber(id: i64) -> i64;

fn bucket(value: i64) -> i64 {
    if value < 0 { return 10; }
    else if value == 0 { return 20; }
    else if value < 10 { return 30; }
    else { return 40; }
}

async fn App(id: i64) -> i64 {
    let value = await fetchNumber(id);
    var result = bucket(value);
    if value < 0 { result += 1; }
    else if value == 0 { result += await fetchNumber(100); }
    else if value < 10 {
        let extra = await fetchNumber(200);
        result += extra;
    } else { result += await fetchNumber(300); }
    return result;
}
