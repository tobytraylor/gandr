import std;
import text from "../packages/runtime/tasks/third_party/goose_text";
import resource_analysis from "../packages/compiler";
// The compiler package root contains both analysis namespaces.
fn main() {
    let issuer = resource_contracts::signature("http", "response_body", "", "ResponseBody"); let read = resource_contracts::signature("http", "read", "ResponseBody", "string"); let close = resource_contracts::signature("http", "close", "ResponseBody", "bool");
    let c = resource_contracts::contract("ResponseBody", issuer, read, close); let result = resource_analysis::Result {};
    assert(result.code == resource_contracts::OK); print("resource AST analysis module linked");
    gs::nodes.clear(); gs::edges.clear(); gs::declarations.clear();
    let call = gs::node(gs::Node { kind: gs::CALL, text: gs::store("http::response_body") });
    let id = gs::declarations.len; gs::declarations.push(gs::Decl { kind: gs::CONSTANT, name: gs::store("body"), expression: call });
    let other_call = gs::node(gs::Node { kind: gs::CALL, text: gs::store("other::open") });
    let other_id = gs::declarations.len; gs::declarations.push(gs::Decl { kind: gs::CONSTANT, name: gs::store("other_body"), expression: other_call });
    var declaration_list = gs::List {}; gs::append(declaration_list, id); gs::append(declaration_list, other_id);
    let component = gs::Component { name: gs::store("Page"), props: gs::List {}, declarations: declaration_list, tree: -1 };
    gs::resource_contracts.clear();
    gs::resource_contracts.push(gs::ResourceContract { name: gs::store("ResponseBody"), issuer: gs::ResourceOperation { module: gs::store("http"), name: gs::store("response_body"), result: gs::store("ResponseBody") }, consume: gs::ResourceOperation { module: gs::store("http"), name: gs::store("read"), parameter: gs::store("ResponseBody"), result: gs::store("string") }, cleanup: gs::ResourceOperation { module: gs::store("http"), name: gs::store("close"), parameter: gs::store("ResponseBody"), result: gs::store("bool") } });
    gs::resource_contracts.push(gs::ResourceContract { name: gs::store("OtherBody"), issuer: gs::ResourceOperation { module: gs::store("other"), name: gs::store("open"), result: gs::store("OtherBody") }, consume: gs::ResourceOperation { module: gs::store("other"), name: gs::store("read"), parameter: gs::store("OtherBody"), result: gs::store("string") }, cleanup: gs::ResourceOperation { module: gs::store("other"), name: gs::store("close"), parameter: gs::store("OtherBody"), result: gs::store("bool") } });
    let checked = resource_analysis::check_component(component, c); assert(checked.code == resource_contracts::OK && checked.cleanup_count == 1);
    // Global AST node IDs can exceed a small component's local node count.
    // Literal payload values are not child pointers.
    for i in 160 { gs::node(gs::Node { kind: gs::NUM, text: gs::store("1"), a: 999999 }); }
    let alias_node = gs::node(gs::Node { kind: gs::NAME, text: gs::store("body") });
    let alias_id = gs::declarations.len; gs::declarations.push(gs::Decl { kind: gs::CONSTANT, name: gs::store("alias"), expression: alias_node });
    var declarations = gs::List {}; gs::append(declarations, id); gs::append(declarations, alias_id);
    let alias_component = gs::Component { name: gs::store("Aliases"), props: gs::List {}, declarations: declarations, tree: -1 };
    let alias_result = resource_analysis::check_component(alias_component, c); assert(alias_result.code == resource_contracts::OK && alias_result.cleanup_count == 1);
    // Ten aliases still represent one owned handle. The foreign contract is
    // present to ensure its live identity does not inflate this report.
    var many_declarations = gs::List {}; gs::append(many_declarations, id);
    let alias1_node = gs::node(gs::Node { kind: gs::NAME, text: gs::store("body") }); let alias1 = gs::store("alias1"); let alias1_decl = gs::declarations.len; gs::declarations.push(gs::Decl { kind: gs::CONSTANT, name: alias1, expression: alias1_node }); gs::append(many_declarations, alias1_decl);
    let alias2_node = gs::node(gs::Node { kind: gs::NAME, text: alias1 }); let alias2 = gs::store("alias2"); let alias2_decl = gs::declarations.len; gs::declarations.push(gs::Decl { kind: gs::CONSTANT, name: alias2, expression: alias2_node }); gs::append(many_declarations, alias2_decl);
    let alias3_node = gs::node(gs::Node { kind: gs::NAME, text: alias2 }); let alias3 = gs::store("alias3"); let alias3_decl = gs::declarations.len; gs::declarations.push(gs::Decl { kind: gs::CONSTANT, name: alias3, expression: alias3_node }); gs::append(many_declarations, alias3_decl);
    let alias4_node = gs::node(gs::Node { kind: gs::NAME, text: alias3 }); let alias4 = gs::store("alias4"); let alias4_decl = gs::declarations.len; gs::declarations.push(gs::Decl { kind: gs::CONSTANT, name: alias4, expression: alias4_node }); gs::append(many_declarations, alias4_decl);
    let alias5_node = gs::node(gs::Node { kind: gs::NAME, text: alias4 }); let alias5 = gs::store("alias5"); let alias5_decl = gs::declarations.len; gs::declarations.push(gs::Decl { kind: gs::CONSTANT, name: alias5, expression: alias5_node }); gs::append(many_declarations, alias5_decl);
    let alias6_node = gs::node(gs::Node { kind: gs::NAME, text: alias5 }); let alias6 = gs::store("alias6"); let alias6_decl = gs::declarations.len; gs::declarations.push(gs::Decl { kind: gs::CONSTANT, name: alias6, expression: alias6_node }); gs::append(many_declarations, alias6_decl);
    let alias7_node = gs::node(gs::Node { kind: gs::NAME, text: alias6 }); let alias7 = gs::store("alias7"); let alias7_decl = gs::declarations.len; gs::declarations.push(gs::Decl { kind: gs::CONSTANT, name: alias7, expression: alias7_node }); gs::append(many_declarations, alias7_decl);
    let alias8_node = gs::node(gs::Node { kind: gs::NAME, text: alias7 }); let alias8 = gs::store("alias8"); let alias8_decl = gs::declarations.len; gs::declarations.push(gs::Decl { kind: gs::CONSTANT, name: alias8, expression: alias8_node }); gs::append(many_declarations, alias8_decl);
    let alias9_node = gs::node(gs::Node { kind: gs::NAME, text: alias8 }); let alias9 = gs::store("alias9"); let alias9_decl = gs::declarations.len; gs::declarations.push(gs::Decl { kind: gs::CONSTANT, name: alias9, expression: alias9_node }); gs::append(many_declarations, alias9_decl);
    let alias10_node = gs::node(gs::Node { kind: gs::NAME, text: alias9 }); let alias10 = gs::store("alias10"); let alias10_decl = gs::declarations.len; gs::declarations.push(gs::Decl { kind: gs::CONSTANT, name: alias10, expression: alias10_node }); gs::append(many_declarations, alias10_decl);
    gs::append(many_declarations, other_id); let many_component = gs::Component { name: gs::store("ManyAliases"), props: gs::List {}, declarations: many_declarations, tree: -1 }; let many_result = resource_analysis::check_component(many_component, c); assert(many_result.code == resource_contracts::OK && many_result.cleanup_count == 1);
    var args = gs::List {}; gs::append(args, gs::node(gs::Node { kind: gs::NAME, text: gs::store("alias") }));
    let consume = gs::node(gs::Node { kind: gs::CALL, text: gs::store("http::read"), list: args });
    let consume_id = gs::declarations.len; gs::declarations.push(gs::Decl { kind: gs::CONSTANT, name: gs::store("value"), expression: consume });
    gs::append(declarations, consume_id);
    var again_args = gs::List {}; gs::append(again_args, gs::node(gs::Node { kind: gs::NAME, text: gs::store("body") }));
    let again = gs::node(gs::Node { kind: gs::CALL, text: gs::store("http::read"), list: again_args });
    let again_id = gs::declarations.len; gs::declarations.push(gs::Decl { kind: gs::CONSTANT, name: gs::store("again"), expression: again }); gs::append(declarations, again_id);
    let duplicate = gs::Component { name: gs::store("Duplicate"), props: gs::List {}, declarations: declarations, tree: -1 };
    let rejected = resource_analysis::check_component(duplicate, c); assert(rejected.code == resource_contracts::DOUBLE_CONSUME && rejected.node == again);
    let binary = gs::node(gs::Node { kind: gs::BINARY, a: consume, b: gs::node(gs::Node { kind: gs::NUM, text: gs::store("1") }) });
    let binary_id = gs::declarations.len; gs::declarations.push(gs::Decl { kind: gs::CONSTANT, name: gs::store("composed"), expression: binary });
    var composed = gs::List {}; gs::append(composed, id); gs::append(composed, binary_id);
    let indirect = gs::Component { name: gs::store("Indirect"), props: gs::List {}, declarations: composed, tree: -1 };
    assert(resource_analysis::check_component(indirect, c).code == resource_contracts::CONTROL_FLOW);
    let markup = gs::node(gs::Node { kind: gs::INTERPOLATION, a: gs::node(gs::Node { kind: gs::NAME, text: gs::store("body") }) });
    let escaped = gs::Component { name: gs::store("Escaped"), props: gs::List {}, declarations: declaration_list, tree: markup };
    assert(resource_analysis::check_component(escaped, c).code == resource_contracts::ESCAPE);
    print("resource AST aliases, large node IDs, composed calls and markup escapes checked");
}
