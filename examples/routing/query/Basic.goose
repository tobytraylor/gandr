// Read typed route state, update the keys owned by this route, and serialize it.
import std;
import query from "../../../packages/routing/query";
import url from "../../../packages/routing/query/third_party/goose-url";
import text from "../../../packages/runtime/tasks/third_party/goose_text";

struct ProductSearch {
    page: i64 = 1,
    filter: u8[..query::MAX_VALUE_BYTES] = ""
}

fn main() {
    var params = query::parse("page=2&filter=東京+duck&view=grid");
    var search = default<ProductSearch>();
    let read = query::read_record(params, search);
    assert(read.state == query::ReadState.Valid);
    search.page++;
    search.filter = "東京+duck";
    assert(query::write_record(params, search));
    print(query::serialize(params));
}
