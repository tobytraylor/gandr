// AST-facing selective resource analysis. This pass deliberately consumes the
// normal parser Node/Decl/Component structures; it does not scan source text.
namespace resource_analysis;
import std;
import common;
import resource_contracts;

// Each registered contract retains the original sixteen-binding allowance.
// Foreign handles are metadata needed while analyzing a component containing
// several contracts, so the scratch table is bounded by eight contracts' worth
// rather than stealing capacity from the contract under test.
const MAX_CONTRACT_BINDINGS: i32 = 16;
const MAX_BINDINGS:          i32 = 128;
struct Binding { name: gs::Text = gs::Text {}, contract: gs::Text = gs::Text {}, identity: i32 = -1, consumed: bool = false, live: bool = false }
struct Result { code: i32 = resource_contracts::OK, node: i64 = -1, cleanup_count: i32 = 0, consumed_count: i32 = 0 }
struct State { bindings: Binding[MAX_BINDINGS] = [Binding {}; MAX_BINDINGS], count: i32 = 0, next_identity: i32 = 1, result: Result = Result {}, visited: bool[>..] = [] }

fn call_matches(name: gs::Text, signature: resource_contracts::Signature) -> bool {
    let bytes = gs::view(name); var at: i64 = 0;
    for i in resource_contracts::NAME { if signature.module[i] == 0 { break; } if at >= bytes.len || bytes[at] != signature.module[i] { return false; } at++; }
    if at + 2 > bytes.len || bytes[at] != ':' || bytes[at + 1] != ':' { return false; } at += 2;
    for i in resource_contracts::NAME { if signature.name[i] == 0 { return at == bytes.len; } if at >= bytes.len || bytes[at] != signature.name[i] { return false; } at++; }
    return at == bytes.len;
}
fn find(s: const State&, name: gs::Text) -> i32 { for i in s.count { if gs::same(s.bindings[i].name, name) { return i; } } return -1; }
fn add(s: State&, name: gs::Text, contract: gs::Text) -> i32 { if s.count >= MAX_BINDINGS || contract_bindings(s, contract) >= MAX_CONTRACT_BINDINGS { return -1; } let slot = s.count; s.count++; s.bindings[slot] = Binding { name: name, contract: contract, identity: s.next_identity, live: true }; s.next_identity++; return slot; }
fn contract_bindings(s: const State&, contract: gs::Text) -> i32 { var total: i32 = 0; for i in s.count { if gs::same(s.bindings[i].contract, contract) { total++; } } return total; }
fn fail(s: State&, code: i32, node: i64) { if s.result.code == resource_contracts::OK { s.result.code = code; s.result.node = node; } }
fn argument_binding(s: const State&, n: gs::Node) -> i32 { if n.kind != gs::NAME { return -1; } return find(s, n.text); }
fn consume_call(s: State&, n: gs::Node, c: resource_contracts::Contract, contract: gs::Text, index: i64) {
    if !call_matches(n.text, c.consume) { return; }
    if n.list.count != 1 { fail(s, resource_contracts::BAD_OPERATION, index); return; }
    let arg = gs::nodes[gs::edges[n.list.head].value]; let slot = argument_binding(s, arg);
    if slot < 0 { fail(s, resource_contracts::ESCAPE, index); return; }
    // A shared adapter operation may be declared by several nominal
    // contracts.  The operation name selects the candidate; the argument's
    // binding selects the actual contract.  Foreign bindings belong to a
    // different pass of check_component and must not be consumed here.
    if !gs::same(s.bindings[slot].contract, contract) { return; }
    for existing in s.count { if s.bindings[existing].identity == s.bindings[slot].identity && s.bindings[existing].consumed { fail(s, resource_contracts::DOUBLE_CONSUME, index); return; } }
    for existing in s.count { if s.bindings[existing].identity == s.bindings[slot].identity { s.bindings[existing].consumed = true; } }
    s.result.consumed_count++;
}
fn inspect_call(s: State&, n: gs::Node, c: resource_contracts::Contract, contract: gs::Text, index: i64) {
    if c.inspect.module[0] == 0 || !call_matches(n.text, c.inspect) { return; }
    if n.list.count != 1 { fail(s, resource_contracts::BAD_OPERATION, index); return; }
    let arg = gs::nodes[gs::edges[n.list.head].value]; let slot = argument_binding(s, arg);
    if slot < 0 { fail(s, resource_contracts::ESCAPE, index); return; }
    if !gs::same(s.bindings[slot].contract, contract) { return; }
    for existing in s.count { if s.bindings[existing].identity == s.bindings[slot].identity && s.bindings[existing].consumed { fail(s, resource_contracts::DOUBLE_CONSUME, index); return; } }
}
// Only direct synchronous issuer/consume bindings and nominal aliases are
// supported. All other occurrences are escapes, including operations buried
// inside a larger expression or markup. Traverse fields according to Node
// kind: literal/type payloads in a/b/c are not expression node IDs.
recursive fn inspect(s: State&, index: i64, c: resource_contracts::Contract) {
    if s.result.code != resource_contracts::OK || index < 0 { return; }
    if index >= gs::nodes.len || index >= s.visited.len { fail(s, resource_contracts::BAD_OPERATION, index); return; }
    if s.visited[index] { return; }
    s.visited[index] = true;
    let n = gs::nodes[index];
    if (n.kind == gs::NAME || n.kind == gs::READ) && find(s, n.text) >= 0 { fail(s, resource_contracts::ESCAPE, index); return; }
    if n.kind == gs::CALL {
        if n.list.count == 0 && call_matches(n.text, c.issuer) { fail(s, resource_contracts::CONTROL_FLOW, index); return; }
        if n.list.count == 1 && (call_matches(n.text, c.inspect) || call_matches(n.text, c.consume) || call_matches(n.text, c.cleanup)) { fail(s, resource_contracts::CONTROL_FLOW, index); return; }
    }
    if n.kind == gs::UNARY || n.kind == gs::TYPED || n.kind == gs::UNTRACK || n.kind == gs::LATEST || n.kind == gs::MEMBER || n.kind == gs::INTERPOLATION || n.kind == gs::ATTR || n.kind == gs::ROW_BLOCK { inspect(s, n.a, c); }
    else if n.kind == gs::BINARY || n.kind == gs::INDEX { inspect(s, n.a, c); inspect(s, n.b, c); }
    else if n.kind == gs::CONDITIONAL { inspect(s, n.a, c); inspect(s, n.b, c); inspect(s, n.c, c); }
    var edge = n.list.head;
    while edge >= 0 { inspect(s, gs::edges[edge].value, c); edge = gs::edges[edge].next; }
    edge = n.attrs.head;
    while edge >= 0 { inspect(s, gs::edges[edge].value, c); edge = gs::edges[edge].next; }
}
// Analyze one parsed component's declarations. The parser hook should call
// this after parse and before lower_component, passing the registered contract.
fn issuer_contract(name: gs::Text) -> gs::Text {
    for declaration in gs::resource_contracts {
        if call_matches(name, from_operation(declaration.issuer)) { return declaration.name; }
    }
    return gs::Text {};
}
fn registered_release_operation(name: gs::Text) -> bool {
    for declaration in gs::resource_contracts {
        if call_matches(name, from_operation(declaration.consume)) || call_matches(name, from_operation(declaration.cleanup)) { return true; }
    }
    return false;
}
fn registered_inspect_operation(name: gs::Text) -> bool {
    for declaration in gs::resource_contracts { if declaration.inspect.module.len > 0 && call_matches(name, from_operation(declaration.inspect)) { return true; } }
    return false;
}
fn check_component_named(component: gs::Component, c: resource_contracts::Contract, contract: gs::Text) -> Result {
    var s = State {}; s.visited.resize(gs::nodes.len, false);
    var edge = component.declarations.head;
    while edge >= 0 && s.result.code == resource_contracts::OK {
        let declaration = gs::declarations[gs::edges[edge].value];
        if declaration.expression >= 0 {
            let n = gs::nodes[declaration.expression];
            let issued_contract = if n.kind == gs::CALL && n.list.count == 0 { issuer_contract(n.text) } else { gs::Text {} };
            if n.kind == gs::CALL && n.list.count == 0 && call_matches(n.text, c.issuer) {
                if declaration.kind != gs::CONSTANT || contract_bindings(s, contract) != 0 || add(s, declaration.name, contract) < 0 { fail(s, resource_contracts::AMBIGUOUS, declaration.expression); }
            } else if n.kind == gs::CALL && issued_contract.len > 0 {
                if declaration.kind != gs::CONSTANT || contract_bindings(s, issued_contract) != 0 || add(s, declaration.name, issued_contract) < 0 { fail(s, resource_contracts::AMBIGUOUS, declaration.expression); }
            } else if n.kind == gs::CALL && n.list.count == 1 && call_matches(n.text, c.consume) {
                if declaration.kind != gs::CONSTANT { fail(s, resource_contracts::BAD_OPERATION, declaration.expression); }
                else { consume_call(s, n, c, contract, declaration.expression); }
            } else if n.kind == gs::CALL && n.list.count == 1 && call_matches(n.text, c.inspect) {
                if declaration.kind != gs::CONSTANT { fail(s, resource_contracts::BAD_OPERATION, declaration.expression); }
                else { inspect_call(s, n, c, contract, declaration.expression); }
            } else if n.kind == gs::CALL && n.list.count == 1 && registered_release_operation(n.text) {
                // A shared release operation for another nominal contract is
                // handled by that contract's analysis pass.  Do not descend
                // into its foreign handle here and report a false escape.
                let arg = gs::nodes[gs::edges[n.list.head].value]; let slot = argument_binding(s, arg);
                if slot < 0 || gs::same(s.bindings[slot].contract, contract) { inspect(s, declaration.expression, c); }
            } else if n.kind == gs::CALL && n.list.count == 1 && registered_inspect_operation(n.text) {
                let arg = gs::nodes[gs::edges[n.list.head].value]; let slot = argument_binding(s, arg);
                if slot < 0 || gs::same(s.bindings[slot].contract, contract) { inspect(s, declaration.expression, c); }
            } else {
                var alias = false;
                if n.kind == gs::NAME {
                    let source = find(s, n.text);
                    if source >= 0 {
                        if declaration.kind != gs::CONSTANT { fail(s, resource_contracts::ESCAPE, declaration.expression); }
                        else {
                            let target = add(s, declaration.name, s.bindings[source].contract);
                            if target < 0 { fail(s, resource_contracts::ESCAPE, declaration.expression); }
                            else { s.bindings[target].identity = s.bindings[source].identity; s.bindings[target].consumed = s.bindings[source].consumed; alias = true; }
                        }
                    }
                }
                if !alias { inspect(s, declaration.expression, c); }
            }
        }
        edge = gs::edges[edge].next;
    }
    inspect(s, component.tree, c);
    // Aliases share one identity and therefore require one cleanup. Count the
    // first live binding for each unconsumed identity in this nominal contract,
    // rather than every alias declaration.
    for i in s.count {
        if !s.bindings[i].live || !gs::same(s.bindings[i].contract, contract) || s.bindings[i].consumed { continue; }
        var prior = false;
        for j in i { if s.bindings[j].live && gs::same(s.bindings[j].contract, contract) && s.bindings[j].identity == s.bindings[i].identity { prior = true; break; } }
        if !prior { s.result.cleanup_count++; }
    }
    return s.result;
}
fn from_operation(operation: gs::ResourceOperation) -> resource_contracts::Signature {
    return resource_contracts::signature(gs::view(operation.module), gs::view(operation.name), gs::view(operation.parameter), gs::view(operation.result));
}
// Preserve the small analysis-module API used by focused compiler tests. The
// parser's registered declaration path supplies the owned Text directly so
// foreign nominal handles can be retained while checking shared operations.
fn check_component(component: gs::Component, c: resource_contracts::Contract) -> Result {
    return check_component_named(component, c, gs::store(c.resource));
}
fn check_registered(component: gs::Component, declaration: gs::ResourceContract) -> Result {
    let c = resource_contracts::contract(gs::view(declaration.name), from_operation(declaration.issuer), from_operation(declaration.consume), from_operation(declaration.cleanup), from_operation(declaration.inspect));
    return check_component_named(component, c, declaration.name);
}
