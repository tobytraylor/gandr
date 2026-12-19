// First scalar async-function profile. Uses the shared lexer/expression AST.
namespace async_compiler;
import std;
import json;
import common;
import parser;
import modules;

const LET:  i32 = 101; const WAIT: i32 = 102; const RET: i32 = 103; const BRANCH: i32 = 104;
const JUMP: i32 = 105; const PRINT: i32 = 106; const ARG: i32 = 107; const LOCAL: i32 = 108;
struct Function { name: gs::Text, params: gs::Text[4], param_types: i32[4], result_type: i32 = gs::INT_TYPE, arity: i64, public_arity: i64 = 0, context: bool = false, async: bool, external: bool, server: bool = false, server_only: bool = false, mutation: bool = false, body: gs::List, pos: i64, file: gs::Text, source: gs::Text,
    first: i64 = 0, count: i64 = 0, start: i64 = 0, end: i64 = 0, sync_body: gs::List = gs::List {} }
struct Expr { kind: i32, text: gs::Text = gs::Text {}, a: i64 = -1, b: i64 = -1, c: i64 = -1, callee: i64 = -1, typ: i32 = gs::INT_TYPE, slot: i64 = 0, args: gs::List = gs::List {} }
struct Instruction { kind: i32, expression: i64 = -1, target: i64 = -1 }
struct Env { names: gs::Text[64] = [gs::Text {}; 64], values: i64[64] = [0; 64], count: i64 = 0 }
var functions: Function[>..] = []; var expressions: Expr[>..] = []; var instructions: Instruction[>..] = [];
var current:   i64           = 0; var visits: i32[16] = [0; 16]; var visit_path: i64[16] = [0; 16];
var runtime_path = gs::Text {};
var remote_servers = false;
var native_host = false;
var default_timeout_ms: i64          = 1000;
var server_urls:        gs::Text[16] = [gs::Text {}; 16];
var support_namespace = gs::store("async_support");
fn parameter_index(f: const Function&, public_index: i64) -> i64 { if f.context { return public_index + 1; } return public_index; }
fn bad(message: const u8[:], source_pos: i64 = -1) { let f = functions[current]; gs::filename.clear(); gs::filename.append(gs::view(f.file)); gs::source.clear(); gs::source.append(gs::view(f.source)); gs::fail(message, if source_pos >= 0 { source_pos } else { f.pos }); }
fn bad_text(message: gs::Text) { let f = functions[current]; gs::filename.clear(); gs::filename.append(gs::view(f.file)); gs::source.clear(); gs::source.append(gs::view(f.source)); gs::fail(gs::view(message), f.pos); }
fn source_type_name(typ: i32) -> gs::Text {
    if typ >= gs::RECORD_BASE && typ < gs::LIST_BASE { return gs::records[typ - gs::RECORD_BASE].name; }
    if typ >= gs::LIST_BASE && typ < gs::ENUM_BASE { return gs::cat(gs::records[typ - gs::LIST_BASE].name, gs::store("[]")); }
    return gs::type_name(typ);
}
fn bad_argument(function: i64, index: i64, actual: i32, pos: i64) {
    let target = functions[function];
    // Obtain handles before borrowing text views: either lookup can grow the
    // shared compiler text arena. Author-facing records keep their own names.
    let expected_name = source_type_name(target.param_types[parameter_index(target, index)]);
    let actual_name = source_type_name(actual); var message: u8[>..] = [];
    format(message, "async function argument type does not match its declaration: ", gs::view(target.name), " argument ", index + 1, " expects ", gs::view(expected_name), ", received ", gs::view(actual_name));
    bad(message, pos);
}
fn bad_arity(function: i64, actual: i64, pos: i64) {
    let target = functions[function]; var message: u8[>..] = [];
    format(message, "function argument count does not match its declaration: ", gs::view(target.name), " expects ", target.public_arity, ", received ", actual);
    if target.context { message.append(" (RequestContext is supplied by the server)"); } bad(message, pos);
}
fn bad_return(actual: i32, pos: i64) {
    let target = functions[current]; let expected_name = source_type_name(target.result_type);
    let actual_name = source_type_name(actual); var message: u8[>..] = [];
    format(message, if target.async { "async return type does not match its declaration: " } else { "synchronous helper return type does not match its declaration: " }, gs::view(target.name), " expects ", gs::view(expected_name), ", received ", gs::view(actual_name));
    bad(message, pos);
}
fn find(name: gs::Text) -> i64 { for f, i in functions { if gs::same(f.name, name) { return i; } } return -1; }
recursive fn parse_block(depth: i64 = 0) -> gs::List {
    if depth > 16 { gs::fail("async block nesting exceeds 16", gs::position); }
    gs::take("{"); var result = gs::List {};
    while !gs::eat("}") {
        if gs::at("<eof>") { gs::fail("unclosed async function body", gs::position); }
        var n = gs::Node { pos: gs::peek().pos };
        if gs::eat("let") {
            n.kind = LET; n.text = gs::take_name(); gs::take("="); n.flag = gs::eat("await"); n.a = gs::parse_expression(); gs::take(";");
        } else if gs::eat("return") { n.kind = RET; n.flag = gs::eat("await"); n.a = gs::parse_expression(); gs::take(";"); }
        else if gs::eat("await") { n.kind = WAIT; n.a = gs::parse_expression(); gs::take(";"); }
        else if gs::eat("print") { n.kind = PRINT; gs::take("("); n.a = gs::parse_expression(); gs::take(")"); gs::take(";"); }
        else if gs::eat("if") {
            n.kind = BRANCH; n.a = gs::parse_expression(); n.list = parse_block(depth + 1);
            if gs::eat("else") { n.attrs = parse_block(depth + 1); }
        } else { gs::fail("async profile supports let, await, print, if/else and return; mutable locals, loops and recovery are not implemented", gs::position); }
        gs::append(result, gs::node(n));
        if result.count > 64 { gs::fail("async block exceeds 64 statements", gs::position); }
    }
    return result;
}
recursive fn requires_context(index: i64, depth: i64 = 0) -> bool {
    if depth > 16 { return true; }
    let fun = functions[index]; if fun.context { return true; }
    for j in fun.count { let e = expressions[fun.first + j]; if e.kind == gs::CALL && requires_context(e.callee, depth + 1) { return true; } }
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
fn wire_v5() -> bool { for fun in functions { if fun.server { for p in fun.arity { if fun.param_types[p] == gs::STRING_TYPE || (fun.param_types[p] >= gs::RECORD_BASE && fun.param_types[p] < gs::LIST_BASE) { return true; } } } } return false; }
fn scalar_type() -> i32 {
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
        for enum_decl, enum_index in gs::imported_enums { if gs::same(enum_decl.name, qualified) { return enum_decl.typ; } }
    } else {
        let enum_type = gs::imported_enum_type(first); if enum_type >= 0 { return enum_type; }
        for enum_decl, enum_index in gs::imported_enums { if gs::same(enum_decl.name, first) { return enum_decl.typ; } }
        let record = gs::record_index(first); if record >= 0 { return gs::RECORD_BASE + record; }
    }
    gs::fail("function types require i64, bool, string, a fieldless enum or a declared flat record", gs::position); return gs::INT_TYPE;
}
fn parse(server_file: bool = false) {
    let original_file = gs::store(gs::filename); let original_source = gs::store(gs::source);
    while !gs::at("<eof>") {
        if gs::eat("enum") {
            let name = gs::take_name(); let typ = (gs::ENUM_BASE + gs::imported_enums.len) as i32; gs::take("{"); var members = gs::List {}; var value: i64 = 0;
            while !gs::eat("}") { let member = gs::take_name(); gs::imported_members.push(gs::ImportedEnumMember { name: gs::cat(name, gs::store("."), member), typ: typ, value: value }); gs::append(members, gs::imported_members.len - 1); value++; if gs::eat(",") { continue; } }
            gs::imported_enums.push(gs::ImportedEnum { name: name, typ: typ, members: members }); gs::imported_enum_names.push(name); gs::imported_enum_short_names.push(name); gs::eat(";"); continue;
        }
        if gs::eat("struct") { if server_file { gs::fail("declare shared async record types in --functions input", gs::position); } gs::parse_record(); continue; }
        let pos = gs::peek().pos; let server = gs::eat("server"); let mutation = server && gs::eat("action"); let external = gs::eat("extern"); let async = gs::eat("async") || mutation;
        if mutation && (!server_file || !gs::actions_mode) { gs::fail("server action declarations require the --actions server input", pos); }
        if server && (!server_file || (!async && !mutation) || (external && !mutation)) { gs::fail("server declarations require server async fn or server action fn in the server input", pos); }
        if external && !async && (!server_file || !gs::actions_mode) { gs::fail("synchronous extern capabilities are restricted to server action inputs", pos); }
        gs::take("fn"); let name = gs::take_name();
        if find(name) >= 0 { gs::fail("duplicate async-profile function", pos); }
        gs::take("("); var params: gs::Text[4] = [gs::Text {}; 4]; var param_types: i32[4] = [gs::INT_TYPE; 4]; var arity: i64 = 0;
        if !gs::eat(")") { loop {
            if arity >= 4 { gs::fail("scalar functions support at most four i64/bool parameters", pos); }
            params[arity] = gs::take_name(); gs::take(":"); param_types[arity] = scalar_type(); arity++;
            if gs::eat(")") { break; } gs::take(",");
        } }
        gs::take("->"); let result_type = scalar_type();
        if result_type == gs::REQUEST_CONTEXT_TYPE { gs::fail("RequestContext is a private input and cannot be a function result", pos); }
        var context = arity > 0 && param_types[0] == gs::REQUEST_CONTEXT_TYPE;
        if context && (!server_file || !server) { gs::fail("RequestContext is currently supported only on server async functions and actions", pos); }
        for p in arity { if param_types[p] != gs::INT_TYPE && param_types[p] != gs::BOOL_TYPE && param_types[p] != gs::STRING_TYPE && param_types[p] != gs::REQUEST_CONTEXT_TYPE && (param_types[p] < gs::RECORD_BASE || param_types[p] >= gs::LIST_BASE) && param_types[p] < gs::ENUM_BASE { gs::fail("function parameters require i64, bool, string, a fieldless enum, RequestContext or a declared flat record", pos); } if param_types[p] == gs::REQUEST_CONTEXT_TYPE && p != 0 { gs::fail("RequestContext must be the first parameter", pos); } if param_types[p] >= gs::RECORD_BASE && param_types[p] < gs::LIST_BASE { if !async { gs::fail("record parameters require an async function; synchronous helper parameters support scalar types only", pos); } } }
        if !async && result_type != gs::INT_TYPE && result_type != gs::BOOL_TYPE && (external || result_type != gs::STRING_TYPE) { gs::fail("synchronous helpers return i64, bool or bounded string; external synchronous capabilities remain scalar", pos); }
        if external && async && !mutation && (arity != 1 || param_types[0] != gs::INT_TYPE) { gs::fail("external async capability adapters require one i64 parameter", pos); }
        var body = gs::List {};
        if external { gs::take(";"); } else { body = parse_block(); }
        if functions.len >= 16 { gs::fail("async profile supports at most 16 function definitions", pos); }
        var public_arity = arity; if context { public_arity--; }
        functions.push(Function { name: name, params: params, param_types: param_types, result_type: result_type, arity: arity, public_arity: public_arity, context: context, async: async, external: external, server: server, server_only: server_file, mutation: mutation, body: body, pos: pos, file: original_file, source: original_source });
    }
}
fn add(e: Expr) -> i64 {
    var item = e; item.slot = expressions.len - functions[current].first;
    if item.slot >= 64 { bad("async function exceeds 64 value slots"); }
    let id = expressions.len; expressions.push(item); return id;
}
fn bind(env: Env&, name: gs::Text, id: i64) {
    for i in env.count { if gs::same(env.names[i], name) { bad("duplicate async local or parameter"); } }
    if env.count >= 64 { bad("async local limit exceeded"); }
    env.names[env.count] = name; env.values[env.count] = id; env.count++;
}
recursive fn expression(id: i64, env: const Env&, depth: i64 = 0) -> i64 {
    if depth > 128 { bad("async expression lowering depth exceeds 128"); }
    let n = gs::nodes[id]; var e = Expr { kind: n.kind, text: n.text };
    if n.kind == gs::NAME {
        for i in env.count { if gs::same(env.names[i], n.text) { return env.values[i]; } }
        bad("unknown async binding; declarations must precede use", n.pos);
    }
    if n.kind == gs::NUM { let value, ok = parse_int(gs::view(n.text)); if !ok || value < 0 { bad("async integer literal exceeds i64 range", n.pos); } }
    else if n.kind == gs::STRING {
        e.typ = gs::STRING_TYPE; if n.text.len > 256 { bad("async string literal exceeds 256 UTF-8 bytes", n.pos); }
    } else if n.kind == gs::RECORD {
        e.typ = gs::RECORD_BASE + gs::record_index(n.text); let record = gs::records[e.typ - gs::RECORD_BASE];
        if n.list.count != record.fields.count { bad("record literal must initialize every declared field exactly once", n.pos); }
        var p = record.fields.head;
        while p >= 0 {
            let member = gs::nodes[gs::edges[p].value]; var found: i64 = -1; var q = n.list.head;
            while q >= 0 { let attr = gs::nodes[gs::edges[q].value]; if gs::same(attr.text, member.text) { if found >= 0 { bad("duplicate field in async record literal", n.pos); } found = attr.a; } q = gs::edges[q].next; }
            if found < 0 { bad("record literal contains unknown or missing fields", n.pos); }
            let arg = expression(found, env, depth + 1); if expressions[arg].typ != member.a { bad("async record field initializer type mismatch", n.pos); }
            gs::append(e.args, arg); p = gs::edges[p].next;
        }
    } else if n.kind == gs::MEMBER {
        // Fieldless enum constants (Locale.en) are compile-time scalar values,
        // not record member reads. Lower them to their stable numeric value;
        // the enum type is retained for call/return checking and wire guards.
        let base = gs::nodes[n.a]; if base.kind == gs::NAME {
            let enum_type = gs::imported_enum_type(base.text); if enum_type >= 0 {
                var enum_edge = gs::imported_enums[enum_type - gs::ENUM_BASE].members.head;
                while enum_edge >= 0 { let item = gs::imported_members[gs::edges[enum_edge].value]; if gs::same(item.name, gs::cat(base.text, gs::store("."), n.text)) { e.kind = gs::NUM; e.text = gs::number(item.value); e.typ = enum_type; return add(e); } enum_edge = gs::edges[enum_edge].next; }
                bad("unknown fieldless enum member", n.pos);
            }
        }
        e.a = expression(n.a, env, depth + 1); let typ = expressions[e.a].typ;
        if typ == gs::STRING_TYPE { if !gs::eq(n.text, "len") { bad("bounded strings expose len (UTF-8 bytes) only", n.pos); } e.typ = gs::INT_TYPE; e.callee = gs::STRING_TYPE; return add(e); }
        if typ == gs::REQUEST_CONTEXT_TYPE {
            if gs::eq(n.text, "user_id") { e.typ = gs::INT_TYPE; e.callee = gs::REQUEST_CONTEXT_TYPE; e.b = 0; return add(e); }
            if gs::eq(n.text, "authenticated") { e.typ = gs::BOOL_TYPE; e.callee = gs::REQUEST_CONTEXT_TYPE; e.b = 1; return add(e); }
            bad("RequestContext exposes only user_id and authenticated", n.pos);
        }
        let member = gs::record_member(typ, n.text); e.typ = gs::nodes[member].a as i32; e.callee = typ; var p = gs::records[typ - gs::RECORD_BASE].fields.head; e.b = 0;
        while gs::edges[p].value != member { e.b++; p = gs::edges[p].next; }
    } else if n.kind == gs::BOOL { e.a = n.a; e.typ = gs::BOOL_TYPE; }
    else if n.kind == gs::CALL {
        e.callee = find(n.text); if e.callee < 0 { bad("unknown async-profile function", n.pos); }
        if n.list.count != functions[e.callee].public_arity { bad_arity(e.callee, n.list.count, n.pos); }
        if !functions[current].server_only && functions[e.callee].server_only && !functions[e.callee].server { bad("client/shared functions cannot reference private server helpers or capabilities", n.pos); }
        if functions[e.callee].mutation && !functions[current].mutation { bad("server actions may only be called from an event-triggered action handler", n.pos); }
        if functions[e.callee].external && !functions[e.callee].async && !functions[current].mutation { bad("synchronous mutation capabilities may only be called by a server action", n.pos); }
        var p = n.list.head; var argument_index: i64 = 0; e.typ = functions[e.callee].result_type;
        while p >= 0 {
            let arg = expression(gs::edges[p].value, env, depth + 1);
            if expressions[arg].typ != functions[e.callee].param_types[parameter_index(functions[e.callee], argument_index)] { bad_argument(e.callee, argument_index, expressions[arg].typ, gs::nodes[gs::edges[p].value].pos); }
            if e.args.count == 0 { e.a = arg; } gs::append(e.args, arg); argument_index++; p = gs::edges[p].next;
        }
        if !functions[current].async && functions[e.callee].async { bad("synchronous helpers cannot start or consume async operations", n.pos); }
    } else if n.kind == gs::UNARY {
        e.a = expression(n.a, env, depth + 1); e.typ = if gs::eq(n.text, "!") { gs::BOOL_TYPE } else { gs::INT_TYPE };
        if expressions[e.a].typ != e.typ { bad("async unary operand type mismatch", n.pos); }
    } else if n.kind == gs::BINARY {
        if gs::eq(n.text, "/") || gs::eq(n.text, "%") { bad("division/remainder are outside the first async profile", n.pos); }
        e.a = expression(n.a, env, depth + 1); e.b = expression(n.b, env, depth + 1);
        if (expressions[e.a].typ >= gs::RECORD_BASE && expressions[e.a].typ < gs::ENUM_BASE) || (expressions[e.b].typ >= gs::RECORD_BASE && expressions[e.b].typ < gs::ENUM_BASE) { bad("record operators are not supported; read a scalar field", n.pos); }
        let logical = gs::eq(n.text, "&&") || gs::eq(n.text, "||");
        let comparison = gs::eq(n.text, "==") || gs::eq(n.text, "!=") || gs::eq(n.text, "<") || gs::eq(n.text, ">") || gs::eq(n.text, "<=") || gs::eq(n.text, ">=");
        if expressions[e.a].typ != expressions[e.b].typ || (logical && expressions[e.a].typ != gs::BOOL_TYPE) || (!logical && !comparison && expressions[e.a].typ != gs::INT_TYPE) { bad("async binary operand type mismatch", n.pos); }
        if comparison && !gs::eq(n.text, "==") && !gs::eq(n.text, "!=") && expressions[e.a].typ != gs::INT_TYPE { bad("ordered comparisons require i64", n.pos); }
        e.typ = if logical || comparison { gs::BOOL_TYPE } else { gs::INT_TYPE };
    } else if n.kind == gs::CONDITIONAL {
        e.a = expression(n.a, env, depth + 1); e.b = expression(n.b, env, depth + 1); e.c = expression(n.c, env, depth + 1);
        if expressions[e.a].typ != gs::BOOL_TYPE || expressions[e.b].typ != expressions[e.c].typ { bad("async conditional operand type mismatch", n.pos); }
        e.typ = expressions[e.b].typ;
    } else if n.kind != gs::NUM && n.kind != gs::BOOL { bad("unsupported expression in scalar async profile", n.pos); }
    return add(e);
}
recursive fn lower_block(body: gs::List, var env: Env, depth: i64 = 0) -> bool {
    if depth > 16 { bad("async control-flow lowering limit exceeded"); }
    var p = body.head; var returned = false;
    while p >= 0 {
        if returned { bad("unreachable statements after return"); }
        let n = gs::nodes[gs::edges[p].value]; let value = expression(n.a, env);
        if n.kind == LET {
            bind(env, n.text, value); instructions.push(Instruction { kind: if n.flag { WAIT } else { LET }, expression: value });
        } else if n.kind == BRANCH {
            if expressions[value].typ != gs::BOOL_TYPE { bad("async if condition requires bool", gs::nodes[n.a].pos); }
            let branch = instructions.len; instructions.push(Instruction { kind: BRANCH, expression: value });
            let yes = lower_block(n.list, env, depth + 1);
            let jump = instructions.len; instructions.push(Instruction { kind: JUMP }); instructions[branch].target = instructions.len;
            let no = lower_block(n.attrs, env, depth + 1); instructions[jump].target = instructions.len; returned = yes && no;
        } else {
            if n.kind == PRINT && expressions[value].typ >= gs::RECORD_BASE && expressions[value].typ < gs::ENUM_BASE { bad("print a scalar or string field; whole-record printing is not implemented"); }
            if n.kind == RET && expressions[value].typ != functions[current].result_type { bad_return(expressions[value].typ, gs::nodes[n.a].pos); }
            instructions.push(Instruction { kind: n.kind, expression: value }); if n.kind == RET { returned = true; }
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
    for i in f.count { let e = expressions[f.first + i]; if e.kind == gs::CALL { visit(e.callee, depth + 1); } }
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
        if node.kind == LET {
            let local = add(Expr { kind: LOCAL, a: value, typ: expressions[value].typ });
            bind(env, node.text, local); node.a = local;
        } else if node.kind == RET {
            if expressions[value].typ != functions[current].result_type { bad_return(expressions[value].typ, gs::nodes[node.a].pos); }
            node.a = value; returned = true;
        } else {
            if expressions[value].typ != gs::BOOL_TYPE { bad("synchronous helper if condition requires bool", gs::nodes[node.a].pos); }
            let yes, yes_returned = lower_sync(node.list, env, depth + 1);
            let no, no_returned = lower_sync(node.attrs, env, depth + 1);
            node.a = value; node.list = yes; node.attrs = no; returned = yes_returned && no_returned;
        }
        gs::append(result, gs::node(node)); p = gs::edges[p].next;
    }
    return result, returned;
}
fn lower(root: gs::Text, library: bool = false) -> i64 {
    for f, i in functions {
        current = i; if f.external { continue; }
        functions[i].first = expressions.len; functions[i].start = instructions.len;
        var env = Env {}; for p in f.arity { bind(env, f.params[p], add(Expr { kind: ARG, a: p, typ: f.param_types[p] })); }
        if !f.async {
            let body, returned = lower_sync(f.body, env); functions[i].sync_body = body;
            if !returned { bad("every synchronous helper path must return its declared type"); }
        } else if !lower_block(f.body, env) { bad("every async function path must return its declared scalar type"); }
        functions[i].end = instructions.len; functions[i].count = expressions.len - functions[i].first;
        if functions[i].end - functions[i].start > 64 { bad("async function exceeds 64 control-flow instructions"); }
    }
    for f, i in functions { visit(i); }
    var entry = find(root);
    if library { entry = -1; for f, i in functions { if f.async && !f.external { entry = i; break; } } }
    if entry < 0 { gs::fail("unknown async entry function"); }
    current = entry; if !functions[entry].async || functions[entry].external { bad("async entry must have a defined async fn body"); }
    if !library && (functions[entry].public_arity != 1 || functions[entry].param_types[if functions[entry].context { 1 } else { 0 }] != gs::INT_TYPE) { bad("standalone async client entry still requires one i64 parameter; use a wrapper entry"); }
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
        if e.kind == gs::CALL && e.callee >= 0 && functions[e.callee].async && !functions[e.callee].external {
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
recursive fn sync_value(id: i64) -> gs::Text {
    let e = expressions[id];
    if e.kind == LOCAL { return gs::cat(gs::store("sync_local_"), gs::number(e.slot)); }
    if e.kind == ARG { return if e.a == 0 { gs::store("argument") } else { gs::cat(gs::store("argument"), gs::number(e.a)) }; }
    if e.kind == gs::STRING { return gs::cat(gs::store("av::text("), gs::quoted(e.text), gs::store(")")); }
    if e.kind == gs::NUM { return e.text; }
    if e.kind == gs::BOOL { return gs::store(if e.a == 1 { "true" } else { "false" }); }
    if e.kind == gs::MEMBER && e.callee == gs::STRING_TYPE { return gs::cat(gs::store("("), sync_value(e.a), gs::store(").len")); }
    if e.kind == gs::CALL {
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
    var code = gs::Text {};
    if e.kind == ARG {
        code = if e.typ == gs::REQUEST_CONTEXT_TYPE { gs::store("m.context") } else if e.a == 0 { gs::store("m.frames[slot].argument") } else { gs::cat(gs::store("m.frames[slot].extra_arguments["), gs::number(e.a - 1), gs::store("]")) };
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
                code = gs::cat(gs::store("sync_"), gs::number(e.callee), gs::store("("), gs::store(sync_arguments), gs::store(")"));
                if e.typ == gs::STRING_TYPE {
                    format(out, "    let helper_text=", gs::view(code), ";\n");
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
fn emit_payload_code(out: u8[>..]&) {
    out.append("fn response_function(m:const Program&,ticket:q::Token) -> i32 {\n");
    if remote_servers { for fun, i in functions { if fun.server {
        format(out, "    for slot in m.frames.len { if m.frames[slot].active && m.frames[slot].function==", i, " && q::same(m.frames[slot].tasks[0].ticket,ticket) { return ", i, "; } }\n");
    } } }
    for caller, index in functions {
        if remote_servers && caller.server_only { continue; }
        for j in caller.count {
            let e = expressions[caller.first + j];
            if e.kind != gs::CALL { continue; }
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
            var checks: u8[>..] = []; var edge = gs::imported_enums[fun.result_type - gs::ENUM_BASE].members.head; var first = true;
            while edge >= 0 { let item = gs::imported_members[gs::edges[edge].value]; if !first { checks.append(" || "); } first = false; format(checks, "value==", item.value); edge = gs::edges[edge].next; }
            let check_text = gs::store(checks);
            out.append("        let value=av::integer(r,body);\n"); format(out, "        if !r.ok || !(", gs::view(check_text), ") || r.at!=body.len { return 0,false; }\n        return value,true;\n");
        } else if fun.result_type == gs::STRING_TYPE {
            out.append("        let value=av::string(r,body); if !r.ok || r.at!=body.len { return 0,false; }\n        let h=f::text(m,av::view(value)); return h,h!=0;\n");
        } else {
            let record = gs::records[fun.result_type - gs::RECORD_BASE]; var p = record.fields.head; var j: i64 = 0;
            while p >= 0 {
                let member = gs::nodes[gs::edges[p].value];
                format(out, "        let v", j, "=av::", if member.a == gs::STRING_TYPE { "string" } else if member.a == gs::BOOL_TYPE { "boolean" } else { "integer" }, "(r,body);\n");
                j++; p = gs::edges[p].next;
            }
            out.append("        if !r.ok || r.at!=body.len { return 0,false; }\n"); p = record.fields.head; j = 0;
            while p >= 0 {
                let member = gs::nodes[gs::edges[p].value]; if member.a == gs::STRING_TYPE { format(out, "        let h", j, "=f::text(m,av::view(v", j, ")); if h", j, "==0 { return 0,false; }\n"); }
                j++; p = gs::edges[p].next;
            }
            format(out, "        let h=f::record(m,", fun.result_type, ",["); p = record.fields.head; j = 0;
            while p >= 0 { format(out, if gs::nodes[gs::edges[p].value].a == gs::STRING_TYPE { "h" } else { "v" }, j, ","); j++; p = gs::edges[p].next; }
            out.append("]); return h,h!=0;\n");
        }
        out.append("    }\n");
    }
    out.append("    return 0,false;\n}\nfn encode_result(out:u8[>..]&,m:const Program&,function:i32) -> bool {\n    let value=m.outcome.value; let typ=return_type(function);\n    if typ==1 { format(out,value); return true; }\n    if typ==2 { if value!=0 && value!=1 { return false; } format(out,value!=0); return true; }\n");
    for enum_type, enum_index in gs::imported_enums {
        var checks: u8[>..] = []; var edge = enum_type.members.head; var first = true;
        while edge >= 0 { let item = gs::imported_members[gs::edges[edge].value]; if !first { checks.append(" || "); } first = false; format(checks, "value==", item.value); edge = gs::edges[edge].next; }
        let check_text = gs::store(checks); format(out, "    if typ==", enum_type.typ, " { out.append(\"GSX1\\n\"); if !(", gs::view(check_text), ") { return false; } format(out,value,\"\\n\"); return true; }\n");
    }
    out.append("    out.append(\"GSX1\\n\");\n    if typ==3 { if !av::has(m.payloads,value,3,2) { return false; } let text=av::get_text(m.payloads,value); av::write_string(out,text); return true; }\n");
    for record, i in gs::records {
        let typ = gs::RECORD_BASE + i as i32;
        format(out, "    if typ==", typ, " {\n        if !av::has(m.payloads,value,", typ, ",", record.fields.count, ") { return false; }\n");
        var p = record.fields.head; var j: i64 = 0;
        while p >= 0 {
            let member = gs::nodes[gs::edges[p].value]; format(out, "        let v", j, "=av::member(m.payloads,value,", typ, ",", j, ");\n");
            if member.a == gs::STRING_TYPE { format(out, "        if !av::has(m.payloads,v", j, ",3,2) { return false; } let t", j, "=av::get_text(m.payloads,v", j, "); av::write_string(out,t", j, ");\n"); }
            else if member.a == gs::BOOL_TYPE { format(out, "        if v", j, "!=0 && v", j, "!=1 { return false; } format(out,v", j, "!=0,\"\\n\");\n"); }
            else { format(out, "        format(out,v", j, ",\"\\n\");\n"); }
            j++; p = gs::edges[p].next;
        }
        out.append("        return true;\n    }\n");
    }
    out.append("    return false;\n}\nfn json_result(out:u8[>..]&,m:const Program&,typ:i32,value:i64) {\n    if typ==3 { let text=av::get_text(m.payloads,value); json::format_string(out,av::view(text)); return; }\n");
    for record, i in gs::records {
        let typ = gs::RECORD_BASE + i as i32; format(out, "    if typ==", typ, " { out.push('{');\n");
        var p = record.fields.head; var j: i64 = 0;
        while p >= 0 {
            let member = gs::nodes[gs::edges[p].value];
            if j > 0 { out.append("        out.push(',');\n"); }
            format(out, "        out.append(", gs::view(gs::quoted(gs::cat(gs::quoted(member.text), gs::store(":")))), "); let v", j, "=av::member(m.payloads,value,", typ, ",", j, ");\n");
            if member.a == gs::STRING_TYPE { format(out, "        let t", j, "=av::get_text(m.payloads,v", j, "); json::format_string(out,av::view(t", j, "));\n"); }
            else if member.a == gs::BOOL_TYPE { format(out, "        format(out,v", j, "!=0);\n"); }
            else { format(out, "        format(out,v", j, ");\n"); }
            j++; p = gs::edges[p].next;
        }
        out.append("        out.push('}'); return;\n    }\n");
    }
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
    var needs_support = false;
    for fun in functions { if (fun.external && (!remote_servers || !fun.server_only)) || (fun.context && !remote_servers) { needs_support = true; } }
    if needs_support { format(out, "import ", gs::view(support_namespace), ";\n"); }
    let frame_count = frame_limit(); let value_count = value_limit();
    format(out, "namespace q=async_tasks; namespace f=async_frames;\nconst FRAMES:i64=", frame_count, "; const VALUES:i64=", value_count, ";\n");
    format(out, "struct Frame { active:bool=false,function:i32=-1,pc:i32=0,argument:i64=0,extra_arguments:i64[3]=[0;3],result:q::Task<i64> = q::Task<i64> {},returning:bool=false,returned:i64=0,values:i64[", value_count, "]=[0;", value_count, "],ready:bool[", value_count, "]=[false;", value_count, "],enabled:bool[", value_count, "]=[false;", value_count, "],started:bool[", value_count, "]=[false;", value_count, "],waiting:bool[", value_count, "]=[false;", value_count, "],tasks:q::Task<i64>[", value_count, "]=[q::Task<i64> {};", value_count, "] }\n");
    format(out, "struct Program { payloads:av::Store=av::Store{},context:i64=0,scope:q::Scope,pool:q::Store<i64>,frames:Frame[", frame_count, "],root:q::Task<i64>,outcome:q::Outcome<i64>,changed:bool=false }\nfn empty() -> Program { Program { scope:q::Scope{},pool:q::Store<i64>{owner:0,id:0,seed:0,cells:[q::Cell<i64>{value:0};32]},frames:[Frame{};", frame_count, "],root:q::Task<i64>{},outcome:q::Outcome<i64>{status:q::PENDING,value:0} } }\n");
    out.append("fn return_type(function:i32) -> i32 {\n");
    for fun, i in functions { if (!fun.external || (fun.async && fun.result_type != gs::INT_TYPE)) && (!remote_servers || !fun.server_only || fun.server) { format(out, "    if function==", i, " { return ", fun.result_type, "; }\n"); } }
    format(out, "    return ", gs::INT_TYPE, ";\n}\n");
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
                    let raw = if p == 0 { gs::store("m.frames[slot].argument") } else { gs::cat(gs::store("m.frames[slot].extra_arguments["), gs::number(p - 1), gs::store("]")) };
                    let typ = fun.param_types[parameter_index(fun, p)];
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
                    let raw = if p == 0 { gs::store("m.frames[slot].argument") } else { gs::cat(gs::store("m.frames[slot].extra_arguments["), gs::number(p - 1), gs::store("]")) }; format(out, ",\"\\n\",");
                    if fun.param_types[parameter_index(fun, p)] == gs::BOOL_TYPE { format(out, "if ", gs::view(raw), "!=0 {\"true\"}else{\"false\"}"); } else { out.append(gs::view(raw)); }
                } out.append(");\n");
            }
            out.append("        m.frames[slot].tasks[0]=q::start(m.scope,m.pool,q::request(2,packet)); m.frames[slot].started[0]=true;\n    }\n    if !f::value(m,slot,0) { return; }\n    m.frames[slot].returning=true; m.frames[slot].returned=m.frames[slot].values[0]; f::finish(m,slot);\n}\n");
            continue;
        }
        if !fun.async {
            format(out, "fn sync_", i, "(");
            for p in fun.arity { if p > 0 { out.push(','); } format(out, "argument"); if p > 0 { format(out, p); } format(out, ":", gs::view(if fun.param_types[p] == gs::STRING_TYPE { gs::store("av::Text") } else { gs::type_name(fun.param_types[p]) })); }
            format(out, ") -> ", gs::view(if fun.result_type == gs::STRING_TYPE { gs::store("av::Text") } else { gs::type_name(fun.result_type) }), " {\n");
            emit_sync_block(out, fun.sync_body); out.append("}\n"); continue;
        }
        for j in fun.count { emit_eval(out, fun.first + j); }
        format(out, "fn step_", i, "(m:Program&,slot:i64) {\n");
        for j in fun.count { format(out, "    if m.frames[slot].enabled[", j, "] && !m.frames[slot].ready[", j, "] { eval_", fun.first + j, "(m,slot); }\n"); }
        out.append("    if !f::running(m) { return; }\n    if m.frames[slot].returning { f::finish(m,slot); return; }\n    for turn in 64 {\n");
        for pc in fun.end - fun.start {
            let ins = instructions[fun.start + pc]; format(out, "        if m.frames[slot].pc==", pc, " {\n");
            if ins.kind == LET { format(out, "            eval_", ins.expression, "(m,slot);\n            if !f::running(m) { return; }\n"); }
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
    out.append("fn service(m:Program&) {\n    f::settle(m);\n    for pass in 64 {\n        if !f::running(m) { return; }\n        m.changed=false;\n        for slot in m.frames.len {\n            if !f::running(m) { return; }\n            if !m.frames[slot].active { continue; }\n");
    for fun, i in functions { if fun.async && !fun.external && (!remote_servers || !fun.server_only || fun.server) { format(out, "            if m.frames[slot].function==", i, " { step_", i, "(m,slot); }\n"); } }
    out.append("        }\n        f::settle(m);\n        if !m.changed { return; }\n    }\n    if f::running(m) { f::stop(m,q::FAILED,q::Error{kind:q::CAPACITY}); }\n}\n");
    format(out, "const DEFAULT_TIMEOUT_MS:i64=", default_timeout_ms, ";\n");
    out.append("fn begin_arguments(function:i32,arguments:const i64[:],now:i64=0,timeout_ms:i64=DEFAULT_TIMEOUT_MS,payloads:av::Store=av::Store{},context:i64=0) -> Program {\n    var m=empty();m.context=context;m.payloads=payloads; m.scope=q::scope(); var valid=false;\n");
    for fun, i in functions { if fun.async && !fun.external && (!remote_servers || !fun.server_only || fun.server) {
        format(out, "    if function==", i, " && arguments.len==", fun.public_arity, " { valid=true;");
        for p in fun.public_arity { let source = parameter_index(fun, p); if fun.param_types[source] >= gs::ENUM_BASE { var checks: u8[>..] = []; var edge = gs::imported_enums[fun.param_types[source] - gs::ENUM_BASE].members.head; var first = true; while edge >= 0 { let item = gs::imported_members[gs::edges[edge].value]; if !first { checks.append(" || "); } first = false; format(checks, "arguments[", p, "]==", item.value); edge = gs::edges[edge].next; } let check_text = gs::store(checks); format(out, " if !(", gs::view(check_text), ") {valid=false;}"); } }
        for p in fun.public_arity { let source = parameter_index(fun, p); if fun.param_types[source] == gs::BOOL_TYPE { format(out, " if arguments[", p, "]!=0 && arguments[", p, "]!=1 { valid=false; }"); } else if fun.param_types[source] == gs::STRING_TYPE { format(out, " if !av::valid_text_handle(m.payloads,arguments[", p, "]) {valid=false;}"); } else if fun.param_types[source] >= gs::RECORD_BASE && fun.param_types[source] < gs::LIST_BASE { let record = gs::records[fun.param_types[source] - gs::RECORD_BASE]; format(out, " if !av::valid_record_handle(m.payloads,arguments[", p, "],", fun.param_types[source], ",", record.fields.count, ") {valid=false;} else {"); var field = record.fields.head; var member_index: i64 = 0; while field >= 0 { let member = gs::nodes[gs::edges[field].value]; if member.a == gs::STRING_TYPE { format(out, " if !av::valid_text_handle(m.payloads,av::member(m.payloads,arguments[", p, "],", fun.param_types[source], ",", member_index, ")) {valid=false;}"); } else if member.a == gs::BOOL_TYPE { format(out, " let member", member_index, "=av::member(m.payloads,arguments[", p, "],", fun.param_types[source], ",", member_index, "); if member", member_index, "!=0 && member", member_index, "!=1 {valid=false;}"); } member_index++; field = gs::edges[field].next; } out.append(" }"); } }
        out.append(" }\n");
    } }
    out.append("    if !valid || !q::advance(m.scope,now) { f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return m; } m.pool=q::store(m.scope,0 as i64); var launch:i64[4]=[0;4]; var launch_count:i64=0;\n");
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
    out.append("""
extern fn task_host_start(owner:i64,slot:i32,generation:i64,store:i32,operation:i32,key:i64,bytes:const u8[:]) -> bool;
extern fn task_host_cancel(owner:i64,slot:i32,generation:i64,store:i32);
extern fn task_host_cancel_scope(owner:i64);
extern fn task_host_body(out:u8[>..]&);
extern fn task_host_result(bytes:const u8[:]);
var state=model::empty(); var now:i64=0; var closed=false;
fn drain() {
    loop {
        let w,ok=q::take_work(state.scope); if !ok { break; } let t=w.ticket;
        if w.kind==q::CANCEL_SCOPE { task_host_cancel_scope(t.owner); }
        else if w.kind==q::CANCEL { task_host_cancel(t.owner,t.slot,t.generation,t.store); }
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
    out.append("],\"limits\":{\"frames\":16,\"valuesPerFrame\":64,\"taskNodes\":32}}\n"); return out;
}
