extern async fn fetchRow(id: i64) -> i64;

async fn load(id: i64) -> i64 {
    let value = await fetchRow(id);
    var ticks = 0;
    for i in 5000 { ticks += 1; }
    return value;
}
