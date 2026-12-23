import shared from "./shared";

resource SecondBody {
    issuer shared::second() -> SecondBody;
    consume shared::read(SecondBody) -> i64;
    cleanup shared::close(SecondBody) -> bool;
}
resource FirstBody {
    issuer shared::first() -> FirstBody;
    consume shared::read(FirstBody) -> i64;
    cleanup shared::close(FirstBody) -> bool;
}

fn App() {
    let first = shared::first();
    let second = shared::second();
    let firstValue = shared::read(first);
    let secondValue = shared::read(second);
    return <p>{firstValue}:{secondValue}</p>;
}
