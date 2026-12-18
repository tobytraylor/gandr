// The source is boolean, while the async result is an ordinary numeric value.
// The existing capability adapter receives the selected value as the request key.
extern async fn fetchNumber(id: i64) -> i64;

async fn loadChecked(enabled: bool) -> i64 {
    let result = fetchNumber(enabled ? 1: 0);
    return result;
}
