import bool_adapter from "./bool_adapter";
resource Gate {
    issuer bool_adapter::open() -> Gate;
    consume bool_adapter::accept(Gate) -> bool;
    cleanup bool_adapter::close(Gate) -> bool;
}
fn App() {
    let gate = bool_adapter::open();
    let allowed = bool_adapter::accept(gate);
    return <p>{allowed} {!allowed}</p>;
}
