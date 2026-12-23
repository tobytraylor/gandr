import shared from "./shared";

resource FirstBody {
    issuer shared::first() -> FirstBody;
    consume shared::read(FirstBody) -> i64;
    cleanup shared::close(FirstBody) -> bool;
}
resource SecondBody {
    issuer shared::second() -> SecondBody;
    consume shared::read(SecondBody) -> i64;
    cleanup shared::close(SecondBody) -> bool;
}

fn App() {
    let first = shared::first();
    let second = shared::second();
    let value = shared::read(second);
    return <p>{value}</p>;
}
