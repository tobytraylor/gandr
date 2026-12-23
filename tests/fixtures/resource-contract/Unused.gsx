import http from "./http";
resource UnusedBody {
    issuer http::response_body() -> UnusedBody;
    consume http::read(UnusedBody) -> i64;
    cleanup http::close(UnusedBody) -> bool;
}
fn App() { return <p>no resource acquisition</p>; }
