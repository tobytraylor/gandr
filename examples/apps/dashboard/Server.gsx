// This entire input is native-only. Only the server declaration is public.
extern async fn backendNumber(id: i64) -> i64;
fn privateAdjustment(value: i64) -> i64 { return value + 17; }
server async fn readValue(id: i64) -> i64 {
    let value = backendNumber(id);
    return privateAdjustment(value);
}

// String inputs are owned across suspension and strictly decoded by the RPC.
server async fn metricByName(query: string) -> i64 {
    if query == "revenue" { return readValue(3); }
    if query == "orders" { return readValue(13); }
    if query == "visitors" { return readValue(23); }
    if query == "inventory" { return readValue(33); }
    return 0;
}
