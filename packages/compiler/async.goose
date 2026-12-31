// First scalar async-function profile. Uses the shared lexer/expression AST.
namespace async_compiler;
import std;
import json;
import common;
import parser;
import modules;

const LET:  i32 = 101; const WAIT: i32 = 102; const RET: i32 = 103; const BRANCH: i32 = 104; const MUTATE: i32 = 115;
const JUMP: i32 = 105; const PRINT: i32 = 106; const ARG: i32 = 107; const LOCAL: i32 = 108; const LOOPVAR: i32 = 109; const LOOP: i32 = 110; const LOOP_INIT: i32 = 111; const LOOP_NEXT: i32 = 112; const BREAK: i32 = 113; const CONTINUE: i32 = 114; const MUTABLE: i32 = 116;
struct Function { name: gs::Text, parameter_base: i64 = 0, result_type: i32 = gs::INT_TYPE, result_type_pos: i64 = -1, result_type_end: i64 = -1, arity: i64, public_arity: i64 = 0, context: bool = false, async: bool, external: bool, server: bool = false, server_only: bool = false, mutation: bool = false, body: gs::List, pos: i64, name_pos: i64 = -1, file: gs::Text, source: gs::Text,
    first: i64 = 0, count: i64 = 0, start: i64 = 0, end: i64 = 0, sync_body: gs::List = gs::List {} }
