import nested_result_helpers from "./nested_result_helpers";

fn Page() {
    let value = nested_result_helpers::makeOuter(7);
    return <p>{nested_result_helpers::score(value)}</p>;
}
