import bool_false_adapter from "./bool_false_adapter";
resource Gate {
    issuer bool_false_adapter::open() -> Gate;
    consume bool_false_adapter::accept(Gate) -> bool;
    cleanup bool_false_adapter::close(Gate) -> bool;
}
fn App() {
    let gate = bool_false_adapter::open();
    let allowed = bool_false_adapter::accept(gate);
    return <p>{allowed} {!allowed}</p>;
}
