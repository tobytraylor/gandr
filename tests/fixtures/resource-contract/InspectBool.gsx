import inspect_http from "./inspect_http";

resource ResponseBody {
    issuer inspect_http::response_body() -> ResponseBody;
    inspect inspect_http::valid(ResponseBody) -> bool;
    consume inspect_http::read(ResponseBody) -> i64;
    cleanup inspect_http::close(ResponseBody) -> bool;
}

fn App() {
    let body = inspect_http::response_body();
    let valid = inspect_http::valid(body);
    let value = inspect_http::read(body);
    return
    <p>{valid}:{value}</p>
    ;
}
