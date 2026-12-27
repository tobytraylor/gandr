import nested_result_helpers from "./nested_result_helpers";

extern async fn fetchNumber(id: i64) -> i64;

// The nested helper result is owned before the second await. The later
// projection therefore reads the same nominal record, not a borrowed foreign
// struct or a refetched value.
async fn App(id: i64) -> i64 {
    let first = await fetchNumber(id);
    let profile = nested_result_helpers::makeOuter(first);
    let second = await fetchNumber(id + 1);
    return nested_result_helpers::score(profile) + second;
}
