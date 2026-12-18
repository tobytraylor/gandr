extern async fn readNumber(id: i64) -> i64;
async fn helper(id: i64) -> i64 { return readNumber(id); }
async fn App(id: i64) -> i64 {
    let first = helper(id);
    let second = helper(id + 1);
    return first + second;
}
