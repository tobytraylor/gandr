import shared from "./shared";

resource FirstBody {
    issuer shared::first() -> FirstBody;
    consume shared::cross(FirstBody) -> i64;
    cleanup shared::close(FirstBody) -> bool;
}
resource Lifecycle {
    issuer shared::cross() -> Lifecycle;
    consume shared::read(Lifecycle) -> i64;
    cleanup shared::close(Lifecycle) -> bool;
}

fn App() {
    let first = shared::first();
    let lifecycle = shared::cross();
    let value = shared::cross(first);
    return <p>{value}</p>;
}
