import std;
import resource_contracts from "../packages/compiler";
fn main() {
    let issuer = resource_contracts::signature("http", "response_body", "", "ResponseBody"); let read = resource_contracts::signature("http", "read", "ResponseBody", "string"); let close = resource_contracts::signature("http", "close", "ResponseBody", "bool");
    let contracts: resource_contracts::Contract[8] = [resource_contracts::contract("ResponseBody", issuer, read, close); 8]; var good = resource_contracts::Program {};
    let first = resource_contracts::add_binding(good, 0, 17); let alias = resource_contracts::add_binding(good, 0, 17);
    assert(resource_contracts::add(good, resource_contracts::Event { kind: resource_contracts::BIND, binding: first, signature: issuer })); assert(resource_contracts::add(good, resource_contracts::Event { kind: resource_contracts::ALIAS, binding: alias, target: first })); assert(resource_contracts::add(good, resource_contracts::Event { kind: resource_contracts::CONSUME, binding: alias, signature: read }));
    let accepted = resource_contracts::check(contracts, 1, good); assert(accepted.code == resource_contracts::OK && accepted.consumed_count == 1 && accepted.cleanup_count == 0);
    var unconsumed = resource_contracts::Program {}; let unconsumed_first = resource_contracts::add_binding(unconsumed, 0, 27); let unconsumed_alias = resource_contracts::add_binding(unconsumed, 0, 27);
    assert(unconsumed_first >= 0 && unconsumed_alias >= 0); let unconsumed_report = resource_contracts::check(contracts, 1, unconsumed); assert(unconsumed_report.cleanup_count == 1);
    let inspect = resource_contracts::signature("http", "length", "ResponseBody", "i64");
    let inspected_contracts: resource_contracts::Contract[8] = [resource_contracts::contract("ResponseBody", issuer, read, close, inspect); 8];
    var inspected = resource_contracts::Program {}; let inspected_binding = resource_contracts::add_binding(inspected, 0, 23);
    assert(resource_contracts::add(inspected, resource_contracts::Event { kind: resource_contracts::BIND, binding: inspected_binding, signature: issuer })); assert(resource_contracts::add(inspected, resource_contracts::Event { kind: resource_contracts::INSPECT, binding: inspected_binding, signature: inspect }));
    assert(resource_contracts::check(inspected_contracts, 1, inspected).code == resource_contracts::OK);
    let missing_inspect: resource_contracts::Contract[8] = [resource_contracts::contract("ResponseBody", issuer, read, close); 8];
    assert(resource_contracts::check(missing_inspect, 1, inspected).code == resource_contracts::BAD_OPERATION);
    var duplicate = good; assert(resource_contracts::add(duplicate, resource_contracts::Event { kind: resource_contracts::CONSUME, binding: first, signature: read })); assert(resource_contracts::check(contracts, 1, duplicate).code == resource_contracts::DOUBLE_CONSUME);
    var escaped = resource_contracts::Program {}; let held = resource_contracts::add_binding(escaped, 0, 19); assert(resource_contracts::add(escaped, resource_contracts::Event { kind: resource_contracts::BIND, binding: held, signature: issuer })); assert(resource_contracts::add(escaped, resource_contracts::Event { kind: resource_contracts::RETURN, binding: held })); assert(resource_contracts::check(contracts, 1, escaped).code == resource_contracts::ESCAPE);
    print("resource contract analysis ok");
}
