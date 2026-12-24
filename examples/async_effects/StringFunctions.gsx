extern async fn fetchNumber(id: i64) -> i64;

async fn loadLabel(id: i64) -> string {
    let value = fetchNumber(id);
    if value == 10 { return "π 🪿"; }
    if value == 11 { return "changed π"; }
    if value == 12 {
        return "🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿🪿";
    }
    if value == 13 { return ""; }
    return "ready";
}
