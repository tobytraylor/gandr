namespace gs;
import std;
import json;
import common;

struct Token { value: Text, pos: i64, kind: i32 = 0 }
var position: i64 = 0;
fn token() -> Token {
    loop {
        if position >= source.len { return Token { value: store("<eof>"), pos: position }; }
        let whitespace = space_width(position);
        if whitespace > 0 { position += whitespace; continue; }
        if position + 1 < source.len && source[position] == '/' && source[position + 1] == '/' {
            while position < source.len && source[position] != '\n' { position++; }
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
    for op in ["=>", "->", "==", "!=", "<=", ">=", "&&", "||", "+=", "-=", "++", "--"] {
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
            let member = take_name(); let qualified = cat(t.value, store("::"), member);
            if eat("(") {
                var args = List {}; if !eat(")") { loop { append(args, parse_expression(0, depth + 1)); if eat(")") { break; } take(","); } }
                left = node(Node { kind: CALL, text: qualified, list: args, pos: t.pos });
            } else { left = node(Node { kind: NAME, text: qualified, pos: t.pos }); }
        } else if eq(t.value, "true") || eq(t.value, "false") { left = node(Node { kind: BOOL, a: if eq(t.value, "true") { 1 } else { 0 }, pos: t.pos }); }
        else if record_index(t.value) >= 0 && eat("{") {
            var members = List {};
            if !eat("}") {
                loop {
                    let name = take_name(); take(":"); let value = parse_expression(0, depth + 1);
                    append(members, node(Node { kind: ATTR, text: name, a: value }));
                    if eat("}") { break; } take(","); if eat("}") { break; }
                }
            }
            left = node(Node { kind: RECORD, text: t.value, list: members, pos: t.pos });
        } else if eat("(") {
            if eq(t.value, "untrack") { let arg = parse_expression(0, depth + 1); take(")"); left = node(Node { kind: UNTRACK, a: arg, pos: t.pos }); }
            else if eq(t.value, "latest") { let arg = parse_expression(0, depth + 1); take(")"); left = node(Node { kind: LATEST, a: arg, pos: t.pos }); }
            else if collection_mode || async_mode || async_view_mode || actions_mode || effects_mode {
                var args = List {};
                if !eat(")") { loop { append(args, parse_expression(0, depth + 1)); if eat(")") { break; } take(","); } }
                left = node(Node { kind: CALL, text: t.value, list: args, pos: t.pos });
            } else { take(")"); left = node(Node { kind: READ, text: t.value, pos: t.pos }); }
        }
        else { left = node(Node { kind: NAME, text: t.value, pos: t.pos }); }
    } else { fail("expected an integer, boolean, binding, or expression", t.pos); }
    loop {
        if eat(".") { left = node(Node { kind: MEMBER, text: take_name(), a: left, pos: nodes[left].pos }); }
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
        var nested = nodes[action].list.head;
        while nested >= 0 { append_action(list, edges[nested].value); nested = edges[nested].next; }
        append(list, node(Node { kind: FLUSH }));
    } else { append(list, action); }
}
recursive fn parse_action() -> i64 {
    let name = take_name();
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
        take("("); let target = take_name(); take(")"); take("{"); let param = take_name(); take("=>");
        var body = List {};
        if eat("}") { fail("update block must contain at least one field assignment", position); }
        while !eat("}") {
            let field = take_name(); var index: i64 = -1;
            if eat("[") { index = parse_expression(); take("]"); }
            let target = if index >= 0 { node(Node { kind: INDEX, a: node(Node { kind: NAME, text: field }), b: index }) } else { node(Node { kind: NAME, text: field }) };
            take("."); var member = take_name();
            var path = List {};
            if index < 0 { append(path, node(Node { kind: NAME, text: field })); append(path, node(Node { kind: NAME, text: member })); }
            var lhs = node(Node { kind: MEMBER, text: member, a: target });
            while eat(".") {
                let next = take_name(); append(path, node(Node { kind: NAME, text: next }));
                lhs = node(Node { kind: MEMBER, text: next, a: lhs }); member = next;
            }
            let op = token();
            if !eq(op.value, "=") && !eq(op.value, "+=") && !eq(op.value, "-=") && !eq(op.value, "++") && !eq(op.value, "--") {
                fail("update fields require =, +=, -=, ++ or --", op.pos);
            }
            let expression = if eq(op.value, "++") || eq(op.value, "--") {
                node(Node { kind: BINARY, text: store(if eq(op.value, "++") { "+" } else { "-" }),
                    a: lhs,
                    b: node(Node { kind: NUM, text: store("1") }) })
            } else {
                let rhs = parse_expression();
                if eq(op.value, "=") { rhs } else {
                    node(Node { kind: BINARY, text: store(if eq(op.value, "+=") { "+" } else { "-" }),
                        a: lhs, b: rhs })
                }
            };
            append(body, node(Node { kind: UPDATE_FIELD, text: field, aux: member, a: expression, b: index, list: path }));
            take(";");
        }
        return node(Node { kind: UPDATE, text: target, aux: param, list: body });
    }
    if eq(name, "flush") {
        take("(");
        if eat("(") {
            fail("flush scopes use the Goose trailing block form: flush() { ... }");
        }
        take(")");
        if eat("{") {
            if collection_mode { fail("flush scopes are not supported in the client collection profile", position); }
            var body = List {};
            while !eat("}") { append_action(body, parse_action()); eat(";"); }
            return node(Node { kind: FLUSH_SCOPE, list: body });
        }
        return node(Node { kind: FLUSH });
    }
    if eq(name, "refresh") {
        take("("); let target = take_name(); take(")");
        return node(Node { kind: REFRESH, text: target });
    }
    if eat("(") {
        if eat(")") { return node(Node { kind: ACTION, text: name, a: -1, flag: true }); }
        let mark = position;
        var param = Text {};
        if peek().kind == 1 {
            let candidate = token().value;
            if eat("=>") { param = candidate; } else { position = mark; }
        }
        let expression = parse_expression(); take(")");
        return node(Node { kind: ACTION, text: name, aux: param, a: expression, flag: true });
    }
    let op = token();
    var expression: i64 = -1;
    if eq(op.value, "++") || eq(op.value, "--") {
        let lhs = node(Node { kind: STAGED, text: name });
        let rhs = node(Node { kind: NUM, text: store("1") });
        expression = node(Node { kind: BINARY, text: store(if eq(op.value, "++") { "+" } else { "-" }), a: lhs, b: rhs });
    } else if eq(op.value, "=") || eq(op.value, "+=") || eq(op.value, "-=") {
        expression = parse_expression();
        if !eq(op.value, "=") {
            let lhs = node(Node { kind: STAGED, text: name });
            expression = node(Node { kind: BINARY, text: store(if eq(op.value, "+=") { "+" } else { "-" }), a: lhs, b: expression });
        }
    } else { fail("event actions must assign a signal or call an explicitly declared setter", op.pos); }
    return node(Node { kind: ACTION, text: name, a: expression });
}
fn parse_handler(payload: bool = false) -> i64 {
    take("("); var parameter = Text {};
    if payload { parameter = take_name(); } else { take(")"); }
    if payload { take(")"); }
    take("=>");
    var actions = List {};
    if eat("{") { while !eat("}") { append_action(actions, parse_action()); eat(";"); } }
    else { append_action(actions, parse_action()); }
    return node(Node { kind: HANDLER, aux: parameter, list: actions });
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
    let tag_pos = position;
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
                take("{"); let expression = parse_expression(); take("}");
                append(children, node(Node { kind: INTERPOLATION, a: expression }));
            } else {
                let start = position;
                while position < source.len && source[position] != '<' && source[position] != '{' { position++; }
                let text = normalized_text(start, position);
                if text.len > 0 { append(children, node(Node { kind: TEXT, text: text })); }
            }
        }
        return node(Node { kind: FRAGMENT, text: tag, attrs: attrs, list: children, pos: tag_pos });
    }
    while !at(">") && !at("/") {
        let attr_pos = position;
        let name = attribute_name();
        var cursor = attrs.head;
        while cursor >= 0 {
            if same(nodes[edges[cursor].value].text, name) { error(cat(store("duplicate attribute "), name), position); }
            cursor = edges[cursor].next;
        }
        var value = node(Node { kind: BOOL, a: 1 });
        if eat("=") {
            if peek().kind == 3 { value = node(Node { kind: STRING, text: token().value }); }
            else {
                take("{");
                value = if eq(tag, "Loading") && eq(name, "fallback") && at("<") { parse_element(depth + 1) } else if eq(name, "onClick") || (eq(name, "onSubmit") && eq(tag, "form")) || (eq(name, "onChange") && (eq(tag, "input") || eq(tag, "select"))) || eq(name, "onInput") || eq(name, "onKeyDown") || eq(name, "onFocus") || eq(name, "onBlur") { parse_handler(eq(name, "onChange") || (!collection_mode && (eq(name, "onInput") || eq(name, "onKeyDown")))) } else { parse_expression() };
                take("}");
            }
        }
        append(attrs, node(Node { kind: ATTR, text: name, a: value, pos: attr_pos }));
    }
    var children = List {};
    if eat("/") { take(">"); return node(Node { kind: ELEMENT, text: tag, attrs: attrs, pos: tag_pos }); }
    take(">");
    loop {
        if position >= source.len { error(cat(store("unclosed element "), tag), position); }
        if position + 1 < source.len && source[position] == '<' && source[position + 1] == '/' {
            take("<"); take("/"); take_text(tag); take(">"); break;
        }
        if source[position] == '<' { append(children, parse_element(depth + 1)); }
        else if source[position] == '{' {
            take("{");
            if eq(tag, "For") {
                let param = take_name(); take("=>"); let tree = parse_element(depth + 1); take("}");
                append(children, node(Node { kind: ROW_BLOCK, text: param, a: tree }));
            } else {
                let expression = parse_expression(); take("}");
                append(children, node(Node { kind: INTERPOLATION, a: expression }));
            }
        } else {
            let start = position;
            while position < source.len && source[position] != '<' && source[position] != '{' { position++; }
            let text = normalized_text(start, position);
            if text.len > 0 { append(children, node(Node { kind: TEXT, text: text })); }
        }
    }
    return node(Node { kind: ELEMENT, text: tag, attrs: attrs, list: children, pos: tag_pos });
}
recursive fn record_leaf_count(typ: i32, depth: i32 = 0) -> i64 {
    if depth > 4 { fail("nested record depth exceeds the default-profile limit", position); }
    var total: i64 = 0; var p = records[typ - RECORD_BASE].fields.head;
    while p >= 0 {
        let field = nodes[edges[p].value];
        if field.a >= RECORD_BASE && field.a < LIST_BASE { total += record_leaf_count(field.a as i32, depth + 1); }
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
fn parse_record() {
    let name = take_name();
    if record_index(name) >= 0 { fail("duplicate record type", position); }
    var fields = List {}; var has_nested = false; take("{");
    while !eat("}") {
        let field = take_name(); take(":"); let typ = take_name(); let nested = record_index(typ);
        if !eq(typ, "i64") && !eq(typ, "bool") && !eq(typ, "string") && nested < 0 { fail("record fields require i64, bool, string or a previously declared record", position); }
        if nested >= 0 && (async_mode || async_view_mode || actions_mode || collection_mode) { fail("nested records are supported only in the default synchronous profile"); }
        if nested >= 0 { has_nested = true; }
        var p = fields.head;
        while p >= 0 { if same(nodes[edges[p].value].text, field) { fail("duplicate record field", position); } p = edges[p].next; }
        append(fields, node(Node { kind: NAME, text: field, a: if nested >= 0 { RECORD_BASE + nested } else if eq(typ, "bool") { BOOL_TYPE } else if eq(typ, "string") { STRING_TYPE } else { INT_TYPE } }));
        if eat("}") { break; } take(",");
    }
    if fields.count == 0 { fail("records must have at least one field", position); }
    if records.len >= 128 { fail("record type limit exceeded", position); }
    if (async_mode || async_view_mode) && fields.count > 8 { fail("async records support at most eight scalar fields", position); }
    let record_type = records.len; records.push(RecordType { name: name, fields: fields });
    if has_nested { record_leaf_count(RECORD_BASE + record_type as i32); }
    eat(";");
}
fn parse_import_declaration() {
    if !at(".") {
        let alias = take_name();
        if !eat("from") { fail("GSX imports require Goose form: import name from \"path\";"); }
        let imported = token();
        if imported.kind != 3 { fail("Goose module imports require a quoted path", imported.pos); }
        take(";");
        module_imports.push(ModuleImport { path: imported.value, owner: parse_file, alias: alias, ordinary: true });
        return;
    }
    eat(".");
    var path: u8[>..] = [];
    let first = take_name(); path.append(view(first));
    while eat(".") { path.push('/'); let segment = take_name(); path.append(view(segment)); }
    path.append(".gsx");
    take(";");
    module_imports.push(ModuleImport { path: store(path), owner: parse_file, alias: Text {}, ordinary: false });
}
fn parse() {
    parse_file = store(filename); parse_source = store(source);
    while !at("<eof>") {
        if eat("import") { parse_import_declaration(); continue; }
        if eat("struct") { parse_record(); continue; }
        take("fn"); let name_gap = space_width(position); let name_pos = position + name_gap; let name = take_name(); var props = List {}; var callback_props = List {};
        if eat("<") {
            if !at(">") {
                loop {
                    let callback_name = take_name(); take(":"); take("fn"); take("(");
                    var callback_type_id = RESET_TYPE;
                    if !eat(")") {
                        let callback_type = callback_type_name();
                        let callback_record = record_index(callback_type);
                        let imported_callback = imported_enum_type(callback_type);
                        if !eq(callback_type, "i64") && !eq(callback_type, "bool") && !eq(callback_type, "string") && callback_record < 0 && imported_callback < 0 { fail("component callbacks require fn(), fn(i64), fn(bool), fn(string), fn(Enum) or fn(Record)", position); }
                        callback_type_id = if callback_record >= 0 { RECORD_BASE + callback_record } else if imported_callback >= 0 { imported_callback } else if eq(callback_type, "bool") { BOOL_TYPE } else if eq(callback_type, "string") { STRING_TYPE } else { INT_TYPE };
                        take(")");
                    }
                    var duplicate = callback_props.head; while duplicate >= 0 { if same(nodes[edges[duplicate].value].text, callback_name) { error(cat(store("duplicate callback prop "), callback_name)); } duplicate = edges[duplicate].next; }
                    duplicate = props.head; while duplicate >= 0 { if same(nodes[edges[duplicate].value].text, callback_name) { error(cat(store("callback prop duplicates value prop "), callback_name)); } duplicate = edges[duplicate].next; }
                    append(callback_props, node(Node { kind: NAME, text: callback_name, a: CALLBACK_TYPE, b: callback_type_id }));
                    if eat(">") { break; } take(",");
                }
            } else { take(">"); }
        }
        take("(");
        if eq(name, "Title") || eq(name, "Meta") { fail("Title and Meta are reserved document-head components", position); }
        if eq(name, "For") { fail("For is reserved for keyed collection rendering", position); }
        if !eat(")") {
            loop {
                let prop = take_name(); take(":"); var annotation = take_name();
                if eat(":") { take(":"); annotation = cat(annotation, store("::"), take_name()); }
                let record = record_index(annotation);
                let imported_record = imported_record_type(annotation);
                let imported_enum = imported_enum_type(annotation);
                let children = eq(annotation, "Children");
                if children && collection_mode { fail("Children slots are not supported in the experimental collection profile", position); }
                if children { var previous = props.head; while previous >= 0 { if nodes[edges[previous].value].a == CHILDREN_TYPE { fail("a component supports one Children parameter", position); } previous = edges[previous].next; } }
                let failure_info = async_view_mode && eq(annotation, "FailureInfo");
                let reset = async_view_mode && eq(annotation, "fn");
                if reset { take("("); take(")"); }
                if !eq(annotation, "i64") && !eq(annotation, "bool") && !eq(annotation, "string") && record < 0 && imported_record < 0 && imported_enum < 0 && !children && !failure_info && !reset { fail("component parameters require i64, bool, string, Children, FailureInfo or a declared scalar record", position); }
                var p = props.head;
                while p >= 0 { if same(nodes[edges[p].value].text, prop) { error(cat(store("duplicate prop "), prop)); } p = edges[p].next; }
                append(props, node(Node { kind: NAME, text: prop, a: if children { CHILDREN_TYPE } else if reset { RESET_TYPE } else if failure_info { FAILURE_INFO_TYPE } else if record >= 0 { RECORD_BASE + record } else if imported_record >= 0 { imported_record } else if imported_enum >= 0 { imported_enum } else if eq(annotation, "bool") { BOOL_TYPE } else if eq(annotation, "string") { STRING_TYPE } else { INT_TYPE } }));
                if eat(")") { break; } take(",");
            }
        }
        if eat("->") {
            take("i64"); take("{"); take("return"); let expression = parse_expression(); take(";"); take("}");
            if props.count != 1 { fail("key functions require exactly one record parameter", position); }
            let param = nodes[edges[props.head].value];
            if param.a < RECORD_BASE { fail("key functions require a scalar record parameter", position); }
            for k in key_functions { if same(k.name, name) { fail("duplicate key function", position); } }
            key_functions.push(KeyFunction { name: name, param: param.text, record: param.a as i32, expression: expression }); continue;
        }
        take("{"); var decls = List {}; var callbacks = List {};
        while at("let") || at("signal") || at("effect") || at("fn") {
            if at("fn") {
                take("fn"); let callback_name = take_name(); take("("); var callback_param = Text {}; var callback_type_id = RESET_TYPE;
                if !eat(")") {
                    callback_param = take_name(); take(":");
                    let callback_type = callback_type_name(); let callback_record = record_index(callback_type); if !eq(callback_type, "i64") && !eq(callback_type, "bool") && !eq(callback_type, "string") && callback_record < 0 && imported_enum_type(callback_type) < 0 { fail("component callbacks currently require fn() or an i64, bool, string or declared record parameter", position); }
                    let imported_callback = imported_enum_type(callback_type);
                    callback_type_id = if callback_record >= 0 { RECORD_BASE + callback_record } else if imported_callback >= 0 { imported_callback } else if eq(callback_type, "bool") { BOOL_TYPE } else if eq(callback_type, "string") { STRING_TYPE } else { INT_TYPE };
                    take(")");
                }
                take("{"); var body = List {};
                if eat("}") { fail("component callback must contain an action", position); }
                while !eat("}") { append_action(body, parse_action()); eat(";"); }
                var duplicate = callbacks.head; while duplicate >= 0 { if same(nodes[edges[duplicate].value].text, callback_name) { error(cat(store("duplicate local callback "), callback_name)); } duplicate = edges[duplicate].next; }
                let callback = node(Node { kind: NAME, text: callback_name, aux: callback_param, b: callback_type_id, list: body }); append(callbacks, callback);
                let callback_decl = declarations.len; declarations.push(Decl { kind: CALLBACK, name: callback_name, setter: callback_param, param_type: callback_type_id, expression: -1, body: body }); append(decls, callback_decl);
                continue;
            }
            let keyword = token().value; var decl_name = Text {}; var setter = Text {}; var expression: i64 = -1; var kind = SIGNAL;
            if eq(keyword, "effect") {
                take("("); let trigger = parse_expression(); take(")"); take("{");
                let param = take_name(); take("=>"); var body = List {};
                while !eat("}") {
                    if eat("let") {
                        effects_mode = true;
                        let local = take_name(); take("="); let expression = parse_expression(); take(";");
                        if nodes[expression].kind != CALL { fail("effect locals must be initialized by a helper call", position); }
                        append(body, node(Node { kind: EFFECT_LET, text: local, a: expression }));
                    } else if eat("cleanup") {
                        effects_mode = true;
                        take("("); let captured = take_name(); take(")"); take("{");
                        let cleanup_param = take_name(); take("=>");
                        let call = take_name(); take("("); var args = List {};
                        if !eat(")") { loop { append(args, parse_expression()); if eat(")") { break; } take(","); } }
                        take(";"); take("}");
                        if args.count != 1 || nodes[edges[args.head].value].kind != NAME || !same(nodes[edges[args.head].value].text, cleanup_param) {
                            fail("cleanup blocks must contain one helper call using their handle parameter", position);
                        }
                        append(body, node(Node { kind: EFFECT_CLEANUP, text: captured, aux: call, list: args }));
                    } else {
                        if at("return") { fail("returned cleanup blocks are not supported; use cleanup(handle) { ... }", position); }
                        let call = take_name();
                        if at("=") || at("+=") || at("-=") || at("++") || at("--") { fail("effect bodies cannot assign signals; use an event handler for state writes", position); }
                        take("("); var args = List {};
                        if !eat(")") { loop { append(args, parse_expression()); if eat(")") { break; } take(","); } }
                        take(";"); if !eq(call, "print") { effects_mode = true; } append(body, node(Node { kind: if eq(call, "print") { PRINT } else { CALL }, text: call, list: args }));
                    }
                }
                eat(";"); let id = declarations.len;
                declarations.push(Decl { kind: EFFECT, name: param, expression: trigger, body: body }); append(decls, id);
                continue;
            }
            if eq(keyword, "signal") {
                kind = INFERRED;
                decl_name = take_name(); var annotation = Text {};
                if eat(":") {
                    annotation = take_name();
                    if collection_mode && record_index(annotation) >= 0 {
                        take("["); take(">"); take("."); take("."); take("]"); annotation = cat(annotation, store("[>..]"));
                    } else if record_index(annotation) >= 0 { annotation = type_name(RECORD_BASE + record_index(annotation));
                    } else if !eq(annotation, "i64") && !eq(annotation, "bool") && !(async_view_mode && eq(annotation, "string")) { fail("signal type must be i64 or bool (or a typed client collection)", position); }
                }
                take("="); expression = parse_expression();
                if annotation.len > 0 { expression = node(Node { kind: TYPED, text: annotation, a: expression }); }
            } else if eat("[") {
                decl_name = take_name(); take(","); setter = take_name(); take("]"); take("="); take("createSignal"); take("(");
                expression = parse_expression(); take(")");
            } else {
                decl_name = take_name(); take("=");
                if eat("createMemo") {
                    take("("); take("("); take(")"); take("=>"); expression = parse_expression(); take(")"); kind = MEMO;
                } else { expression = parse_expression(); kind = CONSTANT; }
            }
            take(";"); let id = declarations.len;
            declarations.push(Decl { kind: kind, name: decl_name, setter: setter, expression: expression }); append(decls, id);
        }
        take("return"); let parenthesized = eat("("); let tree = parse_element(); if parenthesized { take(")"); } take(";"); take("}");
        if component_index(name) >= 0 { error(cat(store("duplicate component "), name)); }
        var callback_cursor = callback_props.head; while callback_cursor >= 0 { append(props, edges[callback_cursor].value); callback_cursor = edges[callback_cursor].next; }
        if collection_mode && callback_props.count > 0 { fail("typed component callbacks are not supported in the client collection profile", position); }
        if async_view_mode && callback_props.count > 0 { fail("typed component callbacks are not supported in the async-view profile", position); }
        components.push(Component { name: name, props: props, declarations: decls, callbacks: callbacks, tree: tree, origin_file: parse_file, name_pos: name_pos });
    }
}
