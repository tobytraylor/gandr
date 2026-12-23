import http from "./http";
resource ResponseBody {
    issuer http::response_body() -> ResponseBody;
    consume http::read(ResponseBody) -> i64;
    cleanup http::close(ResponseBody) -> bool;
}
fn App() {
    let body = http::response_body();
    return <p>abandoned</p>;
}
