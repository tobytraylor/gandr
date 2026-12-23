import inspect_http from "./inspect_http";

resource FirstBody {
    issuer inspect_http::response_a() -> FirstBody;
    inspect inspect_http::length(FirstBody) -> i64;
    consume inspect_http::read_a(FirstBody) -> i64;
    cleanup inspect_http::close_a(FirstBody) -> bool;
}
resource SecondBody {
    issuer inspect_http::response_b() -> SecondBody;
    inspect inspect_http::length(SecondBody) -> i64;
    consume inspect_http::read_b(SecondBody) -> i64;
    cleanup inspect_http::close_b(SecondBody) -> bool;
}

fn App() {
    let first = inspect_http::response_a();
    let second = inspect_http::response_b();
    let first_size = inspect_http::length(first);
    let second_size = inspect_http::length(second);
    let first_value = inspect_http::read_a(first);
    let second_value = inspect_http::read_b(second);
    return
    <p>{first_size}:{second_size}:{first_value}:{second_value}</p>
    ;
}
