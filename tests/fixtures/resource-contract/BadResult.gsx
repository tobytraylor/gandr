import http from "./http";
resource ResponseBody {
    issuer http::response_body() -> ResponseBody;
    consume http::read(ResponseBody) -> string;
    cleanup http::close(ResponseBody) -> bool;
}
fn App() { return <p>unsupported</p>; }
