namespace gs;
import std;
import json;
import common;

struct Token { value: Text, pos: i64, kind: i32 = 0 }
var position: i64 = 0;
fn token(block_comments: bool = true) -> Token {
    loop {
        if position >= source.len { return Token { value: store("<eof>"), pos: position }; }
        let whitespace = space_width(position);
        if whitespace > 0 { position += whitespace; continue; }
        if position + 1 < source.len && source[position] == '/' && source[position + 1] == '/' {
            while position < source.len && source[position] != '\n' { position++; }
            continue;
        }
        if block_comments && position + 1 < source.len && source[position] == '/' && source[position + 1] == '*' {
            let opening = position; position += 2; var nesting: i64 = 1;
            while position + 1 < source.len && nesting > 0 {
                if source[position] == '/' && source[position + 1] == '*' {
                    nesting++; if nesting > 256 { fail("comment nesting exceeds 256", opening); } position += 2;
                } else if source[position] == '*' && source[position + 1] == '/' { nesting--; position += 2; }
                else { position++; }
            }
            if nesting > 0 { fail("unterminated block comment", opening); }
            continue;
        }
        break;
    }
    let start = position;
    let ch = source[position];
    if ch == '"' {
        position++;
        while position < source.len {
            if source[position] == '\\' { position += 2; }
            else if source[position] == '"' {
                position++;
                var doc: json::Node[>..] = []; var scratch: u8[>..] = [];
                let root, err = json::parse(source[start..position], doc, scratch);
                let value, ok = json::as_string(root);
                if !ok { fail("invalid string literal", start); }
                return Token { value: store(value), pos: start, kind: 3 };
            } else { position++; }
        }
        fail("unterminated string", start);
    }
    if name_start(ch) {
        position++;
        while position < source.len && name_char(source[position]) { position++; }
        return Token { value: store(source[start..position]), pos: start, kind: 1 };
    }
    if ch >= '0' && ch <= '9' {
        position++;
        while position < source.len && source[position] >= '0' && source[position] <= '9' { position++; }
        return Token { value: store(source[start..position]), pos: start, kind: 2 };
    }
    for op in ["=>", "->", "==", "!=", "<=", ">=", "&&", "||", "+=", "-=", "*=", "/=", "%=", "++", "--"] {
        if position + 2 <= source.len && source[position..position + 2] == op {
            position += 2;
            return Token { value: store(op), pos: start };
        }
    }
    var punctuation = false;
    for c in "(){}[];,.:+-*/%<>!=?" { if c == ch { punctuation = true; } }
    if punctuation {
        position++;
        return Token { value: store(source[start..position]), pos: start };
    }
    fail("unsupported character", start);
    return Token { value: Text {}, pos: start };
}
fn peek() -> Token { let mark = position; let t = token(); position = mark; return t; }
fn at(value: const u8[:]) -> bool { let t = peek(); return t.kind != 3 && eq(t.value, value); }
fn eat(value: const u8[:]) -> bool { if !at(value) { return false; } token(); return true; }
fn eat_qualifier() -> bool {
    let mark = position;
    if eat(":") && eat(":") { return true; }
    position = mark; return false;
}
fn take(value: const u8[:]) -> Text {
    let t = token();
    if !eq(t.value, value) { error(cat(store("expected "), store(value), store(", found "), t.value), t.pos); }
    return t.value;
}
fn take_text(value: Text) {
    let t = token(); if !same(t.value, value) { error(cat(store("expected "), value, store(", found "), t.value), t.pos); }
}
fn take_name() -> Text {
    let t = token(); if t.kind != 1 { fail("expected name", t.pos); } return t.value;
}
fn precedence(op: Text) -> i64 {
    if eq(op, "||") { return 1; } if eq(op, "&&") { return 2; }
    if eq(op, "==") || eq(op, "!=") { return 3; }
    if eq(op, "<") || eq(op, ">") || eq(op, "<=") || eq(op, ">=") { return 4; }
    if eq(op, "+") || eq(op, "-") { return 5; }
    if eq(op, "*") || eq(op, "/") || eq(op, "%") { return 6; }
    return -1;
}
recursive fn parse_expression(minimum: i64 = 0, depth: i64 = 0) -> i64 {
    if depth > 256 { fail("expression nesting limit exceeded", position); }
    let t = peek();
    var left: i64 = -1;
    if t.kind == 0 && (eq(t.value, "-") || eq(t.value, "!")) {
        let op = token().value;
        let arg = parse_expression(7, depth + 1);
        left = node(Node { kind: UNARY, text: op, a: arg, pos: t.pos });
    } else if eat("(") {
        left = parse_expression(0, depth + 1); take(")");
    } else if eat("[") {
        var items = List {};
        if !eat("]") {
            loop { append(items, parse_expression(0, depth + 1)); if eat("]") { break; } take(","); if eat("]") { break; } }
        }
        left = node(Node { kind: ARRAY, list: items, pos: t.pos });
    } else if eat("{") {
        var members = List {};
        if !eat("}") {
            loop {
                let key = if peek().kind == 3 { token().value } else { attribute_name() };
                take(":"); let value = parse_expression(0, depth + 1);
                append(members, node(Node { kind: ATTR, text: key, a: value }));
                if eat("}") { break; } take(","); if eat("}") { break; }
            }
        }
        left = node(Node { kind: CLASS_MAP, list: members, pos: t.pos });
    } else if t.kind == 2 { token(); left = node(Node { kind: NUM, text: t.value, pos: t.pos }); }
    else if t.kind == 3 { token(); left = node(Node { kind: STRING, text: t.value, pos: t.pos }); }
    else if t.kind == 1 {
        token();
        if eat_qualifier() {
            let member_pos = peek().pos; let member = take_name(); let qualified = cat(t.value, store("::"), member);
            let record_literal = at("{");
            let imported_record = if record_literal { imported_record_type(qualified) } else { -1 };
            if record_literal && imported_record < 0 {
                hint_code("GANDR-M004", "import the defining Goose module in this source file and use its declared name");
                fail(view(cat(store("unknown imported record type: "), qualified)), member_pos);
            }
            if imported_record >= RECORD_BASE && imported_record < LIST_BASE && eat("{") {
                var members = List {};
                if !eat("}") {
                    loop {
                        let field_pos = peek().pos; let name = take_name(); take(":"); let value = parse_expression(0, depth + 1);
                        append(members, node(Node { kind: ATTR, text: name, a: value, member_name_pos: field_pos, member_name_end: field_pos + name.len }));
                        if eat("}") { break; } take(","); if eat("}") { break; }
                    }
                }
                left = node(Node { kind: RECORD, text: records[imported_record - RECORD_BASE].name, list: members, pos: t.pos, member_name_pos: member_pos, member_name_end: member_pos + member.len });
            } else if eat("(") {
                var args = List {}; if !eat(")") { loop { append(args, parse_expression(0, depth + 1)); if eat(")") { break; } take(","); if eat(")") { break; } } }
                left = node(Node { kind: CALL, text: qualified, list: args, pos: t.pos, member_name_pos: member_pos, member_name_end: member_pos + member.len });
            } else { left = node(Node { kind: NAME, text: qualified, pos: t.pos, member_name_pos: member_pos, member_name_end: member_pos + member.len }); }
        } else if eq(t.value, "true") || eq(t.value, "false") { left = node(Node { kind: BOOL, a: if eq(t.value, "true") { 1 } else { 0 }, pos: t.pos }); }
        else if record_index(t.value) >= 0 && eat("{") {
            var members = List {};
            if !eat("}") {
                loop {
                    let field_pos = peek().pos; let name = take_name(); take(":"); let value = parse_expression(0, depth + 1);
                    append(members, node(Node { kind: ATTR, text: name, a: value, member_name_pos: field_pos, member_name_end: field_pos + name.len }));
                    if eat("}") { break; } take(","); if eat("}") { break; }
                }
            }
            left = node(Node { kind: RECORD, text: t.value, list: members, pos: t.pos });
        } else if eat("(") {
            if eq(t.value, "untrack") { let arg = parse_expression(0, depth + 1); take(")"); left = node(Node { kind: UNTRACK, a: arg, pos: t.pos }); }
            else if eq(t.value, "latest") { let arg = parse_expression(0, depth + 1); take(")"); left = node(Node { kind: LATEST, a: arg, pos: t.pos }); }
            else {
                var args = List {};
                if !eat(")") { loop { append(args, parse_expression(0, depth + 1)); if eat(")") { break; } take(","); if eat(")") { break; } } }
                left = node(Node { kind: CALL, text: t.value, list: args, pos: t.pos, member_name_pos: t.pos, member_name_end: t.pos + t.value.len });
            }
        }
        else { left = node(Node { kind: NAME, text: t.value, pos: t.pos, member_name_pos: t.pos, member_name_end: t.pos + t.value.len }); }
    } else { fail("expected an integer, boolean, binding, or expression", t.pos); }
    loop {
        if at(".") {
            // A range delimiter belongs to the enclosing async for statement,
            // while a single dot continues the ordinary member expression.
            let mark = position; token(); let range = at("."); position = mark;
            if range { break; }
            take("."); let member_pos = peek().pos; let member = take_name(); left = node(Node { kind: MEMBER, text: member, a: left, pos: nodes[left].pos, member_name_pos: member_pos, member_name_end: member_pos + member.len });
        }
        else if eat("[") { let index = parse_expression(0, depth + 1); take("]"); left = node(Node { kind: INDEX, a: left, b: index, pos: nodes[left].pos }); }
        else { break; }
    }
    while peek().kind == 0 && precedence(peek().value) >= minimum {
        let op = token().value;
        let right = parse_expression(precedence(op) + 1, depth + 1);
        left = node(Node { kind: BINARY, text: op, a: left, b: right, pos: nodes[left].pos });
    }
    if minimum == 0 && eat("?") {
        let yes = parse_expression(0, depth + 1); take(":");
        let no = parse_expression(0, depth + 1);
        left = node(Node { kind: CONDITIONAL, a: left, b: yes, c: no, pos: nodes[left].pos });
    }
    return left;
}
// Expand synchronous flush scopes into the existing ordered event instruction
// stream. A scope's closing flush is the callback-return drain; nested scopes
// therefore insert their own drain before the outer continuation.
recursive fn append_action(list: List&, action: i64) {
    if nodes[action].kind == FLUSH_SCOPE {
        // A return-valued scope is kept as a marker after its body has been
        // expanded.  The lowerer can therefore emit the ordinary body writes
        // first, capture the final expression, drain, and stage the caller's
        // assignment after the drain.
        var nested = nodes[action].list.head;
        while nested >= 0 { append_action(list, edges[nested].value); nested = edges[nested].next; }
        if nodes[action].a >= 0 { append(list, action); }
        else { let scope = nodes[action]; append(list, node(Node { kind: FLUSH, pos: scope.pos, file: scope.file, source_text: scope.source_text })); }
    } else if nodes[action].kind == ACTION && nodes[action].a >= 0 && nodes[nodes[action].a].kind == FLUSH_SCOPE {
        // Assignment form: expose the inner writes as ordinary instructions,
        // leaving one marker to perform capture -> drain -> outer assignment.
        let scope = nodes[action].a; var nested = nodes[scope].list.head;
        while nested >= 0 { append_action(list, edges[nested].value); nested = edges[nested].next; }
        append(list, action);
    } else { append(list, action); }
}
fn flush_result_candidate(id: i64) -> bool {
    // Calls are actions unless they are the explicit latest(...) projection;
    // this keeps legacy `flush() { setter(1); }` void scopes unchanged.
    return id >= 0 && nodes[id].kind != CALL;
}
fn parse_cleanup_body(body: List&, mark_effect: bool) {
    while !eat("}") {
        let statement_pos = peek().pos;
        if eat("let") {
            if mark_effect { effects_mode = true; }
            let local = take_name(); var annotation = -1; if eat(":") { let annotation_name = take_name(); if eq(annotation_name, "bool") { annotation = BOOL_TYPE; } else if eq(annotation_name, "i64") { annotation = INT_TYPE; } else { fail("effect cleanup handles support only i64 or bool; owned UTF-8 is available only as an additional cleanup argument", position); } } take("="); let expression = parse_expression(); take(";");
            if nodes[expression].kind != CALL { fail("effect locals must be initialized by a helper call", position); }
            append(body, node(Node { kind: EFFECT_LET, text: local, a: expression, b: annotation, pos: statement_pos }));
        } else if eat("cleanup") {
            if mark_effect { effects_mode = true; }
            take("("); let captured = take_name(); take(")"); take("{"); let cleanup_param = take_name(); take("=>");
            let call = take_name(); take("("); var args = List {};
            if !eat(")") { loop { append(args, parse_expression()); if eat(")") { break; } take(","); } }
            take(";"); take("}");
            if args.count < 1 || nodes[edges[args.head].value].kind != NAME || !same(nodes[edges[args.head].value].text, cleanup_param) { fail("cleanup blocks must contain one helper call whose first argument is their handle parameter", position); }
            append(body, node(Node { kind: EFFECT_CLEANUP, text: captured, aux: call, list: args, pos: statement_pos }));
        } else {
            if !mark_effect { append_action(body, parse_action()); eat(";"); continue; }
            if at("return") { fail("returned cleanup blocks are not supported; use cleanup(handle) { ... }", position); }
            let call = take_name(); if at("=") || at("+=") || at("-=") || at("*=") || at("/=") || at("%=") || at("++") || at("--") { fail("effect bodies cannot assign signals; use an event handler for state writes", position); }
            take("("); var args = List {};
            if !eat(")") { loop { append(args, parse_expression()); if eat(")") { break; } take(","); } }
            take(";"); if mark_effect && !eq(call, "print") { effects_mode = true; } append(body, node(Node { kind: if eq(call, "print") { PRINT } else { CALL }, text: call, list: args }));
        }
    }
}
recursive fn parse_action() -> i64 {
    let name_token = peek();
    let name = take_name();
    if eq(name, "onFlush") || eq(name, "onSettled") {
        let kind = if eq(name, "onFlush") { ON_FLUSH } else { ON_SETTLED };
        take("("); take(")");
        if !eat("{") { let message = cat(store(view(name)), store(" requires a trailing block")); fail(view(message), name_token.pos); }
        var body = List {};
        while !eat("}") { append_action(body, parse_action()); eat(";"); }
        return node(Node { kind: kind, list: body, pos: name_token.pos });
    }
    if eat(".") {
        let member = take_name();
        // A dotted assignment is not a ref method call. Inspect the remaining
        // path without changing how supported focus/blur calls are parsed.
        let member_end = position;
        while eat(".") { take_name(); }
        let member_write = at("=") || at("+=") || at("-=") || at("*=") || at("/=") || at("%=") || at("++") || at("--");
        position = member_end;
        if member_write { fail("direct member writes are not supported in event handlers; for record state use update(source) { draft => ... } on its writable owner where supported; props and derived values are read-only", name_token.pos); }
        if !eq(member, "focus") && !eq(member, "blur") { fail("supported ref operations are focus() and blur()", position); }
        take("("); take(")");
        return node(Node { kind: ACTION, text: if eq(member, "blur") { store("__gs_ref_blur") } else { store("__gs_ref_focus") }, aux: name, a: -1, flag: true, pos: name_token.pos });
    }
    if async_view_mode && eq(name, "reset") && at("(") {
        take("("); take(")");
        return node(Node { kind: RESET_ACTION, text: name });
    }
    if eq(name, "update") && collection_mode {
        take("("); let target = take_name(); take(")"); take("{"); let param = take_name(); take("=>");
        let start = position; var nesting: i64 = 1;
        while nesting > 0 {
            let t = token();
            if eq(t.value, "<eof>") { fail("unclosed update block", t.pos); }
            if t.kind != 3 && eq(t.value, "{") { nesting++; }
            if t.kind != 3 && eq(t.value, "}") { nesting--; if nesting == 0 { return node(Node { kind: UPDATE, text: target, aux: param, a: node(Node { text: store(source[start..t.pos]) }) }); } }
            if t.kind == 1 && (eq(t.value, "await") || eq(t.value, "flush") || eq(t.value, "update") || eq(t.value, "return")) { fail("collection update bodies currently require synchronous, normally completing helpers; nested updates, flush and return are not supported", t.pos); }
        }
    }
    if eq(name, "update") {
        take("("); let target_pos = peek().pos; let target = take_name(); take(")"); take("{"); let param = take_name(); take("=>");
        var body = List {};
        if eat("}") { fail("update block must contain at least one field assignment", position); }
        while !eat("}") {
            let field_pos = peek().pos; let field = take_name();
            if same(field, param) && at(".") {
                let mark = position; take("."); let operation = take_name();
                if eq(operation, "push") && at("(") {
                    take("("); let value = parse_expression(); take(")"); take(";"); append(body, node(Node { kind: UPDATE_OP, text: operation, a: value })); continue;
                }
                if eq(operation, "clear") && at("(") {
                    take("("); take(")"); take(";"); append(body, node(Node { kind: UPDATE_OP, text: operation })); continue;
                }
                position = mark;
            }
            if eq(field, "remove_at") && at("(") {
                take("("); let target = take_name(); if !same(target, param) { fail("remove_at requires the draft parameter", position); } take(","); let index = parse_expression(); take(")"); take(";"); append(body, node(Node { kind: UPDATE_OP, text: field, a: index })); continue;
            }
            if eq(field, "insert_at") && at("(") {
                take("("); let target = take_name(); if !same(target, param) { fail("insert_at requires the draft parameter", position); } take(","); let index = parse_expression(); take(","); let value = parse_expression(); take(")"); take(";"); var insert_args = List {}; append(insert_args, index); append(insert_args, value); append(body, node(Node { kind: UPDATE_OP, text: field, list: insert_args })); continue;
            }
            var index: i64 = -1;
            if eat("[") { index = parse_expression(); take("]"); }
            let target = if index >= 0 { node(Node { kind: INDEX, a: node(Node { kind: NAME, text: field, pos: field_pos }), b: index, pos: field_pos }) } else { node(Node { kind: NAME, text: field, pos: field_pos }) };
            take("."); var member_pos = peek().pos; var member = take_name();
            var path = List {};
            if index < 0 { append(path, node(Node { kind: NAME, text: field, pos: field_pos })); }
            append(path, node(Node { kind: NAME, text: member, pos: member_pos }));
            var lhs = node(Node { kind: MEMBER, text: member, a: target, pos: field_pos, member_name_pos: member_pos, member_name_end: member_pos + member.len });
            while eat(".") {
                member_pos = peek().pos; let next = take_name(); append(path, node(Node { kind: NAME, text: next, pos: member_pos }));
                lhs = node(Node { kind: MEMBER, text: next, a: lhs, pos: field_pos, member_name_pos: member_pos, member_name_end: member_pos + next.len }); member = next;
            }
            let op = token();
            if !eq(op.value, "=") && !eq(op.value, "+=") && !eq(op.value, "-=") && !eq(op.value, "*=") && !eq(op.value, "/=") && !eq(op.value, "%=") && !eq(op.value, "++") && !eq(op.value, "--") {
                fail("update fields require =, +=, -=, *=, /=, %=, ++ or --", op.pos);
            }
            let expression = if eq(op.value, "++") || eq(op.value, "--") {
                node(Node { kind: BINARY, text: store(if eq(op.value, "++") { "+" } else { "-" }),
                    a: lhs,
                    b: node(Node { kind: NUM, text: store("1") }) })
            } else {
                let rhs = parse_expression();
                if eq(op.value, "=") { rhs } else {
                    node(Node { kind: BINARY, text: store(if eq(op.value, "+=") { "+" } else if eq(op.value, "-=") { "-" } else if eq(op.value, "*=") { "*" } else if eq(op.value, "/=") { "/" } else { "%" }),
                        a: lhs, b: rhs, pos: field_pos })
                }
            };
            append(body, node(Node { kind: UPDATE_FIELD, text: field, aux: member, a: expression, b: index, list: path, pos: field_pos, member_name_pos: member_pos, member_name_end: member_pos + member.len }));
            take(";");
        }
        return node(Node { kind: UPDATE, text: target, aux: param, list: body, pos: target_pos });
    }
    if eq(name, "flush") {
        take("(");
        if eat("(") {
            fail("flush scopes use the Goose trailing block form: flush() { ... }");
        }
        take(")");
        if eat("{") {
            var body = List {};
            while !eat("}") { append_action(body, parse_action()); eat(";"); }
            return node(Node { kind: FLUSH_SCOPE, list: body, pos: name_token.pos });
        }
        return node(Node { kind: FLUSH, pos: name_token.pos });
    }
    if eq(name, "refresh") {
        take("("); let target = take_name(); take(")");
        return node(Node { kind: REFRESH, text: target, pos: name_token.pos });
    }
    if eat("(") {
        if eat(")") { return node(Node { kind: ACTION, text: name, a: -1, flag: true, pos: name_token.pos }); }
        let mark = position;
        var param = Text {};
        if peek().kind == 1 {
            let candidate = token().value;
            if eat("=>") { param = candidate; } else { position = mark; }
        }
        let expression = parse_expression(); take(")");
        return node(Node { kind: ACTION, text: name, aux: param, a: expression, flag: true, pos: name_token.pos });
    }
    let op = token();
    var expression: i64 = -1;
    if eq(op.value, "++") || eq(op.value, "--") {
        let lhs = node(Node { kind: STAGED, text: name });
        let rhs = node(Node { kind: NUM, text: store("1") });
        expression = node(Node { kind: BINARY, text: store(if eq(op.value, "++") { "+" } else { "-" }), a: lhs, b: rhs });
    } else if eq(op.value, "=") || eq(op.value, "+=") || eq(op.value, "-=") || eq(op.value, "*=") || eq(op.value, "/=") || eq(op.value, "%=") {
        // `result = flush() { ... finalExpression }` is represented as a
        // return-valued flush marker.  The scope itself is parsed here so the
        // normal event instruction ordering is retained.
        if eq(op.value, "=") && at("flush") {
            let flush_name = take_name(); take("("); take(")");
            if !eat("{") { fail("return-valued flush requires a trailing block"); }
            var scope_body = List {}; var scope_result: i64 = -1;
            while !eat("}") {
                let mark = position; let candidate = parse_expression();
                if flush_result_candidate(candidate) && at("}") { scope_result = candidate; take("}"); break; }
                if at(";") { take(";"); if flush_result_candidate(candidate) && at("}") { scope_result = candidate; take("}"); break; } }
                position = mark; append_action(scope_body, parse_action()); eat(";");
            }
            if scope_result < 0 { fail("return-valued flush requires a final expression"); }
            let scope = node(Node { kind: FLUSH_SCOPE, a: scope_result, list: scope_body });
            expression = scope;
        } else {
            expression = parse_expression();
        }
        if !eq(op.value, "=") {
            let lhs = node(Node { kind: STAGED, text: name });
            expression = node(Node { kind: BINARY, text: store(if eq(op.value, "+=") { "+" } else if eq(op.value, "-=") { "-" } else if eq(op.value, "*=") { "*" } else if eq(op.value, "/=") { "/" } else { "%" }), a: lhs, b: expression, pos: name_token.pos });
        }
    } else { fail("event actions must assign a signal or call an explicitly declared setter", op.pos); }
    return node(Node { kind: ACTION, text: name, a: expression, pos: name_token.pos });
}
fn parse_handler(payload: bool = false) -> i64 {
    let handler_pos = peek().pos; take("("); var parameter = Text {}; var parameter_pos: i64 = -1;
    if payload { parameter_pos = peek().pos; parameter = take_name(); } else { take(")"); }
    if payload { take(")"); }
    take("=>");
    var actions = List {};
    if eat("{") { while !eat("}") { append_action(actions, parse_action()); eat(";"); } }
    else { append_action(actions, parse_action()); }
    return node(Node { kind: HANDLER, aux: parameter, list: actions, pos: handler_pos, member_name_pos: parameter_pos, member_name_end: if parameter_pos >= 0 { parameter_pos + parameter.len } else { -1 } });
}
fn attribute_name() -> Text {
    var name = take_name();
    while eat("-") { name = cat(name, store("-"), take_name()); }
    return name;
}
fn normalized_text(start: i64, end: i64) -> Text {
    var out: u8[>..] = []; var whitespace = false; var nonempty = false;
    var i = start;
    while i < end {
        let width = space_width(i);
        if width > 0 { if !whitespace { out.push(' '); } whitespace = true; i += width; }
        else { out.push(source[i]); whitespace = false; nonempty = true; i++; }
    }
    if !nonempty { return Text {}; }
    return store(out);
}
recursive fn parse_element(depth: i64 = 0) -> i64 {
    if depth > 256 { fail("markup nesting limit exceeded", position); }
    take("<");
    let tag_pos = peek().pos;
    let fragment = eat(">");
    let tag = if fragment { store("Fragment") } else { take_name() };
    var attrs = List {};
    if fragment {
        var children = List {};
        loop {
            if position >= source.len { error(store("unclosed fragment"), position); }
            if position + 2 < source.len && source[position..position + 3] == "</>" {
                take("<"); take("/"); take(">"); break;
            }
            if source[position] == '<' { append(children, parse_element(depth + 1)); }
            else if source[position] == '{' {
                let interpolation_pos = position;
                take("{"); let expression = parse_expression(); take("}");
                append(children, node(Node { kind: INTERPOLATION, a: expression, pos: interpolation_pos }));
            } else {
                let start = position;
                while position < source.len && source[position] != '<' && source[position] != '{' { position++; }
                let text = normalized_text(start, position);
                if text.len > 0 { append(children, node(Node { kind: TEXT, text: text, pos: start })); }
            }
        }
        return node(Node { kind: FRAGMENT, text: tag, attrs: attrs, list: children, pos: tag_pos });
    }
    while !at(">") && !at("/") {
        let attr_pos = peek().pos;
        let name = attribute_name();
        var cursor = attrs.head;
        while cursor >= 0 {
            if same(nodes[edges[cursor].value].text, name) { error(cat(store("duplicate attribute "), name), position); }
            cursor = edges[cursor].next;
        }
        var value = node(Node { kind: BOOL, a: 1 });
        if eat("=") {
            if peek().kind == 3 { let literal = token(); value = node(Node { kind: STRING, text: literal.value, pos: literal.pos }); }
            else {
                take("{");
                value = if at("<") { parse_element(depth + 1) } else if eq(name, "onClick") || (eq(name, "onSubmit") && eq(tag, "form")) || (eq(name, "onChange") && (eq(tag, "input") || eq(tag, "select"))) || eq(name, "onInput") || eq(name, "onKeyDown") || eq(name, "onFocus") || eq(name, "onBlur") { parse_handler(eq(name, "onChange") || (!collection_mode && (eq(name, "onInput") || eq(name, "onKeyDown")))) } else { parse_expression() };
                take("}");
            }
        }
        append(attrs, node(Node { kind: ATTR, text: name, a: value, pos: attr_pos }));
    }
    var children = List {};
    var closing_name_pos: i64 = -1;
    var closing_name_end: i64 = -1;
    if eat("/") { take(">"); return node(Node { kind: ELEMENT, text: tag, attrs: attrs, pos: tag_pos }); }
    take(">");
    loop {
        if position >= source.len { error(cat(store("unclosed element "), tag), position); }
        if position + 1 < source.len && source[position] == '<' && source[position + 1] == '/' {
            take("<"); take("/");
            closing_name_pos = peek().pos;
            take_text(tag);
            closing_name_end = position;
            take(">"); break;
        }
        if source[position] == '<' { append(children, parse_element(depth + 1)); }
        else if source[position] == '{' {
            let interpolation_pos = position;
            take("{");
            if eq(tag, "For") {
                let param = take_name(); take("=>"); let tree = parse_element(depth + 1); take("}");
                append(children, node(Node { kind: ROW_BLOCK, text: param, a: tree }));
            } else {
                let expression = parse_expression(); take("}");
                append(children, node(Node { kind: INTERPOLATION, a: expression, pos: interpolation_pos }));
            }
        } else {
            let start = position;
            while position < source.len && source[position] != '<' && source[position] != '{' { position++; }
            let text = normalized_text(start, position);
            if text.len > 0 { append(children, node(Node { kind: TEXT, text: text, pos: start })); }
        }
    }
    return node(Node { kind: ELEMENT, text: tag, attrs: attrs, list: children, pos: tag_pos, member_name_pos: closing_name_pos, member_name_end: closing_name_end });
}
recursive fn record_leaf_count(typ: i32, depth: i32 = 0) -> i64 {
    if depth > 4 { fail("nested record depth exceeds the default-profile limit", position); }
    var total: i64 = 0; var p = records[typ - RECORD_BASE].fields.head;
    while p >= 0 {
        let field = nodes[edges[p].value];
        if field.a >= LIST_BASE && field.a < ENUM_BASE { total += 8 * record_leaf_count((field.a - LIST_BASE + RECORD_BASE) as i32, depth + 1); }
        else if field.a >= RECORD_BASE && field.a < LIST_BASE { total += record_leaf_count(field.a as i32, depth + 1); }
        else { total++; }
        if total > 32 { fail("nested record expanded field count exceeds the default-profile limit", position); }
        p = edges[p].next;
    }
    return total;
}
fn callback_type_name() -> Text {
    var name = take_name();
    if eat(":") { take(":"); name = cat(name, store("::"), take_name()); }
    return name;
}
fn record_has_nested(typ: i32) -> bool {
    var p = records[typ - RECORD_BASE].fields.head;
    while p >= 0 { if nodes[edges[p].value].a >= RECORD_BASE && nodes[edges[p].value].a < LIST_BASE { return true; } p = edges[p].next; }
    return false;
}
// The standalone async result profile has one deliberately small recursive
// record slice.  A result may contain a declared record one level deep, but
// not a third record level, and the complete tree may contain at most eight
// scalar leaves.  Other profiles keep the conservative flat-record gate.
recursive fn async_record_leaf_count(typ: i32, depth: i32 = 0) -> i64 {
    var total: i64 = 0; var p = records[typ - RECORD_BASE].fields.head;
    while p >= 0 {
        let field = nodes[edges[p].value];
        if field.a >= RECORD_BASE && field.a < LIST_BASE {
            if depth >= 1 { fail("async nested records support at most two record levels", position); }
            total += async_record_leaf_count(field.a as i32, depth + 1);
        } else { total++; }
        if total > 8 { fail("async nested records support at most eight scalar leaves", position); }
        p = edges[p].next;
    }
    return total;
}
fn parse_record() {
    let name_pos = peek().pos; let name = take_name();
    if record_index(name) >= 0 || imported_enum_type(name) >= 0 { error(cat(store("duplicate record type "), name), name_pos); }
    var fields = List {}; var has_nested = false; take("{");
    while !eat("}") {
        let field_pos = peek().pos; let field = take_name(); take(":"); let type_pos = peek().pos; var typ = take_name(); if eat(":") { take(":"); typ = cat(typ, store("::"), take_name()); } var list_field = false; if eat("[") { take(">"); take("."); take("."); take("]"); list_field = true; } let nested = record_index(typ); let imported_enum = imported_enum_type(typ);
        if !eq(typ, "i64") && !eq(typ, "bool") && !eq(typ, "string") && nested < 0 && imported_enum < 0 { error(cat(store("record fields require i64, bool, string, a fieldless imported enum or a previously declared record; "), name, store("."), field, store(" received "), typ), type_pos); }
        if list_field && nested < 0 { error(cat(store("record list fields require a previously declared record element type; "), name, store("."), field), type_pos); }
        if list_field && (actions_mode || async_mode || async_view_mode || collection_mode || stream_output_mode) { fail("record list fields are supported only in the default synchronous profile", type_pos); }
        if nested >= 0 && (actions_mode || collection_mode) { fail("nested records are supported only in standalone async/async-view or default synchronous profiles"); }
        if async_view_mode && imported_enum >= 0 && imported_type_is_server_private(imported_enum) { fail("client/shared functions cannot declare a record field using a private server enum; declare or import the enum in the shared functions input, or keep the record server-only", position); }
        if imported_enum >= 0 && (actions_mode || collection_mode) { fail("record fields containing imported enums are supported in synchronous and async profiles, but not actions or collections"); }
        if nested >= 0 || list_field { has_nested = true; }
        var p = fields.head;
        while p >= 0 { if same(nodes[edges[p].value].text, field) { error(cat(store("duplicate record field "), name, store("."), field), field_pos); } p = edges[p].next; }
        append(fields, node(Node { kind: NAME, text: field, a: if list_field { LIST_BASE + nested } else if nested >= 0 { RECORD_BASE + nested } else if imported_enum >= 0 { imported_enum } else if eq(typ, "bool") { BOOL_TYPE } else if eq(typ, "string") { STRING_TYPE } else { INT_TYPE }, pos: field_pos, member_name_pos: field_pos, member_name_end: field_pos + field.len }));
        if eat("}") { break; } take(",");
    }
    if fields.count == 0 { fail("records must have at least one field", position); }
    if records.len >= 128 { fail("record type limit exceeded", position); }
    if (async_mode || async_view_mode) && fields.count > 8 { fail("async records support at most eight scalar fields", position); }
    let record_type = records.len; records.push(RecordType { name: name, fields: fields, origin_file: parse_file, name_pos: name_pos });
    if has_nested { record_leaf_count(RECORD_BASE + record_type as i32); if async_mode || async_view_mode { async_record_leaf_count(RECORD_BASE + record_type as i32); } }
    eat(";");
}
fn parse_import_declaration() {
    if !at(".") {
        let alias = take_name();
        if !eat("from") { fail("GSX imports require Goose form: import name from \"path\";"); }
        let imported = token();
        if imported.kind != 3 { fail("Goose module imports require a quoted path", imported.pos); }
        take(";");
        module_imports.push(ModuleImport { path: imported.value, owner: parse_file, alias: alias, ordinary: true, path_pos: imported.pos });
        return;
    }
    let path_pos = peek().pos; eat(".");
    var path: u8[>..] = [];
    let first = take_name(); path.append(view(first));
    while eat(".") { path.push('/'); let segment = take_name(); path.append(view(segment)); }
    path.append(".gsx");
    take(";");
    module_imports.push(ModuleImport { path: store(path), owner: parse_file, alias: Text {}, ordinary: false, path_pos: path_pos });
}
fn resource_operation() -> ResourceOperation {
    let module = take_name(); take(":"); take(":"); let name = take_name(); take("("); var parameter = Text {};
    if !eat(")") { parameter = take_name(); take(")"); }
    take("->"); let result = take_name(); take(";"); return ResourceOperation { module: module, name: name, parameter: parameter, result: result };
}
fn same_resource_operation_name(a: ResourceOperation, b: ResourceOperation) -> bool { same(a.module, b.module) && same(a.name, b.name) }
fn same_resource_operation_call(a: ResourceOperation, b: ResourceOperation) -> bool { same_resource_operation_name(a, b) && same(a.parameter, b.parameter) }
fn resource_adapter_imported(module: Text) -> bool { for imported in imported_modules { if same(imported.alias, module) { return true; } } return false; }
fn parse_resource() {
    for component in components { if same(component.origin_file, parse_file) { fail("declare resource contracts before components", position); } }
    let name = take_name(); take("{"); var issuer = ResourceOperation {}; var inspect = ResourceOperation {}; var consume = ResourceOperation {}; var cleanup = ResourceOperation {}; var issuer_seen = false; var inspect_seen = false; var consume_seen = false; var cleanup_seen = false;
    while !eat("}") {
        if eat("issuer") { if issuer_seen { fail("resource contracts allow one issuer declaration", position); } issuer_seen = true; issuer = resource_operation(); }
        else if eat("consume") { if consume_seen { fail("resource contracts allow one consume declaration", position); } consume_seen = true; consume = resource_operation(); }
        else if eat("cleanup") { if cleanup_seen { fail("resource contracts allow one cleanup declaration", position); } cleanup_seen = true; cleanup = resource_operation(); }
        else if eat("inspect") { if inspect_seen { fail("resource contracts allow one inspect declaration", position); } inspect_seen = true; inspect = resource_operation(); }
        else { fail("resource contracts require issuer, inspect, consume or cleanup declarations", position); }
    }
    if issuer.module.len == 0 || consume.module.len == 0 || cleanup.module.len == 0 { fail("resource contracts require exactly one issuer, consume and cleanup operation", position); }
    if !same(issuer.result, name) { fail("resource issuers must return their declared resource type", position); }
    if issuer.parameter.len != 0 || !same(consume.parameter, name) || !same(cleanup.parameter, name) || (inspect_seen && !same(inspect.parameter, name)) { fail("resource issuer takes no parameter; inspect, consume and cleanup require the declared resource type", position); }
    if same_resource_operation_call(consume, cleanup) || (inspect_seen && (same_resource_operation_call(inspect, consume) || same_resource_operation_call(inspect, cleanup))) { fail("resource inspect, consume and cleanup cannot use the same adapter overload", position); }
    if name.len >= 64 || issuer.module.len >= 64 || issuer.name.len >= 64 || (inspect_seen && (inspect.module.len >= 64 || inspect.name.len >= 64)) || consume.module.len >= 64 || consume.name.len >= 64 || cleanup.module.len >= 64 || cleanup.name.len >= 64 { fail("resource contract and operation names must be shorter than 64 bytes", position); }
    if !eq(cleanup.result, "bool") { fail("resource cleanup operations must return bool", position); }
    if !eq(consume.result, "i64") && !eq(consume.result, "bool") { fail("resource consumes currently support only i64 or bool results", position); }
    if inspect_seen && !eq(inspect.result, "i64") && !eq(inspect.result, "bool") { fail("resource inspect operations currently support only i64 or bool results", position); }
    if !resource_adapter_imported(issuer.module) || (inspect_seen && !resource_adapter_imported(inspect.module)) || !resource_adapter_imported(consume.module) || !resource_adapter_imported(cleanup.module) { fail("resource operations require explicit ordinary imports for each adapter module", position); }
    for existing in resource_contracts {
        if same(existing.name, name) { fail("duplicate resource contract", position); }
        // Issuers are zero-argument adapter calls.  Reusing one for two
        // nominal resources cannot be selected by the authoring call, and
        // lower_expression resolves matching operations in declaration order.
        if same(existing.issuer.module, issuer.module) && same(existing.issuer.name, issuer.name) && existing.issuer.parameter.len == 0 && issuer.parameter.len == 0 {
            var message: u8[>..] = [];
            format(message, "duplicate zero-argument resource issuer operation ", view(issuer.module), "::", view(issuer.name), " cannot select nominal resources ", view(existing.name), " and ", view(name), "; use distinct issuer adapter operations");
            fail(message, position);
        }
    }
    resource_contracts.push(ResourceContract { name: name, issuer: issuer, inspect: inspect, consume: consume, cleanup: cleanup });
}
fn parse_colocated_style(start: i64) {
    if !colocated_css_mode { fail("top-level <style> requires --private-colocated-css", start); }
    for style in colocated_styles {
        if same(style.file, parse_file) { fail("duplicate top-level <style> block", start); }
    }
    let content_start = start + 7;
    let content_end = css_style_end(source, content_start);
    if content_end < 0 { fail("unterminated top-level <style> block", start); }
    position = content_end + 8;
    colocated_styles.push(ColocatedStyle {
        file:          parse_file, source_text: parse_source, start: start,
        content_start: content_start, content_end: content_end, end: position,
    });
}

