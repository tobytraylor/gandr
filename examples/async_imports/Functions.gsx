import helpers from "./helpers";

extern async fn fetchNumber(id: i64) -> i64;

async fn loadAdjusted(id: i64) -> i64 {
    let raw = await fetchNumber(id);
    return helpers::adjust(raw);
}