struct Expr { kind: i32, text: gs::Text = gs::Text {}, a: i64 = -1, b: i64 = -1, c: i64 = -1, callee: i64 = -1, imported: i64 = -1, typ: i32 = gs::INT_TYPE, slot: i64 = 0, args: gs::List = gs::List {} }
struct Instruction { kind: i32, expression: i64 = -1, target: i64 = -1, aux: i64 = -1, member_base: i64 = -1, member_count: i64 = 0, begin: i64 = -1, end: i64 = -1, range_end: i64 = -1, limit: i64 = -1, ranged: bool = false, while_loop: bool = false, replace: bool = false, subtract: bool = false, multiply: bool = false, divide: bool = false, modulo: bool = false }
struct Env { names: gs::Text[64] = [gs::Text {}; 64], values: i64[64] = [0; 64], mutable: bool[64] = [false; 64], count: i64 = 0 }
var functions:        Function[>..] = []; var parameter_names: gs::Text[>..] = []; var parameter_name_positions: i64[>..] = []; var parameter_types: i32[>..] = []; var parameter_type_positions: i64[>..] = []; var parameter_type_ends: i64[>..] = [];
var expressions:      Expr[>..]     = []; var instructions: Instruction[>..] = [];
var mutation_members: i64[>..]      = [];
var current:          i64           = 0; var visits: i32[16] = [0; 16]; var visit_path: i64[16] = [0; 16];
var runtime_path = gs::Text {};
var remote_servers = false;
// In server-function builds, imports discovered from the server-only source
// are kept after the shared closure. Browser emission must not expose them.
var imported_server_start:        i64 = -1;
var imported_server_module_start: i64 = -1;
var server_functions_profile = false;
var native_host = false;
var default_timeout_ms: i64          = 1000;
var server_urls:        gs::Text[16] = [gs::Text {}; 16];
var support_namespace = gs::store("async_support");
fn parameter_index(f: const Function&, public_index: i64) -> i64 { if f.context { return public_index + 1; } return public_index; }
fn bad(message: const u8[:], source_pos: i64 = -1) { let f = functions[current]; gs::filename.clear(); gs::filename.append(gs::view(f.file)); gs::source.clear(); gs::source.append(gs::view(f.source)); gs::fail(message, if source_pos >= 0 { source_pos } else { f.pos }); }
fn bad_text(message: gs::Text) { let f = functions[current]; gs::filename.clear(); gs::filename.append(gs::view(f.file)); gs::source.clear(); gs::source.append(gs::view(f.source)); gs::fail(gs::view(message), f.pos); }
fn async_diagnostic_hint(code: const u8[:], repair: const u8[:]) {
    var message: u8[>..] = []; message.append(repair); let guide = gs::diagnostic_help_for(code);
    if guide.len > 0 { format(message, ". See offline repair guide ", guide); }
    gs::hint_code(code, message);
}
fn async_binding_name_hint(env: const Env&) {
    var out: u8[>..] = []; out.append("available bindings: ");
    if env.count == 0 { out.append("(none)"); } else {
        for i in env.count { if i > 0 { out.append(", "); } out.append(gs::view(env.names[i])); if i == 15 && env.count > 16 { out.append(", ..."); break; } }
    }
    gs::hint(out);
}
fn async_callable_name_hint() {
    let caller = functions[current]; var out: u8[>..] = []; out.append("declared callable functions: "); var count: i64 = 0;
    for fun, index in functions {
        if index == current || (fun.mutation && !caller.mutation) || (!caller.server_only && fun.server_only && !fun.server) || (fun.external && !fun.async && !caller.mutation) || (!caller.async && fun.async) { continue; }
        if count > 0 { out.append(", "); } out.append(gs::view(fun.name)); count++;
        if count == 16 { if functions.len > 16 { out.append(", ..."); } break; }
    }
    if count == 0 { out.append("(none)"); }
    gs::hint(out);
}
fn source_type_name(typ: i32) -> gs::Text {
    for imported in gs::imported_records { if imported.typ == typ { return imported.name; } }
    if typ >= gs::RECORD_BASE && typ < gs::LIST_BASE { return gs::records[typ - gs::RECORD_BASE].name; }
    if typ >= gs::LIST_BASE && typ < gs::ENUM_BASE { return gs::cat(gs::records[typ - gs::LIST_BASE].name, gs::store("[]")); }
    return gs::type_name(typ);
}
fn literal_zero_node(id: i64) -> bool {
    if id < 0 { return false; }
    let n = gs::nodes[id];
    if n.kind == gs::NUM { let value, ok = parse_int(gs::view(n.text)); return ok && value == 0; }
    if n.kind == gs::UNARY && gs::eq(n.text, "-") && n.a >= 0 && gs::nodes[n.a].kind == gs::NUM { let value, ok = parse_int(gs::view(gs::nodes[n.a].text)); return ok && value == 0; }
    return false;
}
fn check_local_annotation(node: const gs::Node&, actual: i32) {
    if node.c < 0 || node.c == actual { return; }
    let expected_name = source_type_name(node.c as i32); let actual_name = source_type_name(actual); var message: u8[>..] = [];
    format(message, "local initializer does not match its type annotation: ", gs::view(node.text), " expects ", gs::view(expected_name), ", received ", gs::view(actual_name)); bad(message, gs::nodes[node.a].pos);
}
fn argument_diagnostic_message(function: i64, index: i64, actual: i32) -> gs::Text {
    let target = functions[function];
    // Obtain handles before borrowing text views: either lookup can grow the
    // shared compiler text arena. Author-facing records keep their own names.
    let expected_name = source_type_name(parameter_type(target, parameter_index(target, index)));
    let actual_name = source_type_name(actual); var message: u8[>..] = [];
    format(message, "async function argument type does not match its declaration: ", gs::view(target.name), " argument ", index + 1, " expects ", gs::view(expected_name), ", received ", gs::view(actual_name));
    return gs::store(message);
}
fn arity_diagnostic_message(function: i64, actual: i64) -> gs::Text {
    let target = functions[function]; var message: u8[>..] = [];
    format(message, "function argument count does not match its declaration: ", gs::view(target.name), " expects ", target.public_arity, ", received ", actual);
    if target.context { message.append(" (RequestContext is supplied by the server)"); } return gs::store(message);
}
fn bad_argument(function: i64, index: i64, actual: i32, pos: i64) {
    let message = argument_diagnostic_message(function, index, actual);
    async_diagnostic_hint("GANDR-M023", "make the argument type match the declared async parameter, or add a typed wrapper with the expected nominal type"); bad(gs::view(message), pos);
}
fn bad_arity(function: i64, actual: i64, pos: i64) {
    let message = arity_diagnostic_message(function, actual);
    async_diagnostic_hint("GANDR-M024", "pass exactly the declared public arguments; RequestContext is implicit for server functions"); bad(gs::view(message), pos);
}
fn bad_imported_argument(module: gs::Text, name: gs::Text, index: i64, expected: i32, actual: i32, pos: i64) {
    let expected_name = source_type_name(expected); let actual_name = source_type_name(actual); var message: u8[>..] = [];
    format(message, "imported helper argument type does not match its declaration: ", gs::view(module), "::", gs::view(name), " argument ", index + 1, " expects ", gs::view(expected_name), ", received ", gs::view(actual_name));
    async_diagnostic_hint("GANDR-M023", "make the argument type match the imported helper signature, or add a typed wrapper with the expected nominal type"); bad(message, pos);
}
fn bad_imported_arity(module: gs::Text, name: gs::Text, expected: i64, actual: i64, pos: i64) {
    var message: u8[>..] = []; format(message, "imported helper argument count does not match its declaration: ", gs::view(module), "::", gs::view(name), " expects ", expected, ", received ", actual);
    async_diagnostic_hint("GANDR-M024", "pass exactly the imported helper's declared arguments; do not rely on implicit or variadic parameters"); bad(message, pos);
}
fn bad_return(actual: i32, pos: i64) {
    let target = functions[current]; let expected_name = source_type_name(target.result_type);
    let actual_name = source_type_name(actual); var message: u8[>..] = [];
    format(message, if target.async { "async return type does not match its declaration: " } else { "synchronous helper return type does not match its declaration: " }, gs::view(target.name), " expects ", gs::view(expected_name), ", received ", gs::view(actual_name));
    bad(message, pos);
}
fn bad_assignment_type(target: gs::Text, expected: i32, actual: i32, pos: i64, record_field: bool = false) {
    let expected_name = source_type_name(expected); let actual_name = source_type_name(actual); var message: u8[>..] = [];
    format(message, if record_field { "mutable record field assignment type mismatch: " } else { "mutable local assignment type mismatch: " }, gs::view(target), " expects ", gs::view(expected_name), ", received ", gs::view(actual_name));
    bad(message, pos);
}
fn bad_control_type(context: const u8[:], expected: i32, actual: i32, pos: i64) {
    let expected_name = source_type_name(expected); let actual_name = source_type_name(actual); var message: u8[>..] = [];
    format(message, context, " requires ", gs::view(expected_name), ", received ", gs::view(actual_name));
    bad(message, pos);
}
fn bad_missing_return() {
    let function = functions[current]; let expected = source_type_name(function.result_type); var message: u8[>..] = [];
    format(message, if function.async { "every async function path must return its declared type: " } else { "every synchronous helper path must return its declared type: " }, gs::view(function.name), " expects ", gs::view(expected));
    bad(message, function.name_pos);
}
fn find(name: gs::Text) -> i64 { for f, i in functions { if gs::same(f.name, name) { return i; } } return -1; }
fn parameter_name(f: const Function&, index: i64) -> gs::Text { return parameter_names[f.parameter_base + index]; }
fn parameter_type(f: const Function&, index: i64) -> i32 { return parameter_types[f.parameter_base + index]; }
fn parameter_type_pos(f: const Function&, index: i64) -> i64 { return parameter_type_positions[f.parameter_base + index]; }
fn parameter_type_end(f: const Function&, index: i64) -> i64 { return parameter_type_ends[f.parameter_base + index]; }
recursive fn parse_branch(depth: i64) -> gs::Node {
    if depth > 16 { gs::fail("async block nesting exceeds 16", gs::position); }
    var branch = gs::Node { kind: BRANCH, pos: gs::peek().pos };
    gs::take("if"); branch.a = gs::parse_expression(); branch.list = parse_block(depth + 1);
    if gs::eat("else") {
        if gs::at("if") { gs::append(branch.attrs, gs::node(parse_branch(depth + 1))); }
        else { branch.attrs = parse_block(depth + 1); }
    }
    return branch;
}
recursive fn parse_block(depth: i64 = 0) -> gs::List {
    if depth > 16 { gs::fail("async block nesting exceeds 16", gs::position); }
    gs::take("{"); var result = gs::List {};
    while !gs::eat("}") {
        if gs::at("<eof>") { gs::fail("unclosed async function body", gs::position); }
        var n = gs::Node { pos: gs::peek().pos };
        let keyword = gs::peek();
        if gs::eat("var") || gs::eat("let") {
            let is_var = gs::eq(keyword.value, "var");
            n.kind = LET; n.member_name_pos = gs::peek().pos; n.text = gs::take_name(); n.b = if is_var { 1 } else { 0 }; if gs::eat(":") {
                let typ, type_start, type_end = annotated_type(); n.c = typ;
                n.type_name_pos = type_start; n.type_name_end = type_end;
            } gs::take("="); n.flag = gs::eat("await"); n.a = gs::parse_expression(); gs::take(";");
        } else if gs::eat("return") { n.kind = RET; n.flag = gs::eat("await"); n.a = gs::parse_expression(); gs::take(";"); }
        else if gs::eat("await") { n.kind = WAIT; n.a = gs::parse_expression(); gs::take(";"); }
        else if gs::eat("print") { n.kind = PRINT; gs::take("("); n.a = gs::parse_expression(); gs::take(")"); gs::take(";"); }
        else if gs::at("if") { n = parse_branch(depth); }
        else if gs::eat("for") {
            n.kind = LOOP; n.member_name_pos = gs::peek().pos; n.text = gs::take_name(); n.member_name_end = n.member_name_pos + n.text.len; gs::take("in"); n.a = gs::parse_expression();
            if gs::eat(".") { gs::take("."); n.b = gs::parse_expression(); }
            n.list = parse_block(depth + 1);
        } else if gs::eat("while") {
            n.kind = LOOP; n.flag = true; n.a = gs::parse_expression(); n.list = parse_block(depth + 1);
        } else if gs::eat("break") { n.kind = BREAK; gs::take(";");
        } else if gs::eat("continue") { n.kind = CONTINUE; gs::take(";");
        } else if gs::peek().kind == 1 {
            n.kind = MUTATE; let root = gs::take_name(); n.text = root;
            while gs::eat(".") {
                let member_pos = gs::peek().pos; let member = gs::take_name();
                n.text = gs::cat(n.text, gs::store("."), member);
                gs::append(n.list, gs::node(gs::Node { kind: gs::NAME, text: member, pos: member_pos }));
            }
            if gs::eat("+=") { n.aux = gs::store("+="); }
            else if gs::eat("-=") { n.aux = gs::store("-="); }
            else if gs::eat("*=") { n.aux = gs::store("*="); }
            else if gs::eat("/=") { n.aux = gs::store("/="); }
            else if gs::eat("%=") { n.aux = gs::store("%="); }
            else { gs::take("="); n.aux = gs::store("="); }
            n.flag = gs::eat("await"); n.a = gs::parse_expression(); gs::take(";");
        } else { gs::fail("async profile supports let/var, =, +=, -=, *=, /=, %=, await, if/else, while/for loops with break/continue and return; recovery is not implemented", gs::position); }
        gs::append(result, gs::node(n));
        if result.count > 64 { gs::fail("async block exceeds 64 statements", gs::position); }
    }
    return result;
}
recursive fn has_return(body: gs::List) -> bool {
    var p = body.head;
    while p >= 0 {
        let node = gs::nodes[gs::edges[p].value];
        if node.kind == RET { return true; }
        if node.kind == BRANCH && (has_return(node.list) || has_return(node.attrs)) { return true; }
        if node.kind == LOOP && has_return(node.list) { return true; }
        p = gs::edges[p].next;
    }
    return false;
}
recursive fn record_has_enum(typ: i32, depth: i32 = 0) -> bool {
    if depth > 4 || typ < gs::RECORD_BASE || typ >= gs::LIST_BASE { return false; }
    var field = gs::records[typ - gs::RECORD_BASE].fields.head;
    while field >= 0 {
        let member = gs::nodes[gs::edges[field].value];
        if member.a >= gs::ENUM_BASE { return true; }
        if member.a >= gs::RECORD_BASE && member.a < gs::LIST_BASE && record_has_enum(member.a as i32, depth + 1) { return true; }
        field = gs::edges[field].next;
    }
    return false;
}
recursive fn requires_context(index: i64, depth: i64 = 0) -> bool {
    if depth > 16 { return true; }
    let fun = functions[index]; if fun.context { return true; }
    for j in fun.count { let e = expressions[fun.first + j]; if e.kind == gs::CALL && e.imported < 0 && requires_context(e.callee, depth + 1) { return true; } }
    return false;
}
fn external_values() -> bool { for fun in functions { if fun.external && fun.async && fun.result_type != gs::INT_TYPE { return true; } } return false; }
fn contextual() -> bool { for fun in functions { if fun.context { return true; } } return false; }
fn owner_marker(out: const u8[:], marker: const u8[:]) -> i64 {
    if marker.len > out.len { return -1; }
    for i in out.len - marker.len + 1 { if out[i..i + marker.len] == marker { return i; } }
    return -1;
}
fn extend_owner_context(out: u8[>..]&) {
    if contextual() && !remote_servers {
        var extended: u8[>..] = [];
        let marker = "struct Owner {"; let at = owner_marker(out, marker); assert(at >= 0);
        extended.append(out[..at + marker.len]); extended.append("\n    context:i64=0,"); extended.append(out[at + marker.len..]); out.clear(); out.append(extended); extended.clear();
        let begin = "fn begin(now:i64=0) -> Owner {"; let start = owner_marker(out, begin); assert(start >= 0);
        extended.append(out[..start]); extended.append("fn begin(now:i64=0,context:i64=0) -> Owner {"); extended.append(out[start + begin.len..]); out.clear(); out.append(extended); extended.clear();
        let setup = "m.now=now; m.current=model::initial();"; let where = owner_marker(out, setup); assert(where >= 0);
        extended.append(out[..where]); extended.append("m.context=context; if context<=0 { m.status=q::FAILED; m.error=q::Error{kind:q::INVALID}; m.closed=true; return m; } "); extended.append(out[where..]); out.clear(); out.append(extended);
    }
}
fn wire_v5() -> bool { for fun in functions { if fun.server { for p in fun.arity { if parameter_type(fun, p) == gs::STRING_TYPE || (parameter_type(fun, p) >= gs::RECORD_BASE && parameter_type(fun, p) < gs::LIST_BASE) { return true; } } } } return false; }
fn annotated_type() -> i32, i64, i64 {
    let start = gs::peek().pos; let typ = scalar_type(); let end = gs::position; var name = end;
    while name > start && gs::name_char(gs::source[name - 1]) { name--; }
    return typ, name, end;
}
fn scalar_type() -> i32 {
    let pos = gs::peek().pos; let typ = scalar_type_value();
    if gs::imported_type_has_empty_enum(typ) {
        async_diagnostic_hint("GANDR-M004", "declare at least one enum member or keep the unrepresentable enum outside a GSX function signature");
        gs::fail("empty enum cannot be used in a GSX function signature", pos);
    }
    return typ;
}
fn scalar_type_value() -> i32 {
    if gs::eat("i64") { return gs::INT_TYPE; } if gs::eat("bool") { return gs::BOOL_TYPE; }
    if gs::eat("string") { return gs::STRING_TYPE; }
    if gs::eat("RequestContext") { return gs::REQUEST_CONTEXT_TYPE; }
    let first = gs::take_name();
    // Ordinary Goose imports expose fieldless enums through the same resolved
    // type table as records. Keep the wire representation opaque i64; the
    // server emitter and result decoder enforce membership separately.
    if gs::eat_qualifier() {
        let member = gs::take_name(); let qualified = gs::cat(first, gs::store("::"), member); let enum_type = gs::imported_enum_type(qualified);
        if enum_type >= 0 { return enum_type; }
        let record_type = gs::imported_record_type(qualified); if record_type >= 0 { return record_type; }
        for enum_decl, enum_index in gs::imported_enums { if gs::same(enum_decl.name, qualified) { return enum_decl.typ; } }
    } else {
        let enum_type = gs::imported_enum_type(first); if enum_type >= 0 { return enum_type; }
        for enum_decl, enum_index in gs::imported_enums { if gs::same(enum_decl.name, first) { return enum_decl.typ; } }
        let record = gs::record_index(first); if record >= 0 { return gs::RECORD_BASE + record; }
    }
    gs::fail("function types require i64, bool, string, a fieldless enum or a declared flat record", gs::position); return gs::INT_TYPE;
}
fn parse(server_file: bool = false) {
    if server_file { server_functions_profile = true; }
    let original_file = gs::store(gs::filename); let original_source = gs::store(gs::source);
    while !gs::at("<eof>") {
        if gs::eat("enum") {
            let name_pos = gs::peek().pos; let name = gs::take_name();
            if gs::imported_enum_type(name) >= 0 || gs::record_index(name) >= 0 { gs::error(gs::cat(gs::store("duplicate enum type "), name), name_pos); }
            let typ = (gs::ENUM_BASE + gs::imported_enums.len) as i32; let body_start = gs::position; var enum_line: i64 = -1; var enum_character: i64 = -1; gs::imported_source_position(name_pos, enum_line, enum_character); let enum_decl_line = enum_line; let enum_decl_character = enum_character; var enum_cursor = name_pos; gs::take("{"); var members = gs::List {}; var value: i64 = 0;
            while !gs::eat("}") { let member_pos = gs::peek().pos; gs::imported_source_advance(member_pos, enum_cursor, enum_line, enum_character); let member = gs::take_name(); gs::imported_members.push(gs::ImportedEnumMember { name: gs::cat(name, gs::store("."), member), typ: typ, value: value, origin_file: original_file, origin_line: enum_line, origin_character: enum_character, origin_name_units: gs::imported_utf16_units(gs::view(member)) }); gs::append(members, gs::imported_members.len - 1); value++; if gs::eat(",") { continue; } }
            gs::validate_imported_enum_members(members, name, body_start, false);
            gs::imported_enums.push(gs::ImportedEnum { name: name, typ: typ, members: members, origin_file: original_file, origin_line: enum_decl_line, origin_character: enum_decl_character, origin_name_units: gs::imported_utf16_units(gs::view(name)), server_only: server_file }); gs::imported_enum_names.push(name); gs::imported_enum_short_names.push(name); gs::eat(";"); continue;
        }
        if gs::eat("struct") { if server_file { gs::fail("declare shared async record types in --functions input", gs::position); } gs::parse_record(); continue; }
        let pos = gs::peek().pos; let server = gs::eat("server"); let mutation = server && gs::eat("action"); let external = gs::eat("extern"); let async = gs::eat("async") || mutation;
        if mutation && (!server_file || !gs::actions_mode) { gs::fail("server action declarations require the --actions server input", pos); }
        if server && (!server_file || (!async && !mutation) || (external && !mutation)) { gs::fail("server declarations require server async fn or server action fn in the server input", pos); }
        if external && !async && (!server_file || !gs::actions_mode) { gs::fail("synchronous extern capabilities are restricted to server action inputs", pos); }
        gs::take("fn"); let name_pos = gs::peek().pos; let name = gs::take_name();
        if find(name) >= 0 { gs::fail("duplicate async-profile function", pos); }
        gs::take("("); let parameter_base = parameter_names.len; var param_types: i32[>..] = []; var arity: i64 = 0;
        if !gs::eat(")") { loop {
            let parameter_pos = gs::peek().pos; let parameter = gs::take_name();
            for previous in arity { if gs::same(parameter_names[parameter_base + previous], parameter) { gs::error(gs::cat(gs::store("duplicate async local or parameter: "), parameter, gs::store(" in "), name), parameter_pos); } }
            parameter_names.push(parameter); parameter_name_positions.push(parameter_pos); gs::take(":"); let parsed_type, type_start, type_end = annotated_type(); param_types.push(parsed_type); parameter_types.push(parsed_type); parameter_type_positions.push(type_start); parameter_type_ends.push(type_end); arity++;
            if gs::eat(")") { break; } gs::take(","); if gs::eat(")") { break; }
        } }
        gs::take("->"); let result_type, result_type_pos, result_type_end = annotated_type();
        if server && result_type >= gs::RECORD_BASE && result_type < gs::LIST_BASE && gs::record_has_nested(result_type) {
            gs::fail("nested records are not supported in public server-function signatures; flatten the result", pos);
        }
        if server && result_type >= gs::RECORD_BASE && result_type < gs::LIST_BASE && record_has_enum(result_type) {
            gs::hint_code("GANDR-M026", "flatten the enum field or keep this nominal record private; public server codecs do not admit enum-bearing records");
            gs::fail("enum-bearing records are not supported in public server-function signatures; flatten the enum field", pos);
        }
        if server {
            for parameter in param_types {
                if parameter >= gs::RECORD_BASE && parameter < gs::LIST_BASE && gs::record_has_nested(parameter) {
                    gs::fail("nested records are not supported in public server-function signatures; flatten the argument", pos);
                }
                if parameter >= gs::RECORD_BASE && parameter < gs::LIST_BASE && record_has_enum(parameter) {
                    gs::hint_code("GANDR-M026", "flatten the enum field or keep this nominal record private; public server codecs do not admit enum-bearing records");
                    gs::fail("enum-bearing records are not supported in public server-function signatures; flatten the enum field", pos);
                }
            }
        }
        if result_type == gs::REQUEST_CONTEXT_TYPE { gs::fail("RequestContext is a private input and cannot be a function result", pos); }
        var context = arity > 0 && param_types[0] == gs::REQUEST_CONTEXT_TYPE;
        if context && (!server_file || !server) { gs::fail("RequestContext is currently supported only on server async functions and actions", pos); }
        for p in arity { if param_types[p] != gs::INT_TYPE && param_types[p] != gs::BOOL_TYPE && param_types[p] != gs::STRING_TYPE && param_types[p] != gs::REQUEST_CONTEXT_TYPE && (param_types[p] < gs::RECORD_BASE || param_types[p] >= gs::LIST_BASE) && param_types[p] < gs::ENUM_BASE { gs::fail("function parameters require i64, bool, string, a fieldless enum, RequestContext or a declared flat record", pos); } if param_types[p] == gs::REQUEST_CONTEXT_TYPE && p != 0 { gs::fail("RequestContext must be the first parameter", pos); } if param_types[p] >= gs::RECORD_BASE && param_types[p] < gs::LIST_BASE { if !async { gs::fail("record parameters require an async function; synchronous helper parameters support scalar types only", pos); } } }
        if !async && result_type != gs::INT_TYPE && result_type != gs::BOOL_TYPE && (external || (result_type != gs::STRING_TYPE && result_type < gs::ENUM_BASE)) { gs::fail("synchronous helpers return i64, bool, bounded string or a fieldless enum; external synchronous capabilities remain scalar", pos); }
        if external && async && !mutation && (arity != 1 || param_types[0] != gs::INT_TYPE) { gs::fail("external async capability adapters require one i64 parameter", pos); }
        var body = gs::List {};
        if external { gs::take(";"); } else { body = parse_block(); }
        if functions.len >= 16 { gs::fail("async profile supports at most 16 function definitions", pos); }
        var public_arity = arity; if context { public_arity--; }
        functions.push(Function { name: name, parameter_base: parameter_base, result_type: result_type, result_type_pos: result_type_pos, result_type_end: result_type_end, arity: arity, public_arity: public_arity, context: context, async: async, external: external, server: server, server_only: server_file, mutation: mutation, body: body, pos: pos, name_pos: name_pos, file: original_file, source: original_source });
    }
}
fn add(e: Expr) -> i64 {
    var item = e; item.slot = expressions.len - functions[current].first;
    if item.slot >= 64 { bad("async function exceeds 64 value slots"); }
    let id = expressions.len; expressions.push(item); return id;
}
fn bind(env: Env&, name: gs::Text, id: i64, is_mutable: bool = false, source_pos: i64 = -1) {
    for i in env.count { if gs::same(env.names[i], name) { var message: u8[>..] = []; format(message, "duplicate async local or parameter: ", gs::view(name)); bad(message, source_pos); } }
    if env.count >= 64 { bad("async local limit exceeded"); }
    env.names[env.count] = name; env.values[env.count] = id; env.mutable[env.count] = is_mutable; env.count++;
}
recursive fn sync_imported_unsupported(id: i64, depth: i64 = 0) -> bool {
    if id < 0 { return false; }
    if depth > 128 { return true; }
    let e = expressions[id];
    if e.kind == gs::CALL && e.imported >= 0 {
        let imported = gs::imported_functions[e.imported];
        if imported.result != gs::INT_TYPE && imported.result != gs::BOOL_TYPE && imported.result < gs::ENUM_BASE { return true; }
        var p = e.args.head; var index: i64 = 0;
        while p >= 0 {
            let typ = gs::imported_parameter_type(imported, index);
            if typ != gs::INT_TYPE && typ != gs::BOOL_TYPE && typ < gs::ENUM_BASE { return true; }
            if sync_imported_unsupported(gs::edges[p].value, depth + 1) { return true; }
            index++; p = gs::edges[p].next;
        }
        return false;
    }
    if e.kind == gs::CALL || e.kind == gs::RECORD {
        var p = e.args.head; while p >= 0 { if sync_imported_unsupported(gs::edges[p].value, depth + 1) { return true; } p = gs::edges[p].next; }
    } else if e.kind == LOCAL || e.kind == gs::MEMBER || e.kind == gs::UNARY {
        if e.a >= 0 && sync_imported_unsupported(e.a, depth + 1) { return true; }
    } else if e.kind == gs::BINARY {
        if e.a >= 0 && sync_imported_unsupported(e.a, depth + 1) { return true; }
        if e.b >= 0 && sync_imported_unsupported(e.b, depth + 1) { return true; }
    } else if e.kind == gs::CONDITIONAL {
        if e.a >= 0 && sync_imported_unsupported(e.a, depth + 1) { return true; }
        if e.b >= 0 && sync_imported_unsupported(e.b, depth + 1) { return true; }
        if e.c >= 0 && sync_imported_unsupported(e.c, depth + 1) { return true; }
    }
    return false;
}
fn binding_index(env: const Env&, name: gs::Text) -> i64 { for i in env.count { if gs::same(env.names[i], name) { return i; } } return -1; }
fn mutation_dot(name: gs::Text) -> i64 { for c, i in gs::view(name) { if c == '.' { return i; } } return -1; }
fn mutation_root(name: gs::Text) -> gs::Text { let dot = mutation_dot(name); return if dot >= 0 { gs::Text { start: name.start, len: dot } } else { name }; }
fn mutation_field(name: gs::Text) -> gs::Text { let dot = mutation_dot(name); return if dot >= 0 { gs::Text { start: name.start + dot + 1, len: name.len - dot - 1 } } else { gs::Text {} }; }
recursive fn async_expression(id: i64) -> bool {
    let e = expressions[id];
    if e.kind == gs::CALL {
        if e.imported >= 0 { var imported_arg = e.args.head; while imported_arg >= 0 { if async_expression(gs::edges[imported_arg].value) { return true; } imported_arg = gs::edges[imported_arg].next; } return false; }
        if functions[e.callee].async { return true; }
        var p = e.args.head; while p >= 0 { if async_expression(gs::edges[p].value) { return true; } p = gs::edges[p].next; }
    } else if e.kind == gs::BINARY { return async_expression(e.a) || async_expression(e.b); }
    else if e.kind == gs::UNARY { return async_expression(e.a); }
    else if e.kind == gs::CONDITIONAL { return async_expression(e.a) || async_expression(e.b) || async_expression(e.c); }
    else if e.kind == gs::MEMBER { return async_expression(e.a); }
    else if e.kind == gs::RECORD { var p = e.args.head; while p >= 0 { if async_expression(gs::edges[p].value) { return true; } p = gs::edges[p].next; } }
    return false;
}
recursive fn mutable_read_expression(id: i64) -> bool {
    let e = expressions[id];
    if e.kind == MUTABLE { return true; }
    if e.kind == gs::BINARY { return mutable_read_expression(e.a) || mutable_read_expression(e.b); }
    if e.kind == gs::UNARY || e.kind == gs::MEMBER { return mutable_read_expression(e.a); }
    if e.kind == gs::CONDITIONAL { return mutable_read_expression(e.a) || mutable_read_expression(e.b) || mutable_read_expression(e.c); }
    if e.kind == gs::CALL || e.kind == gs::RECORD {
        var p = e.args.head;
        while p >= 0 { if mutable_read_expression(gs::edges[p].value) { return true; } p = gs::edges[p].next; }
    }
    return false;
}
recursive fn body_mutates(body: gs::List, name: gs::Text) -> bool {
    var p = body.head;
    while p >= 0 {
        let node = gs::nodes[gs::edges[p].value];
        if node.kind == MUTATE && gs::same(mutation_root(node.text), name) { return true; }
        if (node.kind == BRANCH && (body_mutates(node.list, name) || body_mutates(node.attrs, name))) || (node.kind == LOOP && body_mutates(node.list, name)) { return true; }
        p = gs::edges[p].next;
    }
    return false;
}
recursive fn expression(id: i64, env: const Env&, depth: i64 = 0) -> i64 {
    if depth > 128 { bad("async expression lowering depth exceeds 128"); }
    let n = gs::nodes[id]; var e = Expr { kind: n.kind, text: n.text };
    if n.kind == gs::NAME {
        for i in env.count { if gs::same(env.names[i], n.text) { return env.values[i]; } }
        async_binding_name_hint(env); bad("unknown async binding; declarations must precede use", n.pos);
    }
    if n.kind == gs::NUM { let value, ok = parse_int(gs::view(n.text)); if !ok || value < 0 { bad("async integer literal exceeds i64 range", n.pos); } }
    else if n.kind == gs::STRING {
        e.typ = gs::STRING_TYPE; if n.text.len > 256 { bad("async string literal exceeds 256 UTF-8 bytes", n.pos); }
    } else if n.kind == gs::RECORD {
        if !functions[current].server_only && gs::imported_type_is_server_private(gs::RECORD_BASE + gs::record_index(n.text)) {
            bad("client/shared functions cannot construct private server records; declare or import the record in the shared functions input, or keep the constructor in server-only code", if n.member_name_pos >= 0 { n.member_name_pos } else { n.pos });
        }
        e.typ = gs::RECORD_BASE + gs::record_index(n.text); let record = gs::records[e.typ - gs::RECORD_BASE];
        if n.list.count != record.fields.count {
            var message: u8[>..] = [];
            format(message, "record literal must initialize every declared field exactly once: ", gs::view(source_type_name(e.typ)), " expects ", record.fields.count, if record.fields.count == 1 { " field, received " } else { " fields, received " }, n.list.count);
            bad(message, n.pos);
        }
        // Check authored names without changing declaration-order value lowering.
        var seen = gs::List {}; var authored = n.list.head;
        while authored >= 0 {
            let attr_id = gs::edges[authored].value; let attr = gs::nodes[attr_id];
            let member = gs::record_member(e.typ, attr.text, attr_id); var prior = seen.head;
            while prior >= 0 {
                if gs::edges[prior].value == member {
                    var origin = attr; if attr.member_name_pos >= 0 { origin.pos = attr.member_name_pos; }
                    gs::error_node(gs::cat(gs::store("duplicate field in async record literal: "), source_type_name(e.typ), gs::store("."), attr.text), origin);
                }
                prior = gs::edges[prior].next;
            }
            gs::append(seen, member); authored = gs::edges[authored].next;
        }
        var p = record.fields.head;
        while p >= 0 {
            let member = gs::nodes[gs::edges[p].value]; var found: i64 = -1; var q = n.list.head;
            while q >= 0 { let attr = gs::nodes[gs::edges[q].value]; if gs::same(attr.text, member.text) { found = attr.a; } q = gs::edges[q].next; }
            if found < 0 { bad("record literal contains unknown or missing fields", n.pos); }
            let arg = expression(found, env, depth + 1);
            if expressions[arg].typ != member.a {
                var message: u8[>..] = [];
                format(message, "async record field initializer type mismatch: ", gs::view(source_type_name(e.typ)), ".", gs::view(member.text), " expects ", gs::view(source_type_name(member.a as i32)), ", received ", gs::view(source_type_name(expressions[arg].typ)));
                gs::error_node(gs::store(message), gs::nodes[found]);
            }
            gs::append(e.args, arg); p = gs::edges[p].next;
        }
    } else if n.kind == gs::MEMBER {
        // Fieldless enum constants (Locale.en) are compile-time scalar values,
        // not record member reads. Lower them to their stable numeric value;
        // the enum type is retained for call/return checking and wire guards.
        let base = gs::nodes[n.a]; if base.kind == gs::NAME {
            let enum_type = gs::imported_enum_type(base.text); if enum_type >= 0 {
                if !functions[current].server_only && gs::imported_type_is_server_private(enum_type) { bad("client/shared functions cannot read a private server enum; declare or import the enum in the shared functions input, or keep the value in server-only code", n.pos); }
                var enum_edge = gs::imported_enums[enum_type - gs::ENUM_BASE].members.head;
                while enum_edge >= 0 { let item = gs::imported_members[gs::edges[enum_edge].value]; if gs::same(item.name, gs::cat(base.text, gs::store("."), n.text)) { e.kind = gs::NUM; e.text = gs::number(item.value); e.typ = enum_type; return add(e); } enum_edge = gs::edges[enum_edge].next; }
                gs::unknown_enum_member(enum_type, n);
            }
        }
        e.a = expression(n.a, env, depth + 1); let typ = expressions[e.a].typ;
        if typ == gs::STRING_TYPE { if !gs::eq(n.text, "len") { bad("bounded strings expose len (UTF-8 bytes) only", if n.member_name_pos >= 0 { n.member_name_pos } else { n.pos }); } e.typ = gs::INT_TYPE; e.callee = gs::STRING_TYPE; return add(e); }
        if typ == gs::REQUEST_CONTEXT_TYPE {
            if gs::eq(n.text, "user_id") { e.typ = gs::INT_TYPE; e.callee = gs::REQUEST_CONTEXT_TYPE; e.b = 0; return add(e); }
            if gs::eq(n.text, "authenticated") { e.typ = gs::BOOL_TYPE; e.callee = gs::REQUEST_CONTEXT_TYPE; e.b = 1; return add(e); }
            bad("RequestContext exposes only user_id and authenticated", n.pos);
        }
        let member = gs::record_member(typ, n.text, id); e.typ = gs::nodes[member].a as i32; e.callee = typ; var p = gs::records[typ - gs::RECORD_BASE].fields.head; e.b = 0;
        while gs::edges[p].value != member { e.b++; p = gs::edges[p].next; }
    } else if n.kind == gs::BOOL { e.a = n.a; e.typ = gs::BOOL_TYPE; }
    else if n.kind == gs::CALL {
        let imported_index = gs::imported_function_index(n.text);
        if imported_index >= 0 {
            if gs::actions_mode { bad("imported Goose helpers are not supported in the action/server profile", n.pos); }
            if server_functions_profile && !functions[current].server_only { bad("client/shared functions cannot reference private server helper imports", n.pos); }
            let imported_fn = gs::imported_functions[imported_index];
            if n.list.count != imported_fn.arity { bad_imported_arity(imported_fn.module, imported_fn.name, imported_fn.arity, n.list.count, n.pos); }
            var p = n.list.head; var argument_index: i64 = 0; e.imported = imported_index; e.typ = imported_fn.result;
            while p >= 0 {
                let arg = expression(gs::edges[p].value, env, depth + 1);
                if expressions[arg].typ != gs::imported_parameter_type(imported_fn, argument_index) { bad_imported_argument(imported_fn.module, imported_fn.name, argument_index, gs::imported_parameter_type(imported_fn, argument_index), expressions[arg].typ, gs::nodes[gs::edges[p].value].pos); }
                if e.args.count == 0 { e.a = arg; } gs::append(e.args, arg); argument_index++; p = gs::edges[p].next;
            }
            return add(e);
        }
        e.callee = find(n.text); if e.callee < 0 { async_callable_name_hint(); bad("unknown async-profile function", n.pos); }
        if n.list.count != functions[e.callee].public_arity { bad_arity(e.callee, n.list.count, n.pos); }
        if !functions[current].server_only && functions[e.callee].server_only && !functions[e.callee].server { bad("client/shared functions cannot reference private server helpers or capabilities", n.pos); }
        if functions[e.callee].mutation && !functions[current].mutation { bad("server actions may only be called from an event-triggered action handler", n.pos); }
        if functions[e.callee].external && !functions[e.callee].async && !functions[current].mutation { bad("synchronous mutation capabilities may only be called by a server action", n.pos); }
        var p = n.list.head; var argument_index: i64 = 0; e.typ = functions[e.callee].result_type;
        while p >= 0 {
            let arg = expression(gs::edges[p].value, env, depth + 1);
            if expressions[arg].typ != parameter_type(functions[e.callee], parameter_index(functions[e.callee], argument_index)) { bad_argument(e.callee, argument_index, expressions[arg].typ, gs::nodes[gs::edges[p].value].pos); }
            if e.args.count == 0 { e.a = arg; } gs::append(e.args, arg); argument_index++; p = gs::edges[p].next;
        }
        if !functions[current].async && functions[e.callee].async { bad("synchronous helpers cannot start or consume async operations", n.pos); }
    } else if n.kind == gs::UNARY {
        if gs::eq(n.text, "-") && n.a >= 0 && gs::nodes[n.a].kind == gs::NUM {
            let signed_text = gs::cat(gs::store("-"), gs::nodes[n.a].text);
            let signed, signed_ok = parse_int(gs::view(signed_text));
            if !signed_ok { bad("async integer literal exceeds i64 range", n.pos); }
            if signed == (-9223372036854775807 - 1) { e.kind = gs::NUM; e.text = gs::number(signed); e.typ = gs::INT_TYPE; return add(e); }
        }
        e.a = expression(n.a, env, depth + 1); e.typ = if gs::eq(n.text, "!") { gs::BOOL_TYPE } else { gs::INT_TYPE };
        if expressions[e.a].typ != e.typ { let expected_name = source_type_name(e.typ); let actual_name = source_type_name(expressions[e.a].typ); var message: u8[>..] = []; format(message, "async unary operator ", gs::view(n.text), " expects ", gs::view(expected_name), ", received ", gs::view(actual_name)); bad(message, n.pos); }
    } else if n.kind == gs::BINARY {
        let division = gs::eq(n.text, "/") || gs::eq(n.text, "%");
        if division && !functions[current].async { bad("division/remainder are outside the first async profile", n.pos); }
        e.a = expression(n.a, env, depth + 1); e.b = expression(n.b, env, depth + 1);
        if (expressions[e.a].typ >= gs::RECORD_BASE && expressions[e.a].typ < gs::ENUM_BASE) || (expressions[e.b].typ >= gs::RECORD_BASE && expressions[e.b].typ < gs::ENUM_BASE) { bad("record operators are not supported; read a scalar field", n.pos); }
        let logical = gs::eq(n.text, "&&") || gs::eq(n.text, "||");
        let comparison = gs::eq(n.text, "==") || gs::eq(n.text, "!=") || gs::eq(n.text, "<") || gs::eq(n.text, ">") || gs::eq(n.text, "<=") || gs::eq(n.text, ">=");
        if expressions[e.a].typ != expressions[e.b].typ { let left_name = source_type_name(expressions[e.a].typ); let right_name = source_type_name(expressions[e.b].typ); var message: u8[>..] = []; format(message, "async binary operator ", gs::view(n.text), " requires matching operands: left ", gs::view(left_name), ", right ", gs::view(right_name)); bad(message, n.pos); }
        if logical && expressions[e.a].typ != gs::BOOL_TYPE { let actual_name = source_type_name(expressions[e.a].typ); var message: u8[>..] = []; format(message, "async binary operator ", gs::view(n.text), " requires bool operands, received ", gs::view(actual_name)); bad(message, n.pos); }
        if !logical && !comparison && expressions[e.a].typ != gs::INT_TYPE { let actual_name = source_type_name(expressions[e.a].typ); var message: u8[>..] = []; format(message, "async binary operator ", gs::view(n.text), " requires i64 operands, received ", gs::view(actual_name)); bad(message, n.pos); }
        if comparison && !gs::eq(n.text, "==") && !gs::eq(n.text, "!=") && expressions[e.a].typ != gs::INT_TYPE { let actual_name = source_type_name(expressions[e.a].typ); var message: u8[>..] = []; format(message, "async binary operator ", gs::view(n.text), " requires i64 operands, received ", gs::view(actual_name)); bad(message, n.pos); }
        if division && literal_zero_node(n.b) { bad("division or remainder by literal zero is not supported", gs::nodes[n.b].pos); }
        e.typ = if logical || comparison { gs::BOOL_TYPE } else { gs::INT_TYPE };
    } else if n.kind == gs::CONDITIONAL {
        e.a = expression(n.a, env, depth + 1); e.b = expression(n.b, env, depth + 1); e.c = expression(n.c, env, depth + 1);
        if expressions[e.a].typ != gs::BOOL_TYPE { let actual_name = source_type_name(expressions[e.a].typ); var message: u8[>..] = []; format(message, "async conditional test requires bool, received ", gs::view(actual_name)); bad(message, n.pos); }
        if expressions[e.b].typ != expressions[e.c].typ { let yes_name = source_type_name(expressions[e.b].typ); let no_name = source_type_name(expressions[e.c].typ); var message: u8[>..] = []; format(message, "async conditional branches must match: true branch ", gs::view(yes_name), ", false branch ", gs::view(no_name)); bad(message, n.pos); }
        e.typ = expressions[e.b].typ;
    } else if n.kind != gs::NUM && n.kind != gs::BOOL { bad("unsupported expression in scalar async profile", n.pos); }
    return add(e);
}
recursive fn lower_block(body: gs::List, var env: Env, depth: i64 = 0, loop_depth: i64 = 0) -> bool {
    if depth > 16 { bad("async control-flow lowering limit exceeded"); }
    var p = body.head; var returned = false;
    while p >= 0 {
        let n = gs::nodes[gs::edges[p].value]; if returned { bad("unreachable statements after return", n.pos); }
        let expression_begin = expressions.len; let value = if n.kind == BREAK || n.kind == CONTINUE { -1 } else { expression(n.a, env) };
        if n.kind == LET {
            check_local_annotation(n, expressions[value].typ);
            let unawaited_async = async_expression(value) && !n.flag;
            if n.b == 1 && unawaited_async { bad("mutable local async initializers require await", n.pos); }
            if unawaited_async && mutable_read_expression(value) { bad("unawaited async expressions cannot read mutable locals; snapshot the value first or use await", n.pos); }
            let needs_cell = n.b == 1 && body_mutates(body, n.text);
            let aliases_async = unawaited_async || (n.flag && n.b == 1 && !needs_cell);
            let local = if aliases_async { value } else { add(Expr { kind: if n.b == 1 { MUTABLE } else { LOCAL }, a: value, typ: expressions[value].typ }) };
            let target = if aliases_async { -1 } else { local };
            bind(env, n.text, local, n.b == 1, n.member_name_pos); instructions.push(Instruction { kind: if n.flag { WAIT } else { LET }, expression: value, aux: target });
        } else if n.kind == MUTATE {
            let root_name = mutation_root(n.text); let field_name = mutation_field(n.text); let field_assignment = field_name.len > 0;
            let binding = binding_index(env, root_name);
            if binding < 0 { var message: u8[>..] = []; format(message, "unknown mutable local ", gs::view(root_name), "; declare var before assigning it"); bad(message, n.pos); }
            if !env.mutable[binding] { bad("only var locals may be reassigned", n.pos); }
            let target = env.values[binding];
            let replacement = gs::eq(n.aux, "="); let subtract = gs::eq(n.aux, "-="); let multiply = gs::eq(n.aux, "*="); let divide = gs::eq(n.aux, "/="); let modulo = gs::eq(n.aux, "%=");
            if field_assignment {
                if expressions[target].typ < gs::RECORD_BASE || expressions[target].typ >= gs::LIST_BASE { bad("record field updates require a declared record local", n.pos); }
                let async_rhs = async_expression(value);
                if async_rhs && !n.flag { bad("mutable record field async assignments require await", n.pos); }
                if async_rhs && mutable_read_expression(value) && !n.flag { bad("unawaited async field assignments cannot read mutable locals; snapshot the value first or use await", n.pos); }
                var path_cursor = n.list.head; var path_type = expressions[target].typ; let path_base = mutation_members.len; var path_count: i64 = 0;
                loop {
                    let path_id = gs::edges[path_cursor].value; let path_node = gs::nodes[path_id];
                    let member = gs::record_member(path_type, path_node.text, path_id);
                    let member_type = gs::nodes[member].a as i32; var field_index: i64 = 0; var field = gs::records[path_type - gs::RECORD_BASE].fields.head;
                    while field >= 0 && gs::edges[field].value != member { field_index++; field = gs::edges[field].next; }
                    mutation_members.push(field_index); path_count++;
                    if gs::edges[path_cursor].next < 0 { if !replacement && member_type != gs::INT_TYPE { bad(if subtract { "record field -= requires an i64 leaf" } else if multiply { "record field *= requires an i64 leaf" } else if divide { "record field /= requires an i64 leaf" } else if modulo { "record field %= requires an i64 leaf" } else { "record field += requires an i64 leaf" }, n.pos); } if expressions[value].typ != member_type { bad_assignment_type(n.text, member_type, expressions[value].typ, n.pos, true); } break; }
                    if member_type < gs::RECORD_BASE || member_type >= gs::LIST_BASE { gs::error_node(gs::cat(gs::store("nested record paths require record-valued intermediate fields; received "), source_type_name(member_type)), path_node); }
                    path_type = member_type; path_cursor = gs::edges[path_cursor].next;
                }
                instructions.push(Instruction { kind: MUTATE, expression: value, aux: target, member_base: path_base, member_count: path_count, replace: replacement, subtract: subtract, multiply: multiply, divide: divide, modulo: modulo });
                p = gs::edges[p].next; continue;
            }
            if replacement && expressions[target].typ != gs::INT_TYPE && expressions[target].typ != gs::BOOL_TYPE && expressions[target].typ != gs::STRING_TYPE && !(expressions[target].typ >= gs::RECORD_BASE && expressions[target].typ < gs::LIST_BASE) && expressions[target].typ < gs::ENUM_BASE { bad("mutable assignment supports only i64, bool, bounded string, fieldless enum or declared record locals", n.pos); }
            if !replacement && expressions[target].typ != gs::INT_TYPE { bad(if subtract { "-= supports i64 accumulators only" } else if multiply { "*= supports i64 accumulators only" } else if divide { "/= supports i64 accumulators only" } else if modulo { "%= supports i64 accumulators only" } else { "+= supports i64 accumulators only" }, n.pos); }
            if expressions[target].typ != expressions[value].typ { bad_assignment_type(root_name, expressions[target].typ, expressions[value].typ, n.pos); }
            let async_rhs = async_expression(value);
            if replacement && async_rhs && !n.flag { bad("mutable local async assignments require await", n.pos); }
            if async_rhs && mutable_read_expression(value) && !n.flag { bad("unawaited async expressions cannot read mutable locals; snapshot the value first or use await", n.pos); }
            instructions.push(Instruction { kind: MUTATE, expression: value, aux: target, replace: replacement, subtract: subtract, multiply: multiply, divide: divide, modulo: modulo });
        } else if n.kind == LOOP {
            if n.flag {
                if expressions[value].typ != gs::BOOL_TYPE { bad_control_type("async while condition", gs::BOOL_TYPE, expressions[value].typ, gs::nodes[n.a].pos); }
                let init = instructions.len; instructions.push(Instruction { kind: LOOP_INIT, expression: value, while_loop: true });
                let body_start = instructions.len; let body_begin = expressions.len;
                var loop_env = env;
                let body_returned = lower_block(n.list, loop_env, depth + 1, loop_depth + 1); let body_end = expressions.len;
                var reset_begin = if expression_begin < expressions.len { expressions[expression_begin].slot } else { if body_begin < body_end { expressions[body_begin].slot } else { 0 } };
                if body_begin < body_end && expressions[body_begin].slot < reset_begin { reset_begin = expressions[body_begin].slot; }
                // An empty body still needs to invalidate temporaries created
                // by the dynamic condition. Otherwise an awaited predicate's
                // first result remains cached on the next LOOP_INIT pass.
                let reset_end = if body_begin < body_end { expressions[body_end - 1].slot + 1 } else if expression_begin < body_begin { expressions[body_begin - 1].slot + 1 } else { 0 };
                // Re-evaluate the condition after every body pass; unlike a
                // counted for-loop this target is the LOOP_INIT instruction.
                instructions.push(Instruction { kind: LOOP_NEXT, expression: value, target: init, begin: reset_begin, end: reset_end, while_loop: true });
                instructions[init].target = instructions.len;
                let loop_end = instructions.len;
                for at in body_start..loop_end - 1 {
                    if instructions[at].kind == BREAK { instructions[at].kind = JUMP; instructions[at].target = loop_end; }
                    else if instructions[at].kind == CONTINUE { instructions[at].kind = JUMP; instructions[at].target = loop_end - 1; }
                }
            } else {
                if expressions[value].typ != gs::INT_TYPE { bad_control_type(if n.b >= 0 { "async for range start" } else { "async for loop count" }, gs::INT_TYPE, expressions[value].typ, gs::nodes[n.a].pos); }
                let range_end = if n.b >= 0 { expression(n.b, env) } else { -1 };
                if range_end >= 0 && expressions[range_end].typ != gs::INT_TYPE { bad_control_type("async for range end", gs::INT_TYPE, expressions[range_end].typ, gs::nodes[n.b].pos); }
                let loop_var = add(Expr { kind: LOOPVAR, text: n.text, typ: gs::INT_TYPE });
                // Only a mutable source cell can change under LOOP_NEXT.
                // Other expressions already retain a stable frame value.
                let bound = if range_end >= 0 { range_end } else { value };
                let loop_limit = if expressions[bound].kind == MUTABLE { add(Expr { kind: LOOPVAR, typ: gs::INT_TYPE }) } else { bound };
                let init = instructions.len; instructions.push(Instruction { kind: LOOP_INIT, expression: value, aux: loop_var, range_end: range_end, limit: loop_limit, ranged: range_end >= 0 });
                let body_start = instructions.len; let body_begin = expressions.len;
                var loop_env = env;
                bind(loop_env, n.text, loop_var, false, n.pos);
                let body_returned = lower_block(n.list, loop_env, depth + 1, loop_depth + 1); let body_end = expressions.len;
                let reset_begin = if body_begin < body_end { expressions[body_begin].slot } else { 0 };
                let reset_end = if body_begin < body_end { expressions[body_end - 1].slot + 1 } else { 0 };
                instructions.push(Instruction { kind: LOOP_NEXT, expression: loop_var, target: body_start, aux: loop_limit, begin: reset_begin, end: reset_end, ranged: range_end >= 0 });
                instructions[init].target = instructions.len;
                let loop_end = instructions.len;
                for at in body_start..loop_end - 1 {
                    if instructions[at].kind == BREAK { instructions[at].kind = JUMP; instructions[at].target = loop_end; }
                    else if instructions[at].kind == CONTINUE { instructions[at].kind = JUMP; instructions[at].target = loop_end - 1; }
                }
            }
        } else if n.kind == BRANCH {
            if expressions[value].typ != gs::BOOL_TYPE { bad_control_type("async if condition", gs::BOOL_TYPE, expressions[value].typ, gs::nodes[n.a].pos); }
            let branch = instructions.len; instructions.push(Instruction { kind: BRANCH, expression: value });
            let yes = lower_block(n.list, env, depth + 1, loop_depth);
            let jump = instructions.len; instructions.push(Instruction { kind: JUMP }); instructions[branch].target = instructions.len;
            let no = lower_block(n.attrs, env, depth + 1, loop_depth); instructions[jump].target = instructions.len; returned = yes && no;
        } else {
            if n.kind == BREAK || n.kind == CONTINUE {
                if loop_depth <= 0 { bad(if n.kind == BREAK { "break is only valid inside an async for loop" } else { "continue is only valid inside an async for loop" }, n.pos); }
                instructions.push(Instruction { kind: n.kind });
            } else {
                if n.kind == PRINT && expressions[value].typ >= gs::RECORD_BASE && expressions[value].typ < gs::ENUM_BASE { bad("print a scalar or string field; whole-record printing is not implemented"); }
                if n.kind == RET && expressions[value].typ != functions[current].result_type { bad_return(expressions[value].typ, gs::nodes[n.a].pos); }
                instructions.push(Instruction { kind: n.kind, expression: value }); if n.kind == RET { returned = true; }
            }
        }
        p = gs::edges[p].next;
    }
    return returned;
}
recursive fn visit(id: i64, depth: i64 = 0) {
    current = id;
    if depth > 16 { bad("async call graph depth exceeds 16; this is a bounded compiler limit, not a recursion diagnostic"); }
    if visits[id] == 1 {
        var start: i64 = depth; var i: i64 = 0;
        while i < depth { if visit_path[i] == id { start = i; break; } i++;
        }
        var message = gs::store("recursive/cyclic calls are outside the first async profile; cycle: ");
        i = start;
        while i < depth { if i > start { message = gs::cat(message, gs::store(" -> ")); } message = gs::cat(message, functions[visit_path[i]].name); i++; }
        if depth > start { message = gs::cat(message, gs::store(" -> ")); } message = gs::cat(message, functions[id].name);
        bad_text(message);
    }
    if visits[id] == 2 { return; } visits[id] = 1;
    visit_path[depth] = id;
    let f = functions[id];
    for i in f.count { let e = expressions[f.first + i]; if e.kind == gs::CALL && e.imported < 0 { visit(e.callee, depth + 1); } }
    visits[id] = 2;
}
// Resolve synchronous statements with copied lexical environments, using the
// same expression checker. Lowered nodes are separate from the authored AST.
recursive fn lower_sync(body: gs::List, var env: Env, depth: i64 = 0) -> gs::List, bool {
    if depth > 16 { bad("synchronous helper block nesting exceeds 16"); }
    var result = gs::List {}; var returned = false; var p = body.head;
    while p >= 0 {
        var node = gs::nodes[gs::edges[p].value];
        if returned { bad("unreachable statements after return", node.pos); }
        if node.flag || (node.kind != LET && node.kind != RET && node.kind != BRANCH) { bad("synchronous helpers support pure let bindings, if/else and return; await and effects require async functions", node.pos); }
        let value = expression(node.a, env);
        if sync_imported_unsupported(value) { bad("synchronous helpers only support imported i64/bool/fieldless-enum helpers; use an async helper for richer imported signatures", node.pos); }
        if sync_record_expression(value) { bad("synchronous helpers do not support record literals or record-valued member operations; use an async helper or read scalar inputs", node.pos); }
        if node.kind == LET {
            check_local_annotation(node, expressions[value].typ);
            let local = add(Expr { kind: LOCAL, a: value, typ: expressions[value].typ });
            bind(env, node.text, local, false, node.member_name_pos); node.a = local;
        } else if node.kind == RET {
            if expressions[value].typ != functions[current].result_type { bad_return(expressions[value].typ, gs::nodes[node.a].pos); }
            node.a = value; returned = true;
        } else {
            if expressions[value].typ != gs::BOOL_TYPE { bad_control_type("synchronous helper if condition", gs::BOOL_TYPE, expressions[value].typ, gs::nodes[node.a].pos); }
            let yes, yes_returned = lower_sync(node.list, env, depth + 1);
            let no, no_returned = lower_sync(node.attrs, env, depth + 1);
            node.a = value; node.list = yes; node.attrs = no; returned = yes_returned && no_returned;
        }
        gs::append(result, gs::node(node)); p = gs::edges[p].next;
    }
    return result, returned;
}
recursive fn sync_record_expression(id: i64) -> bool {
    if id < 0 { return false; }
    let e = expressions[id];
    if e.kind == gs::RECORD { return true; }
    if e.kind == gs::MEMBER && e.callee >= gs::RECORD_BASE && e.callee < gs::LIST_BASE { return true; }
    if e.kind == gs::CALL || e.kind == gs::RECORD {
        var p = e.args.head; while p >= 0 { if sync_record_expression(gs::edges[p].value) { return true; } p = gs::edges[p].next; }
    } else if e.kind == LOCAL || e.kind == gs::MEMBER || e.kind == gs::UNARY {
        if e.a >= 0 && sync_record_expression(e.a) { return true; }
    } else if e.kind == gs::BINARY {
        if e.a >= 0 && sync_record_expression(e.a) { return true; }
        if e.b >= 0 && sync_record_expression(e.b) { return true; }
    } else if e.kind == gs::CONDITIONAL {
        if e.a >= 0 && sync_record_expression(e.a) { return true; }
        if e.b >= 0 && sync_record_expression(e.b) { return true; }
        if e.c >= 0 && sync_record_expression(e.c) { return true; }
    }
    return false;
}
fn lower(root: gs::Text, library: bool = false) -> i64 {
    for f, i in functions {
        current = i; if f.external { continue; }
        functions[i].first = expressions.len; functions[i].start = instructions.len;
        var env = Env {}; for p in f.arity { bind(env, parameter_name(f, p), add(Expr { kind: ARG, a: p, typ: parameter_type(f, p) })); }
        if !f.async {
            let body, returned = lower_sync(f.body, env); functions[i].sync_body = body;
            if !returned { bad_missing_return(); }
        } else if !lower_block(f.body, env) { bad_missing_return(); }
        functions[i].end = instructions.len; functions[i].count = expressions.len - functions[i].first;
        if functions[i].end - functions[i].start > 64 { bad("async function exceeds 64 control-flow instructions"); }
    }
    for f, i in functions { visit(i); }
    var entry = find(root);
    if library { entry = -1; for f, i in functions { if f.async && !f.external { entry = i; break; } } }
    if entry < 0 { gs::fail("unknown async entry function"); }
    current = entry; if !functions[entry].async || functions[entry].external { bad("async entry must have a defined async fn body"); }
    if !library && (functions[entry].public_arity != 1 || parameter_type(functions[entry], if functions[entry].context { 1 } else { 0 }) != gs::INT_TYPE) { bad("standalone async client entry still requires one i64 parameter; use a wrapper entry"); }
    return entry;
}
fn value(id: i64) -> gs::Text {
    return gs::cat(gs::store("m.frames[slot].values["), gs::number(expressions[id].slot), gs::store("]"));
}
recursive fn frame_need(index: i64, depth: i64 = 0) -> i64 {
    if depth > 16 { return 16; }
    var count: i64 = 1;
    let fun = functions[index];
    for j in fun.count {
        let e = expressions[fun.first + j];
        if e.kind == gs::CALL && e.imported < 0 && e.callee >= 0 && functions[e.callee].async && !functions[e.callee].external {
            count += frame_need(e.callee, depth + 1);
            if count >= 16 { return 16; }
        }
    }
    return count;
}
fn frame_limit() -> i64 {
    // A caller may dispatch the same helper more than once before either
    // result arrives. Sum call-site multiplicity recursively, then take the
    // largest requirement across every generated callable entry.
    var limit: i64 = 1;
    for fun, i in functions { if fun.async && !fun.external && (!remote_servers || !fun.server_only || fun.server) { limit = max(limit, frame_need(i)); } }
    return min(16, max(1, limit));
}
fn value_limit() -> i64 {
    var limit: i64 = 1;
    for fun in functions { if fun.count > limit { limit = fun.count; } }
    // Slot zero is also used for an external/remote completion packet.
    return min(64, max(1, limit));
}
fn typed(id: i64) -> gs::Text {
    let v = value(id);
    if expressions[id].typ == gs::REQUEST_CONTEXT_TYPE { return gs::store("m.context"); }
    if expressions[id].typ == gs::STRING_TYPE { return gs::cat(gs::store("av::get_text(m.payloads,"), v, gs::store(")")); }
    return if expressions[id].typ == gs::BOOL_TYPE { gs::cat(gs::store("("), v, gs::store(" != 0)")) } else { v };
}
fn sync_inline_enum(typ: i32) -> bool {
    if typ < gs::ENUM_BASE { return false; }
    for c in gs::view(gs::imported_enums[typ - gs::ENUM_BASE].name) { if c == ':' { return false; } }
    return true;
}
fn sync_helper_type(typ: i32) -> gs::Text {
    if typ == gs::STRING_TYPE { return gs::store("av::Text"); }
    if sync_inline_enum(typ) { return gs::store("i64"); }
    return gs::type_name(typ);
}
fn sync_uses_enums(fun: const Function&) -> bool {
    if fun.result_type >= gs::ENUM_BASE { return true; }
    for parameter in fun.arity { if parameter_type(fun, parameter) >= gs::ENUM_BASE { return true; } }
    return false;
}
fn sync_frame_bridge_needed(function: i64) -> bool {
    if !sync_uses_enums(functions[function]) { return false; }
    for caller in functions {
        if !caller.async || caller.external { continue; }
        for index in caller.count { let expr = expressions[caller.first + index]; if expr.kind == gs::CALL && expr.imported < 0 && expr.callee == function { return true; } }
    }
    return false;
}
// Frames and inline enums use ordinals. Imported enums retain nominal Goose
// helper types, including direct typed component expressions. Both forms are
// validated when crossing the asynchronous frame boundary.
fn emit_sync_frame_bridge(out: u8[>..]&, function: i64) {
    let fun = functions[function];
    let result_type = if fun.result_type >= gs::ENUM_BASE { gs::store("i64") } else if fun.result_type == gs::STRING_TYPE { gs::store("av::Text") } else { gs::type_name(fun.result_type) };
    let empty_result = if fun.result_type == gs::STRING_TYPE { gs::store("av::Text {}") } else if fun.result_type == gs::BOOL_TYPE { gs::store("false") } else { gs::store("0") };
    format(out, "fn sync_frame_", function, "(m:Program&");
    for parameter in fun.arity {
        let typ = parameter_type(fun, parameter); let name = if parameter == 0 { gs::store("argument") } else { gs::cat(gs::store("argument"), gs::number(parameter)) };
        format(out, ",", gs::view(name), ":", gs::view(if typ >= gs::ENUM_BASE { gs::store("i64") } else if typ == gs::STRING_TYPE { gs::store("av::Text") } else { gs::type_name(typ) }));
    }
    format(out, ") -> ", gs::view(result_type), " {\n");
    for parameter in fun.arity {
        let typ = parameter_type(fun, parameter); if typ < gs::ENUM_BASE { continue; }
        let name = if parameter == 0 { gs::store("argument") } else { gs::cat(gs::store("argument"), gs::number(parameter)) };
        let info = gs::imported_enums[typ - gs::ENUM_BASE]; var edge = info.members.head; assert(edge >= 0);
        format(out, "    let enum_", parameter, ":", gs::view(sync_helper_type(typ)), "="); var first = true;
        while edge >= 0 { let member = gs::imported_members[gs::edges[edge].value]; if !first { out.append(" else "); } format(out, "if ", gs::view(name), "==", member.value, " { ", gs::view(if sync_inline_enum(typ) { gs::number(member.value) } else { member.name }), " }"); first = false; edge = gs::edges[edge].next; }
        format(out, " else { f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return ", gs::view(empty_result), "; };\n");
    }
    out.append(if fun.result_type >= gs::ENUM_BASE { "    let result=" } else { "    return " }); format(out, "sync_", function, "(");
    for parameter in fun.arity { if parameter > 0 { out.push(','); } if parameter_type(fun, parameter) >= gs::ENUM_BASE { format(out, "enum_", parameter); } else { out.append("argument"); if parameter > 0 { format(out, parameter); } } }
    out.append(");\n");
    if fun.result_type >= gs::ENUM_BASE {
        let info = gs::imported_enums[fun.result_type - gs::ENUM_BASE]; var edge = info.members.head;
        while edge >= 0 { let member = gs::imported_members[gs::edges[edge].value]; format(out, "    if result==", gs::view(if sync_inline_enum(fun.result_type) { gs::number(member.value) } else { member.name }), " { return ", member.value, "; }\n"); edge = gs::edges[edge].next; }
        out.append("    f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return 0;\n");
    }
    out.append("}\n");
}
recursive fn sync_value(id: i64) -> gs::Text {
    let e = expressions[id];
    if e.kind == LOCAL { return gs::cat(gs::store("sync_local_"), gs::number(e.slot)); }
    if e.kind == ARG { return if e.a == 0 { gs::store("argument") } else { gs::cat(gs::store("argument"), gs::number(e.a)) }; }
    if e.kind == gs::STRING { return gs::cat(gs::store("av::text("), gs::quoted(e.text), gs::store(")")); }
    if e.kind == gs::NUM {
        if e.typ >= gs::ENUM_BASE {
            if sync_inline_enum(e.typ) { return e.text; }
            let ordinal, valid = parse_int(gs::view(e.text)); assert(valid);
            let info = gs::imported_enums[e.typ - gs::ENUM_BASE]; var edge = info.members.head;
            while edge >= 0 { let member = gs::imported_members[gs::edges[edge].value]; if member.value == ordinal { return member.name; } edge = gs::edges[edge].next; }
            gs::fail("invalid synchronous enum literal");
        }
        return e.text;
    }
    if e.kind == gs::BOOL { return gs::store(if e.a == 1 { "true" } else { "false" }); }
    if e.kind == gs::MEMBER && e.callee == gs::STRING_TYPE { return gs::cat(gs::store("("), sync_value(e.a), gs::store(").len")); }
    if e.kind == gs::CALL {
        if e.imported >= 0 {
            let imported = gs::imported_functions[e.imported]; var code = gs::cat(imported.module, gs::store("::"), imported.name, gs::store("(")); var p = e.args.head; var first = true;
            while p >= 0 { let arg = sync_value(gs::edges[p].value); if !first { code = gs::cat(code, gs::store(",")); } first = false; code = gs::cat(code, arg); p = gs::edges[p].next; }
            return gs::cat(code, gs::store(")"));
        }
        var code = gs::cat(gs::store("sync_"), gs::number(e.callee), gs::store("(")); var p = e.args.head; var first = true;
        while p >= 0 { let arg = sync_value(gs::edges[p].value); if !first { code = gs::cat(code, gs::store(",")); } first = false; code = gs::cat(code, arg); p = gs::edges[p].next; }
        return gs::cat(code, gs::store(")"));
    }
    if e.kind == gs::UNARY { return gs::cat(gs::store("("), e.text, gs::store("("), sync_value(e.a), gs::store("))")); }
    if e.kind == gs::BINARY { return gs::cat(gs::store("("), sync_value(e.a), e.text, sync_value(e.b), gs::store(")")); }
    return gs::cat(gs::store("(if "), sync_value(e.a), gs::store(" { "), sync_value(e.b), gs::store(" } else { "), sync_value(e.c), gs::store(" })"));
}
fn require(out: u8[>..]&, id: i64) { format(out, "    if !eval_", id, "(m,slot) { return false; }\n"); }
recursive fn emit_sync_block(out: u8[>..]&, body: gs::List) {
    var p = body.head;
    while p >= 0 {
        let node = gs::nodes[gs::edges[p].value];
        if node.kind == LET { format(out, "    let ", gs::view(sync_value(node.a)), "=", gs::view(sync_value(expressions[node.a].a)), ";\n"); }
        else if node.kind == RET { format(out, "    return ", gs::view(sync_value(node.a)), ";\n"); }
        else {
            format(out, "    if ", gs::view(sync_value(node.a)), " {\n"); emit_sync_block(out, node.list); out.append("    }\n");
            if node.attrs.count > 0 { out.append("    else {\n"); emit_sync_block(out, node.attrs); out.append("    }\n"); }
        }
        p = gs::edges[p].next;
    }
}
fn emit_eval(out: u8[>..]&, id: i64) {
    let e = expressions[id];
    format(out, "fn eval_", id, "(m:Program&,slot:i64) -> bool {\n    if !f::running(m) { return false; }\n    if m.frames[slot].ready[", e.slot, "] { return true; }\n    m.frames[slot].enabled[", e.slot, "]=true;\n");
    if e.kind == LOOPVAR || e.kind == MUTABLE || e.kind == LOCAL {
        out.append("    return false;\n}\n");
        return;
    }
    var code = gs::Text {};
    if e.kind == ARG {
        code = if e.typ == gs::REQUEST_CONTEXT_TYPE { gs::store("m.context") } else { gs::cat(gs::store("m.arguments[m.frames[slot].argument_base+"), gs::number(e.a), gs::store("]")) };
        if e.typ == gs::BOOL_TYPE { code = gs::cat(gs::store("("), code, gs::store(" != 0)")); }
    }
    else if e.kind == gs::STRING { code = gs::cat(gs::store("f::text(m,"), gs::quoted(e.text), gs::store(")")); }
    else if e.kind == gs::RECORD {
        var p = e.args.head; var args = gs::Text {};
        out.append("    var members_ready=true;\n");
        while p >= 0 { let arg = gs::edges[p].value; format(out, "    if !eval_", arg, "(m,slot) { members_ready=false; }\n"); args = gs::cat(args, value(arg), gs::store(",")); p = gs::edges[p].next; }
        out.append("    if !members_ready { return false; }\n");
        code = gs::cat(gs::store("f::record(m,"), gs::number(e.typ), gs::store(",["), args, gs::store("])"));
    } else if e.kind == gs::MEMBER {
        if e.callee == gs::STRING_TYPE { require(out, e.a); code = gs::cat(gs::store("("), typed(e.a), gs::store(").len")); } else if e.callee == gs::REQUEST_CONTEXT_TYPE {
            require(out, e.a); code = gs::cat(support_namespace, gs::store("::context_"), if e.b == 0 { gs::store("user_id") } else { gs::store("authenticated") }, gs::store("(m.context)"));
        } else {
            require(out, e.a); code = gs::cat(gs::store("av::member(m.payloads,"), value(e.a), gs::store(","), gs::number(e.callee), gs::store(","), gs::number(e.b), gs::store(")"));
            if e.typ == gs::BOOL_TYPE { code = gs::cat(gs::store("("), code, gs::store(" != 0)")); }
        }
    }
    else if e.kind == gs::NUM { code = e.text; }
    else if e.kind == gs::BOOL { code = gs::store(if e.a == 1 { "true" } else { "false" }); }
    else if e.kind == gs::CALL {
        if e.imported >= 0 {
            out.append("    var imported_ready=true;\n"); var imported_arg = e.args.head; var imported_first = true; var imported_call = gs::cat(gs::store("gsx_import_"), gs::number(e.imported), gs::store("(m"));
            while imported_arg >= 0 { let arg = gs::edges[imported_arg].value; format(out, "    if !eval_", arg, "(m,slot) { imported_ready=false; }\n"); imported_call = gs::cat(imported_call, gs::store(","), value(arg)); imported_arg = gs::edges[imported_arg].next; imported_first = false; }
            out.append("    if !imported_ready { return false; }\n"); code = if e.typ == gs::BOOL_TYPE { gs::cat(gs::store("("), imported_call, gs::store(") != 0)")) } else { gs::cat(imported_call, gs::store(")")) };
        } else {
            let target = functions[e.callee]; var p = e.args.head; var arguments: u8[>..] = []; var sync_arguments: u8[>..] = []; var first = true;
            out.append("    var arguments_ready=true;\n");
            while p >= 0 {
                let arg = gs::edges[p].value;
                format(out, "    if !eval_", arg, "(m,slot) { arguments_ready=false; }\n");
                if !first { arguments.push(','); sync_arguments.push(','); } first = false; arguments.append(gs::view(value(arg))); sync_arguments.append(gs::view(typed(arg))); p = gs::edges[p].next;
            }
            out.append("    if !arguments_ready { return false; }\n");
            if !target.async {
                if target.external {
                    code = gs::cat(support_namespace, gs::store("::"), target.name, gs::store("("));
                    p = e.args.head; var external_first = true;
                    while p >= 0 {
                        let arg = gs::edges[p].value; if !external_first { code = gs::cat(code, gs::store(",")); } external_first = false;
                        if expressions[arg].typ == gs::STRING_TYPE {
                            let name = gs::cat(gs::store("native_text_"), gs::number(p));
                            format(out, "    let ", gs::view(name), "=av::get_text(m.payloads,", gs::view(value(arg)), ");\n");
                            code = gs::cat(code, gs::store("av::view("), name, gs::store(")"));
                        }
                        else { code = gs::cat(code, typed(arg)); }
                        p = gs::edges[p].next;
                    }
                    code = gs::cat(code, gs::store(")"));
                } else {
                    code = gs::cat(gs::store(if sync_uses_enums(target) { "sync_frame_" } else { "sync_" }), gs::number(e.callee), gs::store(if sync_uses_enums(target) { if target.arity > 0 { "(m," } else { "(m" } } else { "(" }), gs::store(sync_arguments), gs::store(")"));
                    if e.typ == gs::STRING_TYPE {
                        format(out, "    let helper_text=", gs::view(code), ";\n");
                        if sync_uses_enums(target) { out.append("    if !f::running(m) { return false; }\n"); }
                        code = gs::store("f::text(m,av::view(helper_text))");
                    }
                }
            }
            else {
                format(out, "    if !m.frames[slot].started[", e.slot, "] {\n        let task=");
                if target.external { format(out, "q::start(m.scope,m.pool,", gs::view(support_namespace), "::request(", gs::view(gs::quoted(target.name)), ",", gs::view(value(e.a)), "));\n"); }
                else { format(out, "f::spawn_arguments(m,", e.callee, ",["); if target.context && !remote_servers { out.append("m.context,"); } format(out, arguments, "]);\n"); }
                format(out, "        if !f::running(m) { return false; }\n        m.frames[slot].tasks[", e.slot, "]=task; m.frames[slot].started[", e.slot, "]=true; m.frames[slot].waiting[", e.slot, "]=true; m.changed=true;\n    }\n    return f::value(m,slot,", e.slot, ");\n}\n"); return;
            }
        }
    } else if e.kind == gs::CONDITIONAL {
        require(out, e.a); format(out, "    if ", gs::view(typed(e.a)), " {\n"); require(out, e.b);
        format(out, "        ", gs::view(value(id)), "=", gs::view(value(e.b)), ";\n    } else {\n"); require(out, e.c);
        format(out, "        ", gs::view(value(id)), "=", gs::view(value(e.c)), ";\n    }\n");
    } else {
        if e.kind == gs::UNARY { require(out, e.a); code = gs::cat(e.text, gs::store("("), typed(e.a), gs::store(")")); }
        else {
            let short = gs::eq(e.text, "&&") || gs::eq(e.text, "||");
            if short {
                require(out, e.a);
                format(out, "    if ", gs::view(value(e.a)), if gs::eq(e.text, "&&") { " == 0" } else { " != 0" }, " { ", gs::view(value(id)), "=", gs::view(value(e.a)), "; m.frames[slot].ready[", e.slot, "]=true; m.changed=true; return true; }\n");
                require(out, e.b); code = gs::cat(gs::store("("), typed(e.a), e.text, typed(e.b), gs::store(")"));
            } else {
                // Pure arithmetic/comparison operands are independent
                // readiness dependencies. Evaluate both before returning so
                // an async call on the right can dispatch while a pure
                // derivation on the left is still waiting. Short-circuit
                // operators stay above as explicit control-flow barriers.
                out.append("    var operands_ready=true;\n");
                format(out, "    if !eval_", e.a, "(m,slot) { operands_ready=false; }\n");
                format(out, "    if !eval_", e.b, "(m,slot) { operands_ready=false; }\n");
                out.append("    if !operands_ready { return false; }\n");
                if gs::eq(e.text, "/") || gs::eq(e.text, "%") {
                    let left = typed(e.a); let right = typed(e.b);
                    format(out, "    if ", gs::view(right), " == 0 || (", gs::view(left), " == (-9223372036854775807 - 1) && ", gs::view(right), " == -1) { f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return false; }\n");
                }
                code = gs::cat(gs::store("("), typed(e.a), e.text, typed(e.b), gs::store(")"));
            }
        }
    }
    if code.len > 0 {
        format(out, "    ", gs::view(value(id)), "=");
        if e.typ == gs::BOOL_TYPE { format(out, "if ", gs::view(code), " { 1 } else { 0 }"); } else { out.append(gs::view(code)); }
        out.append(";\n");
    }
    out.append("    if !f::running(m) { return false; }\n");
    format(out, "    m.frames[slot].ready[", e.slot, "]=true; m.changed=true; return true;\n}\n");
}
// Payload layouts/codecs are generated from the same shared record declarations.
// Nested records keep child object handles and consume the versioned field
// stream recursively; they are not flattened into the public record type.
fn imported_foreign_name(typ: i32) -> gs::Text {
    for imported in gs::imported_records { if imported.typ == typ { return imported.foreign; } }
    return gs::Text {};
}
fn imported_field_handle(handle: gs::Text, typ: i32, index: i64) -> gs::Text {
    return gs::cat(gs::store("av::member(m.payloads,"), handle, gs::store(","), gs::number(typ), gs::store(","), gs::number(index), gs::store(")"));
}
fn emit_imported_enum_argument(out: u8[>..]&, typ: i32, ordinal: gs::Text, target: gs::Text) {
    if typ < gs::ENUM_BASE || typ - gs::ENUM_BASE >= gs::imported_enums.len { gs::fail("invalid imported enum field type"); }
    let info = gs::imported_enums[typ - gs::ENUM_BASE]; var edge = info.members.head; var first = true;
    if edge < 0 { gs::fail("imported enum record field has no members"); }
    format(out, "    let ", gs::view(target), ":", gs::view(info.name), "=");
    while edge >= 0 {
        let item = gs::imported_members[gs::edges[edge].value];
        if first { format(out, "if ", gs::view(ordinal), "==", item.value, " { ", gs::view(item.name), " }"); first = false; }
        else { format(out, " else if ", gs::view(ordinal), "==", item.value, " { ", gs::view(item.name), " }"); }
        edge = gs::edges[edge].next;
    }
    if first { out.append(" { f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return 0; }\n"); }
    else { out.append(" else { f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return 0; };\n"); }
}
recursive fn emit_nested_imported_argument_prepare(out: u8[>..]&, typ: i32, handle: gs::Text, prefix: gs::Text) {
    let record = gs::records[typ - gs::RECORD_BASE]; format(out, "    if !valid_record_", typ - gs::RECORD_BASE, "(m,", gs::view(handle), ") { f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return 0; }\n");
    var field = record.fields.head; var index: i64 = 0;
    while field >= 0 {
        let member = gs::nodes[gs::edges[field].value]; let child = imported_field_handle(handle, typ, index); let name = gs::cat(prefix, gs::store("f"), gs::number(index), gs::store("_"));
        if member.a >= gs::RECORD_BASE && member.a < gs::LIST_BASE { emit_nested_imported_argument_prepare(out, member.a as i32, child, gs::cat(name, gs::store("_"))); }
        else if member.a == gs::STRING_TYPE {
            let cap = gs::imported_record_text_cap(typ, index);
            format(out, "    let ", gs::view(name), "_text=av::get_text(m.payloads,", gs::view(child), "); let ", gs::view(name), "_bytes=av::view(", gs::view(name), "_text); if ", gs::view(name), "_bytes.len > ", cap, " { f::stop(m,q::FAILED,q::Error{kind:q::CAPACITY}); return 0; } var ", gs::view(name), ":u8[..", cap, "] = []; ", gs::view(name), ".append(", gs::view(name), "_bytes);\n");
        } else if member.a >= gs::ENUM_BASE { emit_imported_enum_argument(out, member.a as i32, child, name); }
        index++; field = gs::edges[field].next;
    }
}
recursive fn append_imported_argument_value(out: u8[>..]&, typ: i32, handle: gs::Text, prefix: gs::Text) {
    let foreign = imported_foreign_name(typ); if foreign.len == 0 { gs::fail("nested imported record has no foreign nominal type", gs::position); } let record = gs::records[typ - gs::RECORD_BASE]; format(out, gs::view(foreign), " {");
    var field = record.fields.head; var index: i64 = 0; var first = true;
    while field >= 0 {
        let member = gs::nodes[gs::edges[field].value]; let child = imported_field_handle(handle, typ, index); let name = gs::cat(prefix, gs::store("f"), gs::number(index), gs::store("_"));
        if !first { out.append(","); } first = false; format(out, " ", gs::view(member.text), ": ");
        if member.a >= gs::RECORD_BASE && member.a < gs::LIST_BASE { append_imported_argument_value(out, member.a as i32, child, gs::cat(name, gs::store("_"))); }
        else if member.a == gs::STRING_TYPE { out.append(gs::view(name)); }
        else if member.a == gs::BOOL_TYPE { format(out, "av::member(m.payloads,", gs::view(handle), ",", typ, ",", index, ") != 0"); }
        else if member.a >= gs::ENUM_BASE { out.append(gs::view(name)); }
        else { format(out, "av::member(m.payloads,", gs::view(handle), ",", typ, ",", index, ")"); }
        field = gs::edges[field].next; index++;
    }
    out.append(" }");
}
recursive fn emit_imported_result_value(out: u8[>..]&, typ: i32, source: gs::Text, slot: i64, next_slot: i64) -> i64 {
    let foreign = imported_foreign_name(typ); if foreign.len == 0 { gs::fail("nested imported record has no foreign nominal type"); }
    let record = gs::records[typ - gs::RECORD_BASE]; var field = record.fields.head; var field_index: i64 = 0; var next = next_slot; var first = true; var values: gs::Text[8] = [gs::Text {}; 8];
    while field >= 0 {
        let member = gs::nodes[gs::edges[field].value]; let access = gs::cat(source, gs::store("."), member.text); first = false;
        if member.a >= gs::RECORD_BASE && member.a < gs::LIST_BASE {
            let child_slot = next; let after_child = emit_imported_result_value(out, member.a as i32, access, child_slot, child_slot + 1); values[field_index] = gs::cat(gs::store("result_"), gs::number(child_slot)); next = after_child;
        } else if member.a == gs::STRING_TYPE {
            let text_slot = next; next++; let cap = gs::imported_record_text_cap(typ, field_index);
            format(out, "    if ", gs::view(access), ".len > ", cap, " { f::stop(m,q::FAILED,q::Error{kind:q::CAPACITY}); m.payloads.count=saved_count; m.payloads.used=saved_used; return 0; } let result_", text_slot, "=f::text(m,", gs::view(access), "[..", gs::view(access), ".len]); if !f::running(m) { m.payloads.count=saved_count; m.payloads.used=saved_used; return 0; }\n");
            values[field_index] = gs::cat(gs::store("result_"), gs::number(text_slot));
        } else if member.a == gs::BOOL_TYPE { values[field_index] = gs::cat(gs::store("if "), access, gs::store(" { 1 } else { 0 }")); }
        else if member.a >= gs::ENUM_BASE {
            let result_slot = next; next++; let info = gs::imported_enums[member.a - gs::ENUM_BASE]; var edge = info.members.head; var first_member = true;
            if edge < 0 { gs::fail("imported enum record result field has no members"); }
            format(out, "    let result_", result_slot, "=");
            while edge >= 0 {
                let item = gs::imported_members[gs::edges[edge].value];
                if first_member { format(out, "if ", gs::view(access), " == ", gs::view(item.name), " { ", item.value, " }"); first_member = false; }
                else { format(out, " else if ", gs::view(access), " == ", gs::view(item.name), " { ", item.value, " }"); }
                edge = gs::edges[edge].next;
            }
            if first_member { format(out, " { f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); m.payloads.count=saved_count; m.payloads.used=saved_used; return 0; }\n"); }
            else { format(out, " else { f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); m.payloads.count=saved_count; m.payloads.used=saved_used; return 0; };\n"); }
            values[field_index] = gs::cat(gs::store("result_"), gs::number(result_slot));
        }
        else { values[field_index] = access; }
        field_index++; field = gs::edges[field].next;
    }
    var joined: u8[>..] = []; for i in record.fields.count { if i > 0 { joined.push(','); } joined.append(gs::view(values[i])); }
    format(out, "    let result_", slot, "=f::record(m,", typ, ",[", joined, "]); if !f::running(m) { m.payloads.count=saved_count; m.payloads.used=saved_used; return 0; }\n");
    return next;
}
fn emit_imported_helpers(out: u8[>..]&) {
    for imported_fn, imported_index in gs::imported_functions {
        if remote_servers && imported_server_start >= 0 && imported_index >= imported_server_start { continue; }
        format(out, "fn gsx_import_", imported_index, "(m:Program&");
        for parameter in imported_fn.arity { format(out, ",p", parameter, ":i64"); }
        out.append(") -> i64 {\n");
        for parameter in imported_fn.arity {
            if gs::imported_parameter_type(imported_fn, parameter) == gs::STRING_TYPE { format(out, "    if !av::valid_text_handle(m.payloads,p", parameter, ") { f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return 0; } let text_", parameter, "=av::get_text(m.payloads,p", parameter, ");\n"); }
            else if gs::imported_parameter_type(imported_fn, parameter) >= gs::RECORD_BASE && gs::imported_parameter_type(imported_fn, parameter) < gs::LIST_BASE {
                var foreign_name = gs::Text {}; for imported_record in gs::imported_records { if imported_record.typ == gs::imported_parameter_type(imported_fn, parameter) { foreign_name = imported_record.foreign; } }
                let record = gs::records[gs::imported_parameter_type(imported_fn, parameter) - gs::RECORD_BASE]; var field = record.fields.head; var field_index: i64 = 0;
                format(out, "    if !av::valid_record_handle(m.payloads,p", parameter, ",", gs::imported_parameter_type(imported_fn, parameter), ",", record.fields.count, ") { f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return 0; }\n");
                if gs::imported_record_has_nested(gs::imported_parameter_type(imported_fn, parameter)) {
                    emit_nested_imported_argument_prepare(out, gs::imported_parameter_type(imported_fn, parameter), gs::cat(gs::store("p"), gs::number(parameter)), gs::cat(gs::store("arg_"), gs::number(parameter), gs::store("_")));
                    var arg_value: u8[>..] = []; append_imported_argument_value(arg_value, gs::imported_parameter_type(imported_fn, parameter), gs::cat(gs::store("p"), gs::number(parameter)), gs::cat(gs::store("arg_"), gs::number(parameter), gs::store("_"))); format(out, "    let arg_", parameter, "="); out.append(arg_value); out.append(";\n");
                } else {
                    var prep = record.fields.head; var prep_index: i64 = 0;
                    while prep >= 0 { let prep_member = gs::nodes[gs::edges[prep].value]; if prep_member.a == gs::STRING_TYPE { let cap = gs::imported_record_text_cap(gs::imported_parameter_type(imported_fn, parameter), prep_index); format(out, "    if !av::valid_text_handle(m.payloads,av::member(m.payloads,p", parameter, ",", gs::imported_parameter_type(imported_fn, parameter), ",", prep_index, ")) { f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return 0; } var arg_", parameter, "_f", prep_index, ":u8[..", cap, "] = []; let arg_", parameter, "_f", prep_index, "_text=av::get_text(m.payloads,av::member(m.payloads,p", parameter, ",", gs::imported_parameter_type(imported_fn, parameter), ",", prep_index, ")); let arg_", parameter, "_f", prep_index, "_bytes=av::view(arg_", parameter, "_f", prep_index, "_text); if arg_", parameter, "_f", prep_index, "_bytes.len > ", cap, " { f::stop(m,q::FAILED,q::Error{kind:q::CAPACITY}); return 0; } arg_", parameter, "_f", prep_index, ".append(arg_", parameter, "_f", prep_index, "_bytes);\n"); } else if prep_member.a == gs::BOOL_TYPE { format(out, "    if av::member(m.payloads,p", parameter, ",", gs::imported_parameter_type(imported_fn, parameter), ",", prep_index, ") != 0 && av::member(m.payloads,p", parameter, ",", gs::imported_parameter_type(imported_fn, parameter), ",", prep_index, ") != 1 { f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return 0; }\n"); } prep_index++; prep = gs::edges[prep].next; }
                    var enum_prep = record.fields.head; var enum_index: i64 = 0;
                    while enum_prep >= 0 { let enum_member = gs::nodes[gs::edges[enum_prep].value]; if enum_member.a >= gs::ENUM_BASE { emit_imported_enum_argument(out, enum_member.a as i32, gs::cat(gs::store("av::member(m.payloads,p"), gs::number(parameter), gs::store(","), gs::number(gs::imported_parameter_type(imported_fn, parameter)), gs::store(","), gs::number(enum_index), gs::store(")")), gs::cat(gs::store("arg_"), gs::number(parameter), gs::store("_f"), gs::number(enum_index))); } enum_index++; enum_prep = gs::edges[enum_prep].next; }
                    format(out, "    let arg_", parameter, "=", gs::view(foreign_name), "{");
                    var first = true;
                    while field >= 0 { let member = gs::nodes[gs::edges[field].value]; if !first { out.append(","); } first = false; format(out, " ", gs::view(member.text), ": "); if member.a == gs::STRING_TYPE { format(out, "arg_", parameter, "_f", field_index); } else if member.a == gs::BOOL_TYPE { format(out, "if av::member(m.payloads,p", parameter, ",", gs::imported_parameter_type(imported_fn, parameter), ",", field_index, ") != 0 { true } else { false }"); } else if member.a >= gs::ENUM_BASE { format(out, "arg_", parameter, "_f", field_index); } else { format(out, "av::member(m.payloads,p", parameter, ",", gs::imported_parameter_type(imported_fn, parameter), ",", field_index, ")"); } field_index++; field = gs::edges[field].next; }
                    out.append(" };\n");
                }
            }
        }
        var result_is_record = imported_fn.result >= gs::RECORD_BASE && imported_fn.result < gs::LIST_BASE;
        var result_is_text = imported_fn.result == gs::STRING_TYPE;
        var result_is_enum = imported_fn.result >= gs::ENUM_BASE;
        for parameter in imported_fn.arity {
            if gs::imported_parameter_type(imported_fn, parameter) >= gs::ENUM_BASE {
                let enum_info = gs::imported_enums[gs::imported_parameter_type(imported_fn, parameter) - gs::ENUM_BASE]; format(out, "    let enum_", parameter, ":", gs::view(enum_info.name), "=if p", parameter, "==", gs::imported_members[gs::edges[enum_info.members.head].value].value, " { ", gs::view(gs::imported_members[gs::edges[enum_info.members.head].value].name), " }");
                var member_edge = gs::edges[enum_info.members.head].next;
                while member_edge >= 0 { let member = gs::imported_members[gs::edges[member_edge].value]; format(out, " else if p", parameter, "==", member.value, " { ", gs::view(member.name), " }"); member_edge = gs::edges[member_edge].next; }
                out.append(" else { f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return 0; };\n");
            }
        }
        if result_is_record || result_is_text { out.append("    let saved_count=m.payloads.count; let saved_used=m.payloads.used;\n"); }
        if result_is_record { format(out, "    let foreign=", gs::view(imported_fn.module), "::", gs::view(imported_fn.name), "("); }
        else if result_is_text { format(out, "    let foreign:u8[>..]=", gs::view(imported_fn.module), "::", gs::view(imported_fn.name), "("); }
        else if result_is_enum { format(out, "    let foreign:", gs::view(gs::type_name(imported_fn.result)), "=", gs::view(imported_fn.module), "::", gs::view(imported_fn.name), "("); }
        else if imported_fn.result == gs::BOOL_TYPE { format(out, "    let foreign:bool=", gs::view(imported_fn.module), "::", gs::view(imported_fn.name), "("); }
        else { format(out, "    return ", gs::view(imported_fn.module), "::", gs::view(imported_fn.name), "("); }
        for parameter in imported_fn.arity { if parameter > 0 { out.append(","); } if gs::imported_parameter_type(imported_fn, parameter) == gs::STRING_TYPE { format(out, "av::view(text_", parameter, ")"); } else if gs::imported_parameter_type(imported_fn, parameter) >= gs::RECORD_BASE && gs::imported_parameter_type(imported_fn, parameter) < gs::LIST_BASE { format(out, "arg_", parameter); } else if gs::imported_parameter_type(imported_fn, parameter) >= gs::ENUM_BASE { format(out, "enum_", parameter); } else if gs::imported_parameter_type(imported_fn, parameter) == gs::BOOL_TYPE { format(out, "p", parameter, " != 0"); } else { format(out, "p", parameter); } }
        if !result_is_record && !result_is_text && !result_is_enum {
            if imported_fn.result == gs::BOOL_TYPE { out.append("); return if foreign { 1 } else { 0 };\n}\n"); }
            else { out.append(");\n}\n"); }
            continue;
        }
        if result_is_enum {
            out.append("); "); let enum_info = gs::imported_enums[imported_fn.result - gs::ENUM_BASE]; var member_edge = enum_info.members.head;
            while member_edge >= 0 { let member = gs::imported_members[gs::edges[member_edge].value]; format(out, "if foreign == ", gs::view(member.name), " { return ", member.value, "; } "); member_edge = gs::edges[member_edge].next; }
            out.append("f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return 0;\n}\n"); continue;
        }
        out.append(");\n");
        if result_is_text { out.append("    let result=f::text(m,foreign); if !f::running(m) { m.payloads.count=saved_count; m.payloads.used=saved_used; return 0; } return result;\n}\n"); continue; }
        let next_result = emit_imported_result_value(out, imported_fn.result, gs::store("foreign"), 0, 1);
        format(out, "    return result_0;\n}\n");
    }
}
fn emit_async_record_helpers(out: u8[>..]&) {
    for record, i in gs::records {
        let typ = gs::RECORD_BASE + i as i32;
        format(out, "fn valid_record_", i, "(m:const Program&,handle:i64) -> bool {\n        if !av::valid_record_handle(m.payloads,handle,", typ, ",", record.fields.count, ") { return false; }\n");
        var p = record.fields.head; var j: i64 = 0;
        while p >= 0 {
            let member = gs::nodes[gs::edges[p].value];
            format(out, "        let v", j, "=av::member(m.payloads,handle,", typ, ",", j, ");\n");
            if member.a == gs::STRING_TYPE { format(out, "        if !av::valid_text_handle(m.payloads,v", j, ") { return false; }\n"); }
            else if member.a == gs::BOOL_TYPE { format(out, "        if v", j, "!=0 && v", j, "!=1 { return false; }\n"); }
            else if member.a >= gs::ENUM_BASE { let check = gs::imported_enum_ordinal_valid(member.a as i32, gs::cat(gs::store("v"), gs::number(j))); format(out, "        if !", gs::view(check), " { return false; }\n"); }
            else if member.a >= gs::RECORD_BASE && member.a < gs::LIST_BASE { format(out, "        if !valid_record_", member.a - gs::RECORD_BASE, "(m,v", j, ") { return false; }\n"); }
            j++; p = gs::edges[p].next;
        }
        out.append("        return true;\n}\n");
    }
    for record, i in gs::records {
        let typ = gs::RECORD_BASE + i as i32;
        format(out, "fn decode_record_", i, "(m:Program&,r:av::Reader&,body:const u8[:]) -> i64,bool {\n");
        var p = record.fields.head; var j: i64 = 0;
        while p >= 0 {
            let member = gs::nodes[gs::edges[p].value];
            if member.a >= gs::RECORD_BASE && member.a < gs::LIST_BASE { format(out, "        let v", j, ",ok", j, "=decode_record_", member.a - gs::RECORD_BASE, "(m,r,body); if !ok", j, " { return 0,false; }\n"); }
            else if member.a == gs::STRING_TYPE { format(out, "        let s", j, "=av::string(r,body); if !r.ok { return 0,false; } let v", j, "=f::text(m,av::view(s", j, ")); if v", j, "==0 { return 0,false; }\n"); }
            else { format(out, "        let v", j, "=av::", if member.a == gs::BOOL_TYPE { "boolean" } else { "integer" }, "(r,body);\n"); if member.a >= gs::ENUM_BASE { let check = gs::imported_enum_ordinal_valid(member.a as i32, gs::cat(gs::store("v"), gs::number(j))); format(out, "        if !r.ok || !", gs::view(check), " { return 0,false; }\n"); } }
            j++; p = gs::edges[p].next;
        }
        out.append("        if !r.ok { return 0,false; }\n        let h=f::record(m,"); format(out, typ, ",[");
        for k in j { if k > 0 { out.push(','); } format(out, "v", k); }
        out.append("]); return h,h!=0;\n}\n");
    }
    for record, i in gs::records {
        let typ = gs::RECORD_BASE + i as i32;
        format(out, "fn encode_record_", i, "(out:u8[>..]&,m:const Program&,value:i64) -> bool {\n        if !av::has(m.payloads,value,", typ, ",", record.fields.count, ") { return false; }\n");
        var p = record.fields.head; var j: i64 = 0;
        while p >= 0 {
            let member = gs::nodes[gs::edges[p].value]; format(out, "        let v", j, "=av::member(m.payloads,value,", typ, ",", j, ");\n");
            if member.a >= gs::RECORD_BASE && member.a < gs::LIST_BASE { format(out, "        if !encode_record_", member.a - gs::RECORD_BASE, "(out,m,v", j, ") { return false; }\n"); }
            else if member.a == gs::STRING_TYPE { format(out, "        if !av::valid_text_handle(m.payloads,v", j, ") { return false; } let t", j, "=av::get_text(m.payloads,v", j, "); av::write_string(out,t", j, ");\n"); }
            else if member.a == gs::BOOL_TYPE { format(out, "        if v", j, "!=0 && v", j, "!=1 { return false; } format(out,v", j, "!=0,\"\\n\");\n"); }
            else if member.a >= gs::ENUM_BASE { let check = gs::imported_enum_ordinal_valid(member.a as i32, gs::cat(gs::store("v"), gs::number(j))); format(out, "        if !", gs::view(check), " { return false; } format(out,v", j, ",\"\\n\");\n"); }
            else { format(out, "        format(out,v", j, ",\"\\n\");\n"); }
            j++; p = gs::edges[p].next;
        }
        out.append("        return true;\n}\n");
    }
    for record, i in gs::records {
        let typ = gs::RECORD_BASE + i as i32; format(out, "fn json_record_", i, "(out:u8[>..]&,m:const Program&,value:i64) { out.push('{');\n");
        var p = record.fields.head; var j: i64 = 0;
        while p >= 0 {
            let member = gs::nodes[gs::edges[p].value]; if j > 0 { out.append("        out.push(',');\n"); }
            format(out, "        out.append(", gs::view(gs::quoted(gs::cat(gs::quoted(member.text), gs::store(":")))), "); let v", j, "=av::member(m.payloads,value,", typ, ",", j, ");\n");
            if member.a >= gs::RECORD_BASE && member.a < gs::LIST_BASE { format(out, "        json_record_", member.a - gs::RECORD_BASE, "(out,m,v", j, ");\n"); }
            else if member.a == gs::STRING_TYPE { format(out, "        let t", j, "=av::get_text(m.payloads,v", j, "); json::format_string(out,av::view(t", j, "));\n"); }
            else if member.a == gs::BOOL_TYPE { format(out, "        format(out,v", j, "!=0);\n"); }
            else { format(out, "        format(out,v", j, ");\n"); }
            j++; p = gs::edges[p].next;
        }
        out.append("        out.push('}'); }\n");
    }
}
fn emit_payload_code(out: u8[>..]&) {
    out.append("fn response_function(m:const Program&,ticket:q::Token) -> i32 {\n");
    if remote_servers { for fun, i in functions { if fun.server {
        format(out, "    for slot in m.frames.len { if m.frames[slot].active && m.frames[slot].function==", i, " && q::same(m.frames[slot].tasks[0].ticket,ticket) { return ", i, "; } }\n");
    } } }
    for caller, index in functions {
        if remote_servers && caller.server_only { continue; }
        for j in caller.count {
            let e = expressions[caller.first + j];
            if e.kind != gs::CALL || e.imported >= 0 { continue; }
            let target = functions[e.callee];
            if !target.external || !target.async || target.result_type == gs::INT_TYPE { continue; }
            format(out, "    for slot in m.frames.len { if m.frames[slot].active && m.frames[slot].function==", index, " && q::same(m.frames[slot].tasks[", e.slot, "].ticket,ticket) { return ", e.callee, "; } }\n");
        }
    }
    out.append("    return -1;\n}\nfn decode_payload(m:Program&,function:i32,body:const u8[:]) -> i64,bool {\n    if body.len>4096 { return 0,false; } var r=av::Reader{};\n");
    for fun, i in functions {
        if fun.result_type < gs::STRING_TYPE || !((remote_servers && fun.server) || (fun.external && fun.async && (!remote_servers || !fun.server_only))) { continue; }
        format(out, "    if function==", i, " {\n        if av::line(r,body)!=\"GSX1\" { return 0,false; }\n");
        if fun.result_type >= gs::ENUM_BASE {
            let check = gs::imported_enum_ordinal_valid(fun.result_type, gs::store("value"));
            out.append("        let value=av::integer(r,body);\n"); format(out, "        if !r.ok || !", gs::view(check), " || r.at!=body.len { return 0,false; }\n        return value,true;\n");
        } else if fun.result_type == gs::STRING_TYPE {
            out.append("        let value=av::string(r,body); if !r.ok || r.at!=body.len { return 0,false; }\n        let h=f::text(m,av::view(value)); return h,h!=0;\n");
        } else {
            format(out, "        let saved_count=m.payloads.count; let saved_used=m.payloads.used; let h,ok=decode_record_", fun.result_type - gs::RECORD_BASE, "(m,r,body); if !ok || r.at!=body.len { m.payloads.count=saved_count; m.payloads.used=saved_used; return 0,false; } return h,h!=0;\n");
        }
        out.append("    }\n");
    }
    out.append("    return 0,false;\n}\nfn encode_result(out:u8[>..]&,m:const Program&,function:i32) -> bool {\n    let value=m.outcome.value; let typ=return_type(function);\n    if typ==1 { format(out,value); return true; }\n    if typ==2 { if value!=0 && value!=1 { return false; } format(out,value!=0); return true; }\n");
    for enum_type, enum_index in gs::imported_enums {
        let check = gs::imported_enum_ordinal_valid(enum_type.typ, gs::store("value"));
        format(out, "    if typ==", enum_type.typ, " { out.append(\"GSX1\\n\"); if !", gs::view(check), " { return false; } format(out,value,\"\\n\"); return true; }\n");
    }
    out.append("    out.append(\"GSX1\\n\");\n    if typ==3 { if !av::has(m.payloads,value,3,2) { return false; } let text=av::get_text(m.payloads,value); av::write_string(out,text); return true; }\n");
    for record, i in gs::records {
        let typ = gs::RECORD_BASE + i as i32;
        format(out, "    if typ==", typ, " { return encode_record_", i, "(out,m,value); }\n");
    }
    out.append("    return false;\n}\nfn json_result(out:u8[>..]&,m:const Program&,typ:i32,value:i64) {\n    if typ==3 { let text=av::get_text(m.payloads,value); json::format_string(out,av::view(text)); return; }\n");
    for record, i in gs::records { let typ = gs::RECORD_BASE + i as i32; format(out, "    if typ==", typ, " { json_record_", i, "(out,m,value); return; }\n"); }
    out.append("    if typ==2 { format(out,value!=0); } else { format(out,value); }\n}\n");
}
// Native host DTOs and encoders share the authoring record schema with decoders.
fn emit_native_values(module: gs::Text) -> u8[>..] {
    var out: u8[>..] = [];
    format(out, "namespace ", gs::view(module), ";\nimport std;\nimport async_tasks from ", gs::view(gs::quoted(runtime_path)), ";\nimport async_tasks.async_values;namespace av=async_values;\n");
    out.append("fn encode_text(out:u8[>..]&,value:av::Text) -> bool { if !av::valid(value) {return false;}out.append(\"GSX1\\n\");av::write_string(out,value);return true;}\n");
    for record, i in gs::records {
        let name = gs::type_name(gs::RECORD_BASE + i as i32);
        format(out, "struct ", gs::view(name), " {\n"); var edge = record.fields.head;
        while edge >= 0 { let field = gs::nodes[gs::edges[edge].value]; format(out, "    ", gs::view(field.text), ":", gs::view(if field.a == gs::STRING_TYPE { gs::store("av::Text") } else { gs::type_name(field.a as i32) }), ",\n"); edge = gs::edges[edge].next; }
        format(out, "}\nfn encode_", gs::view(name), "(out:u8[>..]&,value:const ", gs::view(name), "&) -> bool {\n"); edge = record.fields.head;
        while edge >= 0 { let field = gs::nodes[gs::edges[edge].value]; if field.a == gs::STRING_TYPE { format(out, "    if !av::valid(value.", gs::view(field.text), ") {return false;}\n"); } edge = gs::edges[edge].next; }
        out.append("    out.append(\"GSX1\\n\");\n"); edge = record.fields.head;
        while edge >= 0 { let field = gs::nodes[gs::edges[edge].value]; if field.a == gs::STRING_TYPE { format(out, "    av::write_string(out,value.", gs::view(field.text), ");\n"); } else { format(out, "    format(out,value.", gs::view(field.text), ",\"\\n\");\n"); } edge = gs::edges[edge].next; }
        out.append("    return true;\n}\n");
    }
    return out;
}
fn emit_model(module: gs::Text, entry: i64) -> u8[>..] {
    var out: u8[>..] = [];
    format(out, "// Compiler-generated scalar async frames. No handwritten application graph.\nnamespace ", gs::view(module), ";\nimport std;\nimport async_tasks from ", gs::view(gs::quoted(runtime_path)), ";\nimport async_tasks.async_frames;\nimport async_tasks.async_values;\nnamespace av=async_values;\nimport json;\n");
    for imported, imported_index in gs::imported_modules { if !(remote_servers && imported_server_module_start >= 0 && imported_index >= imported_server_module_start) && !imported.native_only { format(out, "import ", gs::view(imported.alias), " from \"", gs::view(gs::module_import_path(imported.path)), "\";\n"); } }
    var needs_support = false;
    for fun in functions { if (fun.external && (!remote_servers || !fun.server_only)) || (fun.context && !remote_servers) { needs_support = true; } }
    if needs_support { format(out, "import ", gs::view(support_namespace), ";\n"); }
    let frame_count = frame_limit(); let value_count = value_limit(); var argument_capacity: i64 = 1;
    for fun in functions { argument_capacity = max(argument_capacity, fun.arity); }
    // All owners now opt into the same later-turn continuation protocol. The
    // action and server emitters provide their own transport-aware adapters.
    let profile_yields = gs::async_mode || gs::async_view_mode || gs::actions_mode || server_functions_profile;
    format(out, "namespace q=async_tasks; namespace f=async_frames;\nconst FRAMES:i64=", frame_count, "; const VALUES:i64=", value_count, "; const YIELDS:bool=", profile_yields, ";\n");
    format(out, "struct Frame { active:bool=false,function:i32=-1,pc:i32=0,argument_base:i64=0,result:q::Task<i64> = q::Task<i64> {},returning:bool=false,returned:i64=0,values:i64[", value_count, "]=[0;", value_count, "],ready:bool[", value_count, "]=[false;", value_count, "],enabled:bool[", value_count, "]=[false;", value_count, "],started:bool[", value_count, "]=[false;", value_count, "],waiting:bool[", value_count, "]=[false;", value_count, "],tasks:q::Task<i64>[", value_count, "]=[q::Task<i64> {};", value_count, "] }\n");
    format(out, "struct Program { payloads:av::Store=av::Store{},context:i64=0,argument_capacity:i64=", argument_capacity, ",arguments:i64[", frame_count * argument_capacity, "]=[0;", frame_count * argument_capacity, "],scope:q::Scope,pool:q::Store<i64>,frames:Frame[", frame_count, "],root:q::Task<i64>,outcome:q::Outcome<i64>,changed:bool=false,yielded:bool=false }\nfn empty() -> Program { Program { argument_capacity:", argument_capacity, ",arguments:[0;", frame_count * argument_capacity, "],scope:q::Scope{},pool:q::Store<i64>{owner:0,id:0,seed:0,cells:[q::Cell<i64>{value:0};32]},frames:[Frame{};", frame_count, "],root:q::Task<i64>{},outcome:q::Outcome<i64>{status:q::PENDING,value:0} } }\n");
    emit_imported_helpers(out);
    out.append("fn return_type(function:i32) -> i32 {\n");
    for fun, i in functions { if (!fun.external || (fun.async && fun.result_type != gs::INT_TYPE)) && (!remote_servers || !fun.server_only || fun.server) { format(out, "    if function==", i, " { return ", fun.result_type, "; }\n"); } }
    format(out, "    return ", gs::INT_TYPE, ";\n}\n");
    emit_async_record_helpers(out);
    emit_payload_code(out);
    out.append("fn boolean_response(m:const Program&,ticket:q::Token) -> bool {\n");
    if remote_servers {
        for fun, i in functions { if fun.server && fun.result_type == gs::BOOL_TYPE {
            format(out, "    for slot in m.frames.len { if m.frames[slot].active && m.frames[slot].function==", i, " && q::same(m.frames[slot].tasks[0].ticket,ticket) { return true; } }\n");
        } }
    }
    if external_values() { out.append("    if return_type(response_function(m,ticket))==2 { return true; }\n"); }
    out.append("    return false;\n}\n");
    for fun, i in functions {
        if fun.external || (remote_servers && fun.server_only && !fun.server) { continue; }
        if remote_servers && fun.server {
            format(out, "fn step_", i, "(m:Program&,slot:i64) {\n    if !m.frames[slot].started[0] {\n        var packet:u8[>..]=[]; format(packet,", gs::view(gs::quoted(server_urls[i])));
            if wire_v5() {
                out.append(",\"\\nGSXA1\\n\");\n        var body:u8[>..]=[];\n");
                for p in fun.public_arity {
                    let raw = gs::cat(gs::store("m.arguments[m.frames[slot].argument_base+"), gs::number(p), gs::store("]"));
                    let typ = parameter_type(fun, parameter_index(fun, p));
                    if typ == gs::STRING_TYPE { format(out, "        {let value=av::get_text(m.payloads,", gs::view(raw), ");av::write_string(body,value); }\n"); }
                    else if typ >= gs::RECORD_BASE && typ < gs::LIST_BASE {
                        let record = gs::records[typ - gs::RECORD_BASE];
                        format(out, "        body.append(\"R\\n\");\n");
                        var field = record.fields.head; var member_index: i64 = 0;
                        while field >= 0 { let member = gs::nodes[gs::edges[field].value]; var cell: u8[>..] = []; format(cell, "av::member(m.payloads,", gs::view(raw), ",", typ, ",", member_index, ")"); let cell_text = gs::store(cell); if member.a == gs::STRING_TYPE { format(out, "        {let value=av::get_text(m.payloads,", gs::view(cell_text), ");av::write_string(body,value); }\n"); } else { format(out, "        format(body,", gs::view(cell_text), if member.a == gs::BOOL_TYPE { "!=0" } else { "" }, ",\"\\n\");\n"); } member_index++; field = gs::edges[field].next; }
                    }
                    else { format(out, "        format(body,", gs::view(raw), if typ == gs::BOOL_TYPE { "!=0" } else { "" }, ",\"\\n\");\n"); }
                }
                out.append("        if body.len+6>384 {f::stop(m,q::FAILED,q::Error{kind:q::CAPACITY});return;}packet.append(body);\n");
            } else {
                if fun.public_arity == 0 { out.append(",\"\\n\""); }
                for p in fun.public_arity {
                    let raw = gs::cat(gs::store("m.arguments[m.frames[slot].argument_base+"), gs::number(p), gs::store("]")); format(out, ",\"\\n\",");
                    if parameter_type(fun, parameter_index(fun, p)) == gs::BOOL_TYPE { format(out, "if ", gs::view(raw), "!=0 {\"true\"}else{\"false\"}"); } else { out.append(gs::view(raw)); }
                } out.append(");\n");
            }
            out.append("        m.frames[slot].tasks[0]=q::start(m.scope,m.pool,q::request(2,packet)); m.frames[slot].started[0]=true;\n    }\n    if !f::value(m,slot,0) { return; }\n    m.frames[slot].returning=true; m.frames[slot].returned=m.frames[slot].values[0]; f::finish(m,slot);\n}\n");
            continue;
        }
        if !fun.async {
            format(out, "fn sync_", i, "(");
            for p in fun.arity { if p > 0 { out.push(','); } format(out, "argument"); if p > 0 { format(out, p); } let typ = parameter_type(fun, p); format(out, ":", gs::view(sync_helper_type(typ))); }
            format(out, ") -> ", gs::view(sync_helper_type(fun.result_type)), " {\n");
            emit_sync_block(out, fun.sync_body); out.append("}\n"); if sync_frame_bridge_needed(i) { emit_sync_frame_bridge(out, i); } continue;
        }
        for j in fun.count { emit_eval(out, fun.first + j); }
        format(out, "fn step_", i, "(m:Program&,slot:i64) {\n    if m.yielded { return; }\n");
        for j in fun.count { format(out, "    if m.frames[slot].enabled[", j, "] && !m.frames[slot].ready[", j, "] { eval_", fun.first + j, "(m,slot); }\n"); }
        out.append("    if !f::running(m) { return; }\n    if m.frames[slot].returning { f::finish(m,slot); return; }\n    for turn in 64 {\n");
        for pc in fun.end - fun.start {
            let ins = instructions[fun.start + pc]; format(out, "        if m.frames[slot].pc==", pc, " {\n");
            if ins.kind == LOOP_INIT {
                format(out, "            if !eval_", ins.expression, "(m,slot) { return; }\n");
                if ins.while_loop {
                    format(out, "            m.frames[slot].pc=if ", gs::view(typed(ins.expression)), " { ", pc + 1, " } else { ", ins.target - fun.start, " }; m.changed=true; continue;\n");
                } else if ins.ranged {
                    format(out, "            if !eval_", ins.range_end, "(m,slot) { return; }\n");
                    if ins.limit != ins.range_end { format(out, "            m.frames[slot].values[", expressions[ins.limit].slot, "]=", gs::view(value(ins.range_end)), "; m.frames[slot].ready[", expressions[ins.limit].slot, "]=true; m.frames[slot].enabled[", expressions[ins.limit].slot, "]=true;\n"); }
                    format(out, "            if ", gs::view(value(ins.expression)), " >= ", gs::view(value(ins.range_end)), " { m.frames[slot].pc=", ins.target - fun.start, "; } else { m.frames[slot].values[", expressions[ins.aux].slot, "]=", gs::view(value(ins.expression)), "; m.frames[slot].ready[", expressions[ins.aux].slot, "]=true; m.frames[slot].enabled[", expressions[ins.aux].slot, "]=true; m.frames[slot].pc=", pc + 1, "; }\n            m.changed=true; continue;\n");
                } else {
                    if ins.limit != ins.expression { format(out, "            m.frames[slot].values[", expressions[ins.limit].slot, "]=", gs::view(value(ins.expression)), "; m.frames[slot].ready[", expressions[ins.limit].slot, "]=true; m.frames[slot].enabled[", expressions[ins.limit].slot, "]=true;\n"); }
                    format(out, "            if ", gs::view(value(ins.expression)), " <= 0 { m.frames[slot].pc=", ins.target - fun.start, "; } else { m.frames[slot].values[", expressions[ins.aux].slot, "]=0; m.frames[slot].ready[", expressions[ins.aux].slot, "]=true; m.frames[slot].enabled[", expressions[ins.aux].slot, "]=true; m.frames[slot].pc=", pc + 1, "; }\n            m.changed=true; continue;\n");
                }
            } else if ins.kind == LOOP_NEXT {
                if ins.while_loop {
                    format(out, "            for drain in ", ins.begin, "..", ins.end, " { if m.frames[slot].enabled[drain] && m.frames[slot].started[drain] && !m.frames[slot].ready[drain] { if !f::value(m,slot,drain) { return; } } }\n");
                    format(out, "            for reset in ", ins.begin, "..", ins.end, " { m.frames[slot].ready[reset]=false; m.frames[slot].enabled[reset]=false; m.frames[slot].started[reset]=false; m.frames[slot].waiting[reset]=false; m.frames[slot].tasks[reset]=q::Task<i64>{}; }\n");
                    format(out, "            m.frames[slot].pc=", ins.target - fun.start, "; m.changed=true; continue;\n        }"); continue;
                }
                if ins.ranged {
                    format(out, "            if ", gs::view(value(ins.expression)), " >= ", gs::view(value(ins.aux)), " || ", gs::view(value(ins.expression)), " == 9223372036854775807 { m.frames[slot].pc=", pc + 1, "; } else {\n");
                    format(out, "                for drain in ", ins.begin, "..", ins.end, " { if m.frames[slot].enabled[drain] && m.frames[slot].started[drain] && !m.frames[slot].ready[drain] { if !f::value(m,slot,drain) { return; } } }\n");
                    format(out, "                for reset in ", ins.begin, "..", ins.end, " { m.frames[slot].ready[reset]=false; m.frames[slot].enabled[reset]=false; m.frames[slot].started[reset]=false; m.frames[slot].waiting[reset]=false; m.frames[slot].tasks[reset]=q::Task<i64>{}; }\n");
                    format(out, "                m.frames[slot].values[", expressions[ins.expression].slot, "]+=1; if m.frames[slot].values[", expressions[ins.expression].slot, "] >= ", gs::view(value(ins.aux)), " { m.frames[slot].pc=", pc + 1, "; } else { m.frames[slot].pc=", ins.target - fun.start, "; }\n            }\n");
                } else {
                    format(out, "            if ", gs::view(value(ins.expression)), "+1 < ", gs::view(value(ins.aux)), " {\n");
                    format(out, "                for drain in ", ins.begin, "..", ins.end, " { if m.frames[slot].enabled[drain] && m.frames[slot].started[drain] && !m.frames[slot].ready[drain] { if !f::value(m,slot,drain) { return; } } }\n");
                    format(out, "                for reset in ", ins.begin, "..", ins.end, " { m.frames[slot].ready[reset]=false; m.frames[slot].enabled[reset]=false; m.frames[slot].started[reset]=false; m.frames[slot].waiting[reset]=false; m.frames[slot].tasks[reset]=q::Task<i64>{}; }\n");
                    format(out, "                m.frames[slot].values[", expressions[ins.expression].slot, "]+=1; m.frames[slot].ready[", expressions[ins.expression].slot, "]=true; m.frames[slot].enabled[", expressions[ins.expression].slot, "]=true; m.frames[slot].pc=", ins.target - fun.start, ";\n            } else { m.frames[slot].pc=", pc + 1, "; }\n");
                }
                out.append("            m.changed=true; continue;\n");
                out.append("        }\n"); continue;
            } else if ins.kind == LET { format(out, "            eval_", ins.expression, "(m,slot);\n            if !f::running(m) { return; }\n"); if ins.aux >= 0 { format(out, "            if m.frames[slot].ready[", expressions[ins.expression].slot, "] { m.frames[slot].values[", expressions[ins.aux].slot, "]=m.frames[slot].values[", expressions[ins.expression].slot, "]; m.frames[slot].ready[", expressions[ins.aux].slot, "]=true; m.frames[slot].enabled[", expressions[ins.aux].slot, "]=true; }\n"); } }
            else if ins.kind == WAIT { format(out, "            if !eval_", ins.expression, "(m,slot) { return; }\n            if !f::running(m) { return; }\n"); if ins.aux >= 0 { format(out, "            m.frames[slot].values[", expressions[ins.aux].slot, "]=m.frames[slot].values[", expressions[ins.expression].slot, "]; m.frames[slot].ready[", expressions[ins.aux].slot, "]=true; m.frames[slot].enabled[", expressions[ins.aux].slot, "]=true;\n"); } }
            else if ins.kind == MUTATE {
                if ins.member_count > 0 {
                    var path_types: i32[>..] = []; var walk_type = expressions[ins.aux].typ;
                    for path_index in ins.member_count { path_types.push(walk_type); var walk_field = gs::records[walk_type - gs::RECORD_BASE].fields.head; var walk_i: i64 = 0; while walk_i < mutation_members[ins.member_base + path_index] { walk_field = gs::edges[walk_field].next; walk_i++; } walk_type = gs::nodes[gs::edges[walk_field].value].a as i32; }
                    let tag = gs::cat(gs::store("__mut_"), gs::number(ins.aux), gs::store("_"), gs::number(ins.member_base));
                    format(out, "            { let payload_count_before=m.payloads.count; let payload_used_before=m.payloads.used; if !m.frames[slot].ready[", expressions[ins.aux].slot, "] || !eval_", ins.expression, "(m,slot) { if !f::running(m) { m.payloads.count=payload_count_before; m.payloads.used=payload_used_before; } return; } var ", gs::view(tag), "=m.frames[slot].values[", expressions[ins.expression].slot, "]; ");
                    for path_index in ins.member_count - 1 { let prefix_handle = if path_index == 0 { gs::cat(gs::store("m.frames[slot].values["), gs::number(expressions[ins.aux].slot), gs::store("]")) } else { gs::cat(gs::store(gs::view(tag)), gs::store("_h"), gs::number(path_index - 1)) }; format(out, "let ", gs::view(tag), "_h", path_index, "=av::member(m.payloads,", gs::view(prefix_handle), ",", path_types[path_index], ",", mutation_members[ins.member_base + path_index], "); "); }
                    if !ins.replace {
                        let leaf_handle = if ins.member_count == 1 { gs::cat(gs::store("m.frames[slot].values["), gs::number(expressions[ins.aux].slot), gs::store("]")) } else { gs::cat(gs::store(gs::view(tag)), gs::store("_h"), gs::number(ins.member_count - 2)) };
                        let leaf_value = gs::cat(tag, gs::store("_leaf"));
                        format(out, "var ", gs::view(leaf_value), "=av::member(m.payloads,", gs::view(leaf_handle), ",", path_types[ins.member_count - 1], ",", mutation_members[ins.member_base + ins.member_count - 1], "); ");
                        if ins.divide || ins.modulo { format(out, "if ", gs::view(tag), " == 0 || (", gs::view(leaf_value), " == (-9223372036854775807 - 1) && ", gs::view(tag), " == -1) { m.payloads.count=payload_count_before; m.payloads.used=payload_used_before; f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return; } "); }
                        format(out, gs::view(tag), "=", gs::view(leaf_value), if ins.subtract { "-" } else if ins.multiply { "*" } else if ins.divide { "/" } else if ins.modulo { "%" } else { "+" }, gs::view(tag), "; ");
                    }
                    var reverse = ins.member_count; while reverse > 0 { reverse--; let handle = if reverse == 0 { gs::cat(gs::store("m.frames[slot].values["), gs::number(expressions[ins.aux].slot), gs::store("]")) } else { gs::cat(gs::store(gs::view(tag)), gs::store("_h"), gs::number(reverse - 1)) }; format(out, gs::view(tag), "=av::replace_member(m.payloads,", gs::view(handle), ",", path_types[reverse], ",", mutation_members[ins.member_base + reverse], ",", gs::view(tag), "); if ", gs::view(tag), "==0 { m.payloads.count=payload_count_before; m.payloads.used=payload_used_before; f::stop(m,q::FAILED,q::Error{kind:q::CAPACITY}); return; } "); }
                    format(out, "m.frames[slot].values[", expressions[ins.aux].slot, "]=", gs::view(tag), "; }\n"); path_types.clear();
                } else {
                    format(out, "            if !m.frames[slot].ready[", expressions[ins.aux].slot, "] || !eval_", ins.expression, "(m,slot) { return; }\n            m.frames[slot].values[", expressions[ins.aux].slot, "]");
                    if !ins.replace && (ins.divide || ins.modulo) { format(out, " = if m.frames[slot].values[", expressions[ins.expression].slot, "] == 0 || (m.frames[slot].values[", expressions[ins.aux].slot, "] == (-9223372036854775807 - 1) && m.frames[slot].values[", expressions[ins.expression].slot, "] == -1) { f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return; } else { m.frames[slot].values[", expressions[ins.aux].slot, "]", if ins.divide { " / " } else { " % " }, "m.frames[slot].values[", expressions[ins.expression].slot, "] };\n"); }
                    else if ins.replace { out.append(" = "); } else if ins.subtract { out.append(" -= "); } else if ins.multiply { out.append(" *= "); } else if ins.divide { out.append(" /= "); } else if ins.modulo { out.append(" %= "); } else { out.append(" += "); }
                    if !(ins.divide || ins.modulo) { format(out, "m.frames[slot].values[", expressions[ins.expression].slot, "];\n"); }
                }
                format(out, "            m.frames[slot].ready[", expressions[ins.aux].slot, "]=true; m.frames[slot].enabled[", expressions[ins.aux].slot, "]=true;\n");
            }
            else if ins.kind != JUMP { format(out, "            if !eval_", ins.expression, "(m,slot) { return; }\n"); }
            if ins.kind == RET { format(out, "            m.frames[slot].returning=true; m.frames[slot].returned=", gs::view(value(ins.expression)), "; m.changed=true; f::finish(m,slot); return;\n"); }
            else {
                if ins.kind == PRINT {
                    if expressions[ins.expression].typ == gs::STRING_TYPE { format(out, "            { let text=", gs::view(typed(ins.expression)), "; print(av::view(text)); }\n"); }
                    else { format(out, "            print(", gs::view(typed(ins.expression)), ");\n"); }
                }
                if ins.kind == BRANCH { format(out, "            m.frames[slot].pc=if ", gs::view(typed(ins.expression)), " { ", pc + 1, " } else { ", ins.target - fun.start, " };\n"); }
                else { format(out, "            m.frames[slot].pc=", if ins.kind == JUMP { ins.target - fun.start } else { pc + 1 }, ";\n"); }
                out.append("            m.changed=true; continue;\n");
            }
            out.append("        }\n");
        }
        out.append("        f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return;\n    }\n}\n");
    }
    out.append("fn service(m:Program&) {\n    f::settle(m); if m.yielded { return; }\n    for pass in 64 {\n        if !f::running(m) { return; }\n        m.changed=false;\n        for slot in m.frames.len {\n            if !f::running(m) { return; }\n            if !m.frames[slot].active { continue; }\n");
    for fun, i in functions { if fun.async && !fun.external && (!remote_servers || !fun.server_only || fun.server) { format(out, "            if m.frames[slot].function==", i, " { step_", i, "(m,slot); }\n"); } }
    out.append("        }\n        f::settle(m);\n        if !m.changed { return; }\n    }\n    if f::running(m) { if YIELDS { m.yielded=true; if !q::continue_later(m.scope) { m.yielded=false; f::stop(m,q::FAILED,m.scope.fatal); } } else { f::stop(m,q::FAILED,q::Error{kind:q::CAPACITY}); } }\n}\n");
    format(out, "const DEFAULT_TIMEOUT_MS:i64=", default_timeout_ms, ";\n");
    out.append("fn begin_arguments(function:i32,arguments:const i64[:],now:i64=0,timeout_ms:i64=DEFAULT_TIMEOUT_MS,payloads:av::Store=av::Store{},context:i64=0) -> Program {\n    var m=empty();m.context=context;m.payloads=payloads; m.scope=q::scope(); var valid=false;\n");
    for fun, i in functions { if fun.async && !fun.external && (!remote_servers || !fun.server_only || fun.server) {
        format(out, "    if function==", i, " && arguments.len==", fun.public_arity, " { valid=true;");
        for p in fun.public_arity { let source = parameter_index(fun, p); let typ = parameter_type(fun, source); if typ >= gs::ENUM_BASE { let expression = gs::cat(gs::store("arguments["), gs::number(p), gs::store("]")); let check = gs::imported_enum_ordinal_valid(typ, expression); format(out, " if !", gs::view(check), " {valid=false;}"); } }
        for p in fun.public_arity { let source = parameter_index(fun, p); let typ = parameter_type(fun, source); if typ == gs::BOOL_TYPE { format(out, " if arguments[", p, "]!=0 && arguments[", p, "]!=1 { valid=false; }"); } else if typ == gs::STRING_TYPE { format(out, " if !av::valid_text_handle(m.payloads,arguments[", p, "]) {valid=false;}"); } else if typ >= gs::RECORD_BASE && typ < gs::LIST_BASE { format(out, " if !valid_record_", typ - gs::RECORD_BASE, "(m,arguments[", p, "]) {valid=false;}"); } }
        out.append(" }\n");
    } }
    format(out, "    if !valid || !q::advance(m.scope,now) { f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return m; } m.pool=q::store(m.scope,0 as i64); var launch:i64[", argument_capacity, "]=[0;", argument_capacity, "]; var launch_count:i64=0;\n");
    for fun, i in functions { if fun.async && !fun.external && (!remote_servers || !fun.server_only || fun.server) {
        format(out, "    if function==", i, " { "); if fun.context && !remote_servers { out.append("launch[0]=m.context; "); for p in fun.public_arity { format(out, "launch[", p + 1, "]=arguments[", p, "]; "); } } else { for p in fun.public_arity { format(out, "launch[", p, "]=arguments[", p, "]; "); } } format(out, "launch_count=", if remote_servers { fun.public_arity } else { fun.arity }, "; }\n");
    } }
    out.append("    m.root=f::spawn_arguments(m,function,launch[..launch_count],timeout_ms); service(m); return m;\n}\n");
    out.append("fn begin_function(function:i32,argument:i64,now:i64=0,timeout_ms:i64=DEFAULT_TIMEOUT_MS) -> Program { begin_arguments(function,[argument],now,timeout_ms) }\n");
    format(out, "fn begin(argument:i64, now:i64=0, timeout_ms:i64=DEFAULT_TIMEOUT_MS) -> Program { begin_function(", entry, ",argument,now,timeout_ms) }\n");
    out.append("""
fn complete(m:Program&,ticket:q::Token,status:i32,body:const u8[:]) -> bool {
    if !f::running(m) || !q::accepts(m.scope,ticket) { return false; }
    if !m.scope.nodes[ticket.slot].dispatched { return false; }
    var accepted=false;
    if status!=200 { accepted=q::reject(m.scope,ticket,q::Error{kind:q::TRANSPORT,code:status}); }
    else if return_type(response_function(m,ticket))>=3 {
        let value,ok=decode_payload(m,response_function(m,ticket),body);
        if ok { accepted=q::resolve(m.scope,m.pool,ticket,value); } else { accepted=q::reject(m.scope,ticket,q::Error{kind:q::DECODE}); }
    } else if boolean_response(m,ticket) {
        if body=="true" || body=="false" { accepted=q::resolve(m.scope,m.pool,ticket,if body=="true" { 1 as i64 } else { 0 as i64 }); }
        else { accepted=q::reject(m.scope,ticket,q::Error{kind:q::DECODE}); }
    } else { let value,ok=parse_int(body); if ok { accepted=q::resolve(m.scope,m.pool,ticket,value); } else { accepted=q::reject(m.scope,ticket,q::Error{kind:q::DECODE}); } }
    service(m); return accepted;
}
fn advance(m:Program&,now:i64) -> bool {
    if now<m.scope.now { return false; } if !f::running(m) { return true; }
    q::advance(m.scope,now); service(m); return true;
}
fn continue_work(m:Program&) -> bool { if !f::running(m) || !m.yielded || m.scope.continuation { return false; } m.yielded=false; service(m); return true; }
fn dispose(m:Program&) { f::stop(m,q::CANCELLED,q::Error{kind:q::CANCELLATION}); }
fn render(out:u8[>..]&,m:const Program&) {
    format(out,"{\"status\":",m.outcome.status,",\"error\":",m.outcome.error.kind,",\"value\":");
    let typ=return_type(m.frames[0].function);
    if typ>=3 && m.outcome.status!=q::SUCCEEDED { out.append("null"); } else { json_result(out,m,typ,m.outcome.value); } out.push('}');
}
""");
    return out;
}
fn emit_client(module: gs::Text) -> u8[>..] {
    var out: u8[>..] = []; format(out, "import std;\nimport async_tasks from ", gs::view(gs::quoted(runtime_path)), ";\nimport ", gs::view(module), ";\nnamespace model=", gs::view(module), "; namespace q=async_tasks;\n");
    for imported, imported_index in gs::imported_modules { if !(remote_servers && imported_server_module_start >= 0 && imported_index >= imported_server_module_start) && !imported.native_only { format(out, "import ", gs::view(imported.alias), " from \"", gs::view(gs::module_import_path(imported.path)), "\";\n"); } }
    out.append("""
extern fn task_host_start(owner:i64,slot:i32,generation:i64,store:i32,operation:i32,key:i64,bytes:const u8[:]) -> bool;
extern fn task_host_cancel(owner:i64,slot:i32,generation:i64,store:i32);
extern fn task_host_cancel_scope(owner:i64);
extern fn task_host_continue(owner:i64);
extern fn task_host_body(out:u8[>..]&);
extern fn task_host_result(bytes:const u8[:]);
var state=model::empty(); var now:i64=0; var closed=false;
fn drain() {
    loop {
        let w,ok=q::take_work(state.scope); if !ok { break; } let t=w.ticket;
        if w.kind==q::CANCEL_SCOPE { task_host_cancel_scope(t.owner); }
        else if w.kind==q::CANCEL { task_host_cancel(t.owner,t.slot,t.generation,t.store); }
        else if w.kind==q::CONTINUE { task_host_continue(t.owner); }
        else if !task_host_start(t.owner,t.slot,t.generation,t.store,w.request.operation,w.request.key,w.request.bytes[..w.request.size]) {
            q::reject(state.scope,t,q::Error{kind:q::TRANSPORT,code:503}); model::service(state);
        }
    }
}
fn render() { var out:u8[>..]=[]; model::render(out,state); task_host_result(out); }
export fn begin(argument:i32) -> bool {
    if closed { return false; } model::dispose(state); drain(); state=model::begin(argument,now); drain(); render(); return true;
}
export fn completed(owner:i64,slot:i32,generation:i64,store:i32,status:i32) -> bool {
    if closed { return false; } let ticket=q::Token{owner:owner,slot:slot,generation:generation,store:store};
    if !q::accepts(state.scope,ticket) { return false; }
    var body:u8[>..]=[]; task_host_body(body); let accepted=model::complete(state,ticket,status,body); drain(); render(); return accepted;
}
export fn advance(value:i64) -> bool {
    if closed || value<now { return false; } now=value; model::advance(state,now); drain(); render(); return true;
}
export fn continue_work(owner:i64) -> bool {
    if closed || owner!=state.scope.owner { return false; }
    let accepted=model::continue_work(state); drain(); render(); return accepted;
}
export fn deadline() -> i64 { q::deadline(state.scope) }
export fn status() -> i32 { state.outcome.status }
export fn error() -> i32 { state.outcome.error.kind }
export fn total() -> i64 { state.outcome.value }
export fn dispose() { if !closed { closed=true; model::dispose(state); drain(); } }
fn main() {}
"""); return out;
}
fn manifest(root: gs::Text, hash: gs::Text) -> u8[>..] {
    var out: u8[>..] = []; out.append("{\"format\":1,\"profile\":\"scalar-async\",\"root\":"); json::format_string(out, gs::view(root));
    out.append(",\"sourceSha256\":"); json::format_string(out, gs::view(hash)); out.append(",\"capabilities\":["); var first = true;
    for f in functions { if f.external { if !first { out.push(','); } first = false; json::format_string(out, gs::view(f.name)); } }
    out.append("],\"dependencies\":[");
    for module, index in gs::module_loaded { if index > 0 { out.push(','); } out.append("{\"path\":"); json::format_string(out, gs::view(module)); out.append(",\"sha256\":"); json::format_string(out, gs::view(gs::module_hashes[index])); out.push('}'); }
    out.append("],\"limits\":{\"frames\":16,\"valuesPerFrame\":64,\"taskNodes\":32}}\n"); return out;
}
