import scalar from "./scalar";

extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    let first = await fetchNumber(id);
    let scored = scalar::score(first);
    let second = await fetchNumber(2);
    return scored + second;
}