fn parse() {
    parse_file = store(filename); parse_source = store(source);
    loop {
        let declaration = peek();
        if declaration.kind != 3 && eq(declaration.value, "<eof>") { break; }
        if declaration.pos + 7 <= source.len && source[declaration.pos..declaration.pos + 7] == "<style>" {
            parse_colocated_style(declaration.pos);
            continue;
        }
        if eat("import") { parse_import_declaration(); continue; }
        if eat("struct") { parse_record(); continue; }
        if eat("resource") { parse_resource(); continue; }
        take("fn"); let name_pos = peek().pos; let name = take_name(); var props = List {}; var callback_props = List {};
        if eat("<") {
            if !at(">") {
                loop {
                    let callback_name_pos = peek().pos; let callback_name = take_name(); take(":"); take("fn"); take("(");
                    var callback_type_id = RESET_TYPE; var callback_result_type = RESET_TYPE;
                    if !eat(")") {
                        let callback_type = callback_type_name();
                        let callback_record = record_index(callback_type);
                        let imported_callback = imported_enum_type(callback_type);
                        if !eq(callback_type, "i64") && !eq(callback_type, "bool") && !eq(callback_type, "string") && callback_record < 0 && imported_callback < 0 { fail("component callbacks require fn(), fn(i64), fn(bool), fn(string), fn(Enum) or fn(Record)", position); }
                        callback_type_id = if callback_record >= 0 { RECORD_BASE + callback_record } else if imported_callback >= 0 { imported_callback } else if eq(callback_type, "bool") { BOOL_TYPE } else if eq(callback_type, "string") { STRING_TYPE } else { INT_TYPE };
                        take(")");
                    }
                    if eat("->") {
                        let result_name = callback_type_name();
                        let imported_result = imported_enum_type(result_name);
                        if !eq(result_name, "i64") && !eq(result_name, "bool") && !eq(result_name, "string") && imported_result < 0 { fail("returning component callbacks support only scalar i64, bool, string or imported enum results", position); }
                        callback_result_type = if imported_result >= 0 { imported_result } else if eq(result_name, "bool") { BOOL_TYPE } else if eq(result_name, "string") { STRING_TYPE } else { INT_TYPE };
                        // Returning projections remain pure and scalar-result-only, but
                        // declared records are safe inputs: the lowerer specializes the
                        // call in the owner's environment and never stores a callback
                        // value or record handle in the child.
                        if callback_type_id != RESET_TYPE && callback_type_id != INT_TYPE && callback_type_id != BOOL_TYPE && callback_type_id != STRING_TYPE && (callback_type_id < RECORD_BASE || (callback_type_id >= LIST_BASE && callback_type_id < ENUM_BASE)) { fail("returning component callbacks support only scalar, imported enum or declared record inputs", position); }
                    }
                    var duplicate = callback_props.head; while duplicate >= 0 { if same(nodes[edges[duplicate].value].text, callback_name) { error(cat(store("duplicate callback prop "), callback_name), callback_name_pos); } duplicate = edges[duplicate].next; }
                    append(callback_props, node(Node { kind: NAME, text: callback_name, a: CALLBACK_TYPE, b: callback_type_id, c: callback_result_type, pos: callback_name_pos }));
                    if eat(">") { break; } take(",");
                }
            } else { take(">"); }
        }
        take("(");
        if eq(name, "Title") || eq(name, "Meta") { fail("Title and Meta are reserved document-head components", position); }
        if eq(name, "For") { fail("For is reserved for keyed collection rendering", position); }
        if !eat(")") {
            loop {
                let prop_pos = peek().pos; let prop = take_name(); take(":");
                var type_pos = peek().pos; var type_end = type_pos + peek().value.len; var annotation = take_name();
                if eat(":") { take(":"); type_pos = peek().pos; let member = take_name(); type_end = type_pos + member.len; annotation = cat(annotation, store("::"), member); }
                let record = record_index(annotation);
                let imported_record = imported_record_type(annotation);
                let imported_enum = imported_enum_type(annotation);
                var list_prop = false;
                if at("[") {
                    if record < 0 || collection_mode || async_view_mode || actions_mode || stream_output_mode { fail("record-list props require a declared record in the static default profile", type_pos); }
                    take("["); take(">"); take("."); take("."); take("]"); list_prop = true;
                }
                let children = eq(annotation, "Children"); var default_value: i64 = -1;
                let ref_prop = eq(annotation, "HTMLElement");
                if children && collection_mode { fail("Children slots are not supported in the experimental collection profile", position); }
                let failure_info = async_view_mode && eq(annotation, "FailureInfo");
                let reset = async_view_mode && eq(annotation, "fn");
                if reset { take("("); take(")"); }
                if eq(annotation, "fn") && !reset {
                    fail("component callback props use angle-bracket syntax: fn Child<onChange: fn()>() (see docs/reference/callbacks.md)", type_pos);
                }
                if eat("=") {
                    if !children || !at("<") { fail("only Children parameters support GSX defaults", position); }
                    default_value = parse_element(0);
                    if nodes[default_value].kind != FRAGMENT || nodes[default_value].list.count != 0 { fail("Children defaults must be an empty fragment <></>", nodes[default_value].pos); }
                }
                if !eq(annotation, "i64") && !eq(annotation, "bool") && !eq(annotation, "string") && record < 0 && imported_record < 0 && imported_enum < 0 && !children && !failure_info && !reset && !ref_prop { fail("component parameters require i64, bool, string, HTMLElement, Children, FailureInfo or a declared scalar record", position); }
                var p = props.head;
                while p >= 0 { if same(nodes[edges[p].value].text, prop) { error(cat(store("duplicate prop "), prop), prop_pos); } p = edges[p].next; }
                var callback_duplicate = callback_props.head;
                while callback_duplicate >= 0 {
                    if same(nodes[edges[callback_duplicate].value].text, prop) {
                        error(cat(store("value prop duplicates callback prop "), prop), prop_pos);
                    }
                    callback_duplicate = edges[callback_duplicate].next;
                }
                append(props, node(Node { kind: NAME, text: prop, a: if children { CHILDREN_TYPE } else if reset { RESET_TYPE } else if failure_info { FAILURE_INFO_TYPE } else if ref_prop { REF_TYPE } else if list_prop { LIST_BASE + record } else if record >= 0 { RECORD_BASE + record } else if imported_record >= 0 { imported_record } else if imported_enum >= 0 { imported_enum } else if eq(annotation, "bool") { BOOL_TYPE } else if eq(annotation, "string") { STRING_TYPE } else { INT_TYPE }, b: default_value, pos: prop_pos, type_name_pos: type_pos, type_name_end: type_end }));
                if eat(")") { break; } take(","); if eat(")") { break; }
            }
        }
        var context = List {};
        if eat("from") {
            if collection_mode || stream_output_mode || actions_mode || async_server_function_start >= 0 {
                fail("ancestor context requires the default or private non-streaming view profile without server functions", position);
            }
            take("(");
            if !eat(")") {
                loop {
                    let context_pos = peek().pos; let context_name = take_name(); take(":"); var context_type = take_name(); var context_callback = false; var context_callback_type = RESET_TYPE; var context_callback_result = RESET_TYPE;
                    if eq(context_type, "fn") {
                        context_callback = true;
                        take("(");
                        if !eat(")") { let callback_annotation = callback_type_name(); let callback_record = record_index(callback_annotation); let imported_callback = imported_enum_type(callback_annotation); if !eq(callback_annotation, "i64") && !eq(callback_annotation, "bool") && !eq(callback_annotation, "string") && callback_record < 0 && imported_callback < 0 { fail("context callbacks require fn(), fn(i64), fn(bool), fn(string), fn(Enum) or fn(Record)", position); } context_callback_type = if callback_record >= 0 { RECORD_BASE + callback_record } else if imported_callback >= 0 { imported_callback } else if eq(callback_annotation, "bool") { BOOL_TYPE } else if eq(callback_annotation, "string") { STRING_TYPE } else { INT_TYPE }; take(")"); }
                        if eat("->") { let result_name = callback_type_name(); let imported_result = imported_enum_type(result_name); if !eq(result_name, "i64") && !eq(result_name, "bool") && !eq(result_name, "string") && imported_result < 0 { fail("returning context callbacks support only scalar or imported enum results", position); } context_callback_result = if imported_result >= 0 { imported_result } else if eq(result_name, "bool") { BOOL_TYPE } else if eq(result_name, "string") { STRING_TYPE } else { INT_TYPE }; }
                    } else if eat(":") { take(":"); context_type = cat(context_type, store("::"), take_name()); }
                    let context_record = record_index(context_type);
                    let context_imported_record = imported_record_type(context_type);
                    let context_imported_enum = imported_enum_type(context_type);
                    if !eq(context_type, "fn") && !eq(context_type, "i64") && !eq(context_type, "bool") && !eq(context_type, "string") && context_record < 0 && context_imported_record < 0 && context_imported_enum < 0 {
                        fail("context values require i64, bool, string, an imported enum, or a declared scalar record", position);
                    }
                    if async_view_mode && !eq(context_type, "i64") && !eq(context_type, "bool") {
                        fail(if sync_owned_view_mode { "job-free conditional views support only i64/bool inherited context values" } else { "async views support only i64/bool inherited context values" }, context_pos);
                    }
                    var duplicate_context = context.head;
                    while duplicate_context >= 0 {
                        if same(nodes[edges[duplicate_context].value].text, context_name) {
                            error(cat(store("duplicate context value "), context_name), context_pos);
                        }
                        duplicate_context = edges[duplicate_context].next;
                    }
                    for parameters in [props, callback_props] {
                        var parameter = parameters.head;
                        while parameter >= 0 {
                            if same(nodes[edges[parameter].value].text, context_name) {
                                error(cat(store("context value duplicates component prop "), context_name), context_pos);
                            }
                            parameter = edges[parameter].next;
                        }
                    }
                    append(context, node(Node { kind: NAME, text: context_name, a: if context_callback { CALLBACK_TYPE } else if context_record >= 0 { RECORD_BASE + context_record } else if context_imported_record >= 0 { context_imported_record } else if context_imported_enum >= 0 { context_imported_enum } else if eq(context_type, "bool") { BOOL_TYPE } else if eq(context_type, "string") { STRING_TYPE } else { INT_TYPE }, b: context_callback_type, c: context_callback_result, pos: context_pos }));
                    if eat(")") { break; } take(",");
                }
            }
        }
        if eat("->") {
            let result_name = take_name();
            if !eq(result_name, "i64") && !eq(result_name, "string") { fail("key functions support only i64 or string results", position); }
            let result_type = if eq(result_name, "string") { STRING_TYPE } else { INT_TYPE };
            take("{"); take("return"); let expression = parse_expression(); take(";"); take("}");
            if props.count != 1 { fail("key functions require exactly one record parameter", position); }
            let param = nodes[edges[props.head].value];
            if param.a < RECORD_BASE { fail("key functions require a scalar record parameter", position); }
            for k in key_functions { if same(k.name, name) { fail("duplicate key function", position); } }
            key_functions.push(KeyFunction { name: name, param: param.text, record: param.a as i32, expression: expression, result: result_type }); continue;
        }
        take("{"); var decls = List {}; var callbacks = List {};
        while at("let") || at("signal") || at("effect") || at("fn") || at("ref") || at("onSettled") || at("onFlush") {
            if at("onFlush") { fail("onFlush belongs in an event handler; use onSettled for component setup", peek().pos); }
            if at("onSettled") {
                let hook_pos = peek().pos; take("onSettled"); take("("); take(")"); take("{"); var hook_body = List {};
                parse_cleanup_body(hook_body, false);
                let hook_node = node(Node { kind: ON_SETTLED, list: hook_body, pos: hook_pos }); let hook_decl = declarations.len; declarations.push(Decl { kind: ON_SETTLED, name: store("onSettled"), expression: hook_node, body: hook_body, name_pos: hook_pos }); append(decls, hook_decl); continue;
            }
            if at("fn") {
                take("fn"); let callback_name_pos = peek().pos; let callback_name = take_name(); take("("); var callback_param = Text {}; var callback_type_id = RESET_TYPE; var callback_result_type = RESET_TYPE;
                if !eat(")") {
                    callback_param = take_name(); take(":");
                    let callback_type = callback_type_name(); let callback_record = record_index(callback_type); if !eq(callback_type, "i64") && !eq(callback_type, "bool") && !eq(callback_type, "string") && callback_record < 0 && imported_enum_type(callback_type) < 0 { fail("component callbacks currently require fn() or an i64, bool, string or declared record parameter", position); }
                    let imported_callback = imported_enum_type(callback_type);
                    callback_type_id = if callback_record >= 0 { RECORD_BASE + callback_record } else if imported_callback >= 0 { imported_callback } else if eq(callback_type, "bool") { BOOL_TYPE } else if eq(callback_type, "string") { STRING_TYPE } else { INT_TYPE };
                    take(")");
                }
                if eat("->") {
                    let result_name = callback_type_name();
                    let imported_result = imported_enum_type(result_name);
                    if !eq(result_name, "i64") && !eq(result_name, "bool") && !eq(result_name, "string") && imported_result < 0 { fail("returning local callbacks support only scalar i64, bool, string or imported enum results", position); }
                    callback_result_type = if imported_result >= 0 { imported_result } else if eq(result_name, "bool") { BOOL_TYPE } else if eq(result_name, "string") { STRING_TYPE } else { INT_TYPE };
                    if callback_type_id != RESET_TYPE && callback_type_id != INT_TYPE && callback_type_id != BOOL_TYPE && callback_type_id != STRING_TYPE && (callback_type_id < RECORD_BASE || (callback_type_id >= LIST_BASE && callback_type_id < ENUM_BASE)) { fail("returning local callbacks support only scalar, imported enum or declared record inputs", position); }
                }
                take("{"); var body = List {};
                if eat("}") { fail("component callback must contain an action", position); }
                if callback_result_type != RESET_TYPE {
                    if !eat("return") { fail("returning callback must contain exactly one return expression", position); }
                    let result = parse_expression(); take(";"); append(body, node(Node { kind: RETURN, a: result }));
                    take("}");
                } else {
                    while !eat("}") { append_action(body, parse_action()); eat(";"); }
                }
                var duplicate = callbacks.head; while duplicate >= 0 { if same(nodes[edges[duplicate].value].text, callback_name) { error(cat(store("duplicate local callback "), callback_name), callback_name_pos); } duplicate = edges[duplicate].next; }
                let callback = node(Node { kind: NAME, text: callback_name, aux: callback_param, b: callback_type_id, c: callback_result_type, list: body, pos: callback_name_pos }); append(callbacks, callback);
                let callback_decl = declarations.len; declarations.push(Decl { kind: CALLBACK, name: callback_name, setter: callback_param, param_type: callback_type_id, expression: -1, body: body }); append(decls, callback_decl);
                continue;
            }
            let keyword = token().value; var decl_name = Text {}; var setter = Text {}; var expression: i64 = -1; var kind = SIGNAL; var decl_name_pos: i64 = -1;
            if eq(keyword, "ref") {
                decl_name = take_name(); take(":");
                let interface_name = take_name();
                if !eq(interface_name, "HTMLElement") { fail("refs currently support only HTMLElement slots", position); }
                setter = interface_name; kind = REF_DECL;
                take(";"); let id = declarations.len;
                declarations.push(Decl { kind: kind, name: decl_name, setter: setter, expression: -1 }); append(decls, id);
                continue;
            } else if eq(keyword, "effect") {
                take("("); let trigger = parse_expression(); take(")"); take("{");
                let param = take_name(); take("=>"); var body = List {};
                parse_cleanup_body(body, true);
                eat(";"); let id = declarations.len;
                declarations.push(Decl { kind: EFFECT, name: param, expression: trigger, body: body }); append(decls, id);
                continue;
            }
            if eq(keyword, "signal") {
                kind = INFERRED;
                decl_name_pos = peek().pos; decl_name = take_name(); var annotation = Text {}; var annotation_label = Text {}; var annotation_pos: i64 = -1; var annotation_end: i64 = -1;
                if eat(":") {
                    annotation = callback_type_name(); annotation_label = annotation; annotation_end = position;
                    var short_start = annotation.len; while short_start > 0 && view(annotation)[short_start - 1] != ':' { short_start--; }
                    annotation_pos = annotation_end - (annotation.len - short_start);
                    if collection_mode && record_index(annotation) >= 0 {
                        take("["); take(">"); take("."); take("."); take("]"); annotation = cat(annotation, store("[>..]"));
                    } else if record_index(annotation) >= 0 { annotation = type_name(RECORD_BASE + record_index(annotation));
                    } else if !collection_mode && imported_record_type(annotation) >= 0 { annotation = type_name(imported_record_type(annotation));
                    } else if !collection_mode && imported_enum_type(annotation) >= 0 { annotation = type_name(imported_enum_type(annotation));
                    } else if !eq(annotation, "i64") && !eq(annotation, "bool") && !eq(annotation, "string") { fail(if collection_mode { "client collection signal annotations require i64, bool, string or a declared record collection" } else { "signal type must be i64, bool, string, a declared record or an imported enum" }, annotation_pos); }
                }
                take("="); expression = parse_expression();
                if annotation.len > 0 { expression = node(Node { kind: TYPED, text: annotation, aux: annotation_label, a: expression, pos: nodes[expression].pos, member_name_pos: annotation_pos, member_name_end: annotation_end }); }
            } else if eat("[") {
                decl_name = take_name(); take(","); setter = take_name(); take("]"); take("="); take("createSignal"); take("(");
                expression = parse_expression(); take(")");
            } else {
                decl_name_pos = peek().pos; decl_name = take_name();
                var annotation = Text {}; var annotation_label = Text {}; var annotation_pos: i64 = -1; var annotation_end: i64 = -1;
                if eat(":") {
                    annotation = callback_type_name(); annotation_label = annotation; annotation_end = position;
                    var short_start = annotation.len; while short_start > 0 && view(annotation)[short_start - 1] != ':' { short_start--; }
                    annotation_pos = annotation_end - (annotation.len - short_start);
                    if collection_mode { fail("typed component let bindings are not supported in the client collection profile", annotation_pos); }
                    if record_index(annotation) >= 0 { annotation = type_name(RECORD_BASE + record_index(annotation)); }
                    else if imported_record_type(annotation) >= 0 { annotation = type_name(imported_record_type(annotation)); }
                    else if imported_enum_type(annotation) >= 0 { annotation = type_name(imported_enum_type(annotation)); }
                    else if !eq(annotation, "i64") && !eq(annotation, "bool") && !eq(annotation, "string") { fail("let type must be i64, bool, string, a declared record or an imported enum", annotation_pos); }
                }
                take("=");
                if eat("createMemo") {
                    if annotation.len > 0 { fail("use signal for a typed reactive derivation", position); }
                    take("("); take("("); take(")"); take("=>"); expression = parse_expression(); take(")"); kind = MEMO;
                } else { expression = parse_expression(); kind = CONSTANT; }
                if annotation.len > 0 { expression = node(Node { kind: TYPED, text: annotation, aux: annotation_label, a: expression, flag: true, pos: nodes[expression].pos, member_name_pos: annotation_pos, member_name_end: annotation_end }); }
            }
            take(";"); let id = declarations.len;
            declarations.push(Decl { kind: kind, name: decl_name, setter: setter, expression: expression, name_pos: decl_name_pos }); append(decls, id);
        }
        take("return"); let parenthesized = eat("("); let tree = parse_element(); if parenthesized { take(")"); } take(";"); take("}");
        if component_index(name) >= 0 { error(cat(store("duplicate component "), name)); }
        var callback_cursor = callback_props.head; while callback_cursor >= 0 { append(props, edges[callback_cursor].value); callback_cursor = edges[callback_cursor].next; }
        if collection_mode && callback_props.count > 0 { fail("typed component callbacks are not supported in the client collection profile", position); }
        // Static callback props expand through the owner event lane. Unsupported
        // callback bodies retain their existing lowering diagnostics.
        components.push(Component { name: name, props: props, declarations: decls, callbacks: callbacks, context: context, tree: tree, origin_file: parse_file, name_pos: name_pos });
    }
}
