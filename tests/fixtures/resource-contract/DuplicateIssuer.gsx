import http from "./http";

resource FirstBody {
    issuer http::response_body() -> FirstBody;
    consume http::read(FirstBody) -> i64;
    cleanup http::close(FirstBody) -> bool;
}

resource SecondBody {
    issuer http::response_body() -> SecondBody;
    consume http::read(SecondBody) -> i64;
    cleanup http::close(SecondBody) -> bool;
}

fn App() { return <p>ambiguous issuer</p>; }
