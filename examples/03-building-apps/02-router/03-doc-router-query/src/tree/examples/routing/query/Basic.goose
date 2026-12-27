// Read typed route state, update the keys owned by this route, and serialize it.
import std;
import query from "../../../packages/routing/query";
import url from "../../../packages/routing/query/third_party/goose-url";
import text from "../../../packages/runtime/tasks/third_party/goose_text";

fn main() {
    let params = query::parse("page=2&filter=東京+duck&view=grid");
    let page = query::i64_value(params, "page");
    let filter = query::text_value(params, "filter");
    assert(page.state == query::ReadState.Valid);
    assert(filter.state == query::ReadState.Valid);
    assert(query::set_i64(params, "page", page.value + 1));
    assert(query::set_text(params, "filter", "東京+duck"));
    print(query::serialize(params));
}
