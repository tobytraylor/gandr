import inspect_http from "./inspect_http";

resource SecondBody {
    issuer inspect_http::response_b() -> SecondBody;
    inspect inspect_http::length(SecondBody) -> i64;
    consume inspect_http::read_b(SecondBody) -> i64;
    cleanup inspect_http::close_b(SecondBody) -> bool;
}
resource FirstBody {
    issuer inspect_http::response_a() -> FirstBody;
    inspect inspect_http::length(FirstBody) -> i64;
    consume inspect_http::read_a(FirstBody) -> i64;
    cleanup inspect_http::close_a(FirstBody) -> bool;
}

fn App() {
    let second = inspect_http::response_b();
    let first = inspect_http::response_a();
    let second_size = inspect_http::length(second);
    let first_size = inspect_http::length(first);
    let second_value = inspect_http::read_b(second);
    let first_value = inspect_http::read_a(first);
    return
    <p>{second_size}:{first_size}:{second_value}:{first_value}</p>
    ;
}
