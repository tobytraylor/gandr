import http from "./http";
resource ResponseBody {
    issuer http::response_body() -> ResponseBody;
    consume http::read(ResponseBody) -> i64;
    cleanup http::close(ResponseBody) -> bool;
}
fn App() {
    let body = http::response_body();
    let text = http::read(body);
    signal count = 0;
    return <button onClick={() => count = count + 1}>{text}</button>;
}
