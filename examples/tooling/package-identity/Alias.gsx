import http from "./http";
import other from "./helper/helper.goose";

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
