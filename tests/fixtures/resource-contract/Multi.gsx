import multi from "./multi";
resource Second {
    issuer multi::second() -> Second;
    consume multi::read_second(Second) -> i64;
    cleanup multi::close_second(Second) -> bool;
}
resource First {
    issuer multi::first() -> First;
    consume multi::read_first(First) -> i64;
    cleanup multi::close_first(First) -> bool;
}
fn App() {
    let first = multi::first();
    let second = multi::second();
    return <p>multiple resources</p>;
}
