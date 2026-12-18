extern async fn backendNumber(id: i64) -> i64;
fn bytes(query: string) -> i64 { return query.len; }
server async fn score(query: string) -> i64 {
    let n = backendNumber(7);
    return bytes(query) + n;
}
server async fn same(a: string, b: string, flag: bool, id: i64) -> bool {
    let waited = backendNumber(id);
    return flag && a == b;
}
server async fn echoText(query: string) -> string {
    let waited = backendNumber(7);
    return query;
}
server async fn four(a: string, b: string, c: string, d: string) -> i64 {
    return a.len + b.len + c.len + d.len;
}
