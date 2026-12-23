import shared from "./shared";

resource FirstBody {
    issuer shared::first() -> FirstBody;
    consume shared::read(FirstBody) -> i64;
    cleanup shared::close(FirstBody) -> bool;
}

fn App() {
    let first = shared::first();
    let other = shared::second();
    let value = shared::read(other);
    return <p>{value}</p>;
}
