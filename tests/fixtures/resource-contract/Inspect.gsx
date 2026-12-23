import inspect_http from "./inspect_http";

resource ResponseBody {
    issuer inspect_http::response_body() -> ResponseBody;
    inspect inspect_http::length(ResponseBody) -> i64;
    consume inspect_http::read(ResponseBody) -> i64;
    cleanup inspect_http::close(ResponseBody) -> bool;
}

fn App() {
    let body = inspect_http::response_body();
    let alias = body;
    let size = inspect_http::length(alias);
    let size_again = inspect_http::length(body);
    let value = inspect_http::read(body);
    return
    <p>{size}:{size_again}:{value}</p>
    ;
}
