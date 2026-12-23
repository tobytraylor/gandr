import helper from "./helper";
import http from "./http";

resource R {
    issuer http::open() -> R;
    consume http::read(R) -> i64;
    cleanup http::close(R) -> bool;
}

fn App() {
    let body = http::open();
    let value = http::read(body);
    return
    <p>{value}</p>
    ;
}
