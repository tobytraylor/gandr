// A route can decode typed state once, then update only the key it owns.
// The codec preserves unrelated pairs and uses form URL rules (`+` is space).
import std;
import query from "../../../packages/routing/query";
import url from "../../../packages/routing/query/third_party/goose-url";
import text from "../../../packages/runtime/tasks/third_party/goose_text";

fn main() {
    let parsed = query::parse("page=2&filter=東京+duck&enabled=true&other=%2B&filter=ignored");
    let page = query::i64_value(parsed, "page");
    let enabled = query::bool_value(parsed, "enabled");
    let filter = query::text_value(parsed, "filter");
    assert(page.state == query::ReadState.Valid && page.value == 2);
    assert(enabled.state == query::ReadState.Valid && enabled.value);
    assert(filter.state == query::ReadState.Duplicate && filter.value == "東京 duck");
    let max_params = query::parse("n=9223372036854775807");
    let overflow_params = query::parse("n=9223372036854775808");
    let maximum = query::i64_value(max_params, "n");
    let overflow = query::i64_value(overflow_params, "n");
    assert(maximum.state == query::ReadState.Valid && maximum.value == 9223372036854775807);
    assert(overflow.state == query::ReadState.Invalid);
    assert(query::set_i64(parsed, "page", 3));
    assert(query::set_i64(parsed, "minimum", -9223372036854775807 - 1));
    assert(query::set_text(parsed, "filter", "東京+duck"));
    print(query::serialize(parsed));
}
