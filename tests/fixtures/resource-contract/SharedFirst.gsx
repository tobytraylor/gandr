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
    let secondValue = shared::read(second);
    let firstValue = shared::read(first);
    return <p>{secondValue}:{firstValue}</p>;
}
