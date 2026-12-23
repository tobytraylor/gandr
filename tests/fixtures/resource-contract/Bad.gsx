import http from "./http";
resource ResponseBody {
    issuer http::response_body() -> ResponseBody;
    consume http::read(ResponseBody) -> i64;
    cleanup http::close(ResponseBody) -> bool;
}
fn App() {
    let body = http::response_body();
    let alias = body;
    let first = http::read(alias);
    let second = http::read(body);
    return <p>{second}</p>;
}
