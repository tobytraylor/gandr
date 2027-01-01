// A route can decode typed state once, then update only the key it owns.
// The codec preserves unrelated pairs and uses form URL rules (`+` is space).
import std;
import query from "../../../packages/routing/query";
import url from "../../../packages/routing/query/third_party/goose-url";
import text from "../../../packages/runtime/tasks/third_party/goose_text";

struct ProductSearch { page: i64 = 1, filter: u8[..query::MAX_VALUE_BYTES] = "", inStock: bool }

fn check_search_record() {
    var search = default<ProductSearch>();
    let defaults = query::parse("inStock=true&extra=keep");
    let found = query::read_record(defaults, search);
    assert(found.state == query::ReadState.Valid);
    assert(search.page == 1 && search.inStock && search.filter.len == 0);

    let missing_input = query::parse("page=2");
    let missing = query::read_record(missing_input, search);
    assert(missing.state == query::ReadState.Missing && missing.field == "inStock");
    let invalid_input = query::parse("page=two&inStock=false");
    let invalid = query::read_record(invalid_input, search);
    assert(invalid.state == query::ReadState.Invalid && invalid.field == "page");
    let duplicate_input = query::parse("page=3&inStock=false&filter=one&filter=two");
    let duplicate = query::read_record(duplicate_input, search);
    assert(duplicate.state == query::ReadState.Duplicate && duplicate.field == "filter");
    let malformed_input = query::parse("page=3&filter=%GG");
    let malformed = query::read_record(malformed_input, search);
    assert(malformed.state == query::ReadState.Invalid && malformed.field.len == 0);
    assert(search.page == 1 && search.inStock && search.filter.len == 0);

    var params = query::parse("page=2&filter=東京+duck&extra=keep&inStock=false");
    let decoded = query::read_record(params, search);
    assert(decoded.state == query::ReadState.Valid);
    assert(search.page == 2 && search.filter == "東京 duck" && !search.inStock);
    search.page = 3;
    search.inStock = true;
    assert(query::write_record(params, search));
    let before = query::serialize(params);
    assert(before == "page=3&filter=%E6%9D%B1%E4%BA%AC+duck&extra=keep&inStock=true");

    search.page = 4;
    search.filter = [255];
    assert(!query::write_record(params, search));
    assert(query::serialize(params) == before);
}

fn main() {
    check_search_record();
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
