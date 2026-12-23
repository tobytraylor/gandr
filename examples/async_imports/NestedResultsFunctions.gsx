import nested_result_helpers from "./nested_result_helpers";

extern async fn fetchNumber(id: i64) -> i64;

async fn loadNested(id: i64) -> nested_result_helpers::Outer {
    let raw = await fetchNumber(id);
    return nested_result_helpers::makeOuter(raw);
}
