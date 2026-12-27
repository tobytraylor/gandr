import many_helpers from "./many_helpers";

extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    let raw = await fetchNumber(id);
    return many_helpers::sum8(raw, 1, 2, 3, 4, 5, 6, 7);
}
