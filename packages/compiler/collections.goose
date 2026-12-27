// Experimental client-only collection emitter. Uses the same GSX AST/parser;
// row templates are emitted once, independent of collection capacity/count.
namespace gs;
import std;
import common;
import lower;

struct CollectionEvent { handler: i64, env: Env, row: bool, node: i64 = -1 }
struct CollectionBinding { expression: i64, env: Env, row: bool, node: i64, attribute: Text, path: Text, tag: Text }
var collection_events:   CollectionEvent[>..]   = [];
var collection_bindings: CollectionBinding[>..] = [];
var collection_node:     i64                    = 0;
var collection_for:      i64                    = -1;
var collection_decl:     i64                    = -1;
var collection_record:   i32                    = -1;
var collection_key:      Text                   = Text {};
var collection_row:      i64                    = -1;
var collection_env = Env {};
var collection_sources:    List = List {};
var collection_input_node: i64  = -1;
var collection_input_slot: i64  = -1;

recursive fn collection_expr(id: i64, env: const Env&, previous: bool = false) -> Text {
    let n = nodes[id];
    if n.kind == NUM { return n.text; }
    if n.kind == BOOL { return store(if n.a == 1 { "true" } else { "false" }); }
    if n.kind == STRING { return quoted(n.text); }
    if n.kind == TYPED || n.kind == UNTRACK { return collection_expr(n.a, env, previous); }
    if n.kind == NAME || n.kind == READ || n.kind == STAGED {
        let index = lookup(env, n.text);
        if index < 0 { error(cat(store("unknown collection binding "), n.text)); }
        let binding = env.entries[index];
        if binding.field == collection_decl && binding.kind == SIGNAL { fail("render collection.len or scalar item fields; whole-collection expressions are not supported in this profile"); }
        if binding.kind == PROP { return cat(store(if previous { "old_row" } else { "row" }), binding.value.code); }
        if previous { return cat(store("previous_"), n.text); }
        if n.kind == STAGED { return cat(store("(if pending_"), n.text, store(" { next_"), n.text, store(" } else { "), n.text, store(" })")); }
        return binding.value.code;
    }
    if n.kind == MEMBER {
        if eq(n.text, "len") && nodes[n.a].kind == NAME {
            let binding = lookup(env, nodes[n.a].text);
            if binding >= 0 && env.entries[binding].kind == SIGNAL && env.entries[binding].field == collection_decl {
                return if previous { store("previous_item_count") } else { store("collection_buffer(committed_buffer).len") };
            }
        }
        return cat(collection_expr(n.a, env, previous), store("."), n.text);
    }
    if n.kind == INDEX { return cat(collection_expr(n.a, env, previous), store("["), collection_expr(n.b, env, previous), store("]")); }
    if n.kind == UNARY { return cat(store("("), n.text, collection_expr(n.a, env, previous), store(")")); }
    if n.kind == BINARY { return cat(store("("), collection_expr(n.a, env, previous), store(" "), n.text, store(" "), collection_expr(n.b, env, previous), store(")")); }
    if n.kind == CONDITIONAL { return cat(store("(if "), collection_expr(n.a, env, previous), store(" { "), collection_expr(n.b, env, previous), store(" } else { "), collection_expr(n.c, env, previous), store(" })")); }
    if n.kind == CALL {
        if eq(n.text, "inputValue") && n.list.count == 0 { return store("inputValue()"); }
        if eq(n.text, "inputValue") && n.list.count == 1 && nodes[edges[n.list.head].value].kind == STRING { return cat(store("inputValue("), quoted(nodes[edges[n.list.head].value].text), store(")")); }
        var code = cat(n.text, store("(")); var p = n.list.head;
        while p >= 0 { code = cat(code, collection_expr(edges[p].value, env, previous)); p = edges[p].next; if p >= 0 { code = cat(code, store(", ")); } }
        return cat(code, store(")"));
    }
    fail("unsupported expression in client collection profile"); return Text {};
}
fn collection_literal(out: u8[>..]&, value: Text) { format(out, "    out.append(", view(quoted(value)), ");\n"); }
fn collection_any(a: Text, b: Text) -> Text {
    if eq(a, "true") || eq(b, "true") { return store("true"); }
    if eq(a, "false") { return b; } if eq(b, "false") || same(a, b) { return a; }
    return cat(store("("), a, store(" || "), b, store(")"));
}
// Conservative dependency union, including both conditional branches. Opaque
// helper calls keep the old full-scan behavior; no purity/global-read assumption.
recursive fn collection_delta(id: i64, env: const Env&, row_fields: bool) -> Text {
    let n = nodes[id];
    if n.kind == NUM || n.kind == BOOL || n.kind == STRING { return store("false"); }
    if n.kind == TYPED || n.kind == UNTRACK || n.kind == UNARY { return collection_delta(n.a, env, row_fields); }
    if n.kind == NAME || n.kind == READ || n.kind == STAGED {
        let at = lookup(env, n.text);
        if at < 0 { return store("true"); }
        if env.entries[at].kind == PROP && !row_fields { return store("false"); }
        return cat(store("("), collection_expr(id, env), store(" != "), collection_expr(id, env, true), store(")"));
    }
    if n.kind == MEMBER {
        if nodes[n.a].kind == NAME {
            let at = lookup(env, nodes[n.a].text);
            if at >= 0 && env.entries[at].kind == PROP {
                if !row_fields { return store("false"); }
                return cat(store("("), collection_expr(id, env), store(" != "), collection_expr(id, env, true), store(")"));
            }
            if at >= 0 && env.entries[at].field == collection_decl {
                return store("(previous_item_count != item_count)");
            }
        }
        return collection_delta(n.a, env, row_fields);
    }
    if n.kind == BINARY { return collection_any(collection_delta(n.a, env, row_fields), collection_delta(n.b, env, row_fields)); }
    if n.kind == CONDITIONAL { return collection_any(collection_delta(n.a, env, row_fields), collection_any(collection_delta(n.b, env, row_fields), collection_delta(n.c, env, row_fields))); }
    return store("true");
}
fn collection_constant(id: i64) -> bool { let k = nodes[id].kind; return k == NUM || k == BOOL || k == STRING; }
// Narrow only equality-to-key expressions whose other outputs are constants.
// Other expressions retain the general dependency scan, including helper calls.
fn collection_key_source(binding: const CollectionBinding&) -> Text {
    let n = nodes[binding.expression]; var test = binding.expression;
    if n.kind == CONDITIONAL {
        if !collection_constant(n.b) || !collection_constant(n.c) { return Text {}; }
        test = n.a;
    }
    let comparison = nodes[test];
    if comparison.kind != BINARY || (!eq(comparison.text, "==") && !eq(comparison.text, "!=")) { return Text {}; }
    for side in 2 {
        let key = nodes[if side == 0 { comparison.a } else { comparison.b }];
        let source = nodes[if side == 0 { comparison.b } else { comparison.a }];
        if key.kind != MEMBER || !same(key.text, collection_key) || nodes[key.a].kind != NAME || source.kind != NAME { continue; }
        let prop = lookup(binding.env, nodes[key.a].text); let scalar = lookup(binding.env, source.text);
        if prop < 0 || scalar < 0 || binding.env.entries[prop].kind != PROP || binding.env.entries[scalar].kind != SIGNAL || binding.env.entries[scalar].field == collection_decl { continue; }
        let expression = nodes[declarations[binding.env.entries[scalar].field].expression];
        if expression.kind == NUM || (expression.kind == TYPED && eq(expression.text, "i64")) { return source.text; }
    }
    return Text {};
}
fn collection_update(out: u8[>..]&, binding: const CollectionBinding&, index: i64) {
    let next = collection_expr(binding.expression, binding.env); let previous = collection_expr(binding.expression, binding.env, true);
    format(out, "            if ", view(collection_delta(binding.expression, binding.env, true)), " {\n            if ", view(next), " != ", view(previous), " {\n                out.clear(); gx_collection::raw_value(out,", view(next), ");\n");
    format(out, "                gx_collection::host_collection_binding(slot as i32,", index, " as i32,out); if disposed { return; }\n");
    out.append("            }\n            }\n");
}
recursive fn collection_markup(out: u8[>..]&, id: i64, env: const Env&, row: bool, depth: i64 = 0, row_root: bool = true, path: Text = Text {}) {
    if depth > 32 { fail("collection component expansion exceeds 32 levels"); }
    let n = nodes[id];
    if n.kind == FRAGMENT { fail("fragments are not supported in the experimental client collection profile"); }
    if n.kind == TEXT { collection_literal(out, html_escape(n.text)); return; }
    if n.kind == INTERPOLATION { if row { return; } format(out, "    gx_collection::append_value(out, ", view(collection_expr(n.a, env)), ");\n"); return; }
    if eq(n.text, "For") {
        if row || collection_for >= 0 { fail("client collection profile currently supports one non-nested For"); }
        collection_for = id;
        var each: i64 = -1; var key = Text {}; var p = n.attrs.head;
        while p >= 0 {
            let attr = nodes[edges[p].value];
            if eq(attr.text, "each") && nodes[attr.a].kind == NAME { each = lookup(env, nodes[attr.a].text); }
            else if eq(attr.text, "keyed") && nodes[attr.a].kind == NAME { key = nodes[attr.a].text; }
            else { fail("For requires a named source and key function"); }
            p = edges[p].next;
        }
        if each < 0 || env.entries[each].field != collection_decl || n.list.count != 1 { fail("For must consume the declared collection and one child block"); }
        for k in key_functions {
            if !same(k.name, key) { continue; }
            let expr = nodes[k.expression];
            if k.record != RECORD_BASE + collection_record || expr.kind != MEMBER || nodes[expr.a].kind != NAME || !same(nodes[expr.a].text, k.param) { fail("key function must return one integer field of its input record"); }
            if nodes[record_member(k.record, expr.text)].a != INT_TYPE { fail("collection key must be i64"); }
            collection_key = expr.text;
        }
        if collection_key.len == 0 { fail("For requires a declared integer key function"); }
        let child_block = nodes[edges[n.list.head].value];
        if child_block.kind != ROW_BLOCK { fail("For requires an item child block"); }
        collection_row = child_block.a; collection_env = env;
        if lookup(collection_env, child_block.text) >= 0 { fail("For item shadows an existing binding"); }
        bind(collection_env, Binding { name: child_block.text, kind: PROP, value: Value { code: Text {}, typ: RECORD_BASE + collection_record } });
        collection_literal(out, store("<template data-gx-end></template>")); return;
    }
    let component = component_index(n.text);
    if component >= 0 {
        let child = components[component];
        if child.declarations.count > 0 || n.list.count > 0 { fail("client collection child components currently require explicit props and no local state"); }
        var child_env = Env {}; var p = n.attrs.head;
        if n.attrs.count != child.props.count { fail("component prop count mismatch"); }
        while p >= 0 {
            let attr = nodes[edges[p].value]; let value = nodes[attr.a];
            if value.kind != NAME || lookup(env, value.text) < 0 { fail("collection component props currently forward the item binding"); }
            let original = env.entries[lookup(env, value.text)];
            if original.kind != PROP { fail("collection component props currently forward the item binding"); }
            var found = false; var q = child.props.head;
            while q >= 0 { let prop = nodes[edges[q].value]; if same(prop.text, attr.text) { if prop.a != original.value.typ { fail("collection component prop type mismatch"); } found = true; } q = edges[q].next; }
            if !found || lookup(child_env, attr.text) >= 0 { fail("unknown or shadowed component prop"); }
            bind(child_env, Binding { name: attr.text, kind: PROP, value: original.value }); p = edges[p].next;
        }
        collection_markup(out, child.tree, child_env, row, depth + 1, row_root, path); return;
    }
    if eq(n.text, "form") || eq(n.text, "select") || eq(n.text, "option") || radio_element(n) { fail("forms currently require the static default profile"); }
    if !allowed_tag(n.text) { error(cat(store("unsupported collection intrinsic "), n.text)); }
    let node_id = collection_node; collection_node++;
    if row { collection_literal(out, cat(store("<"), n.text)); }
    else { collection_literal(out, cat(store("<"), n.text, store(" data-gx-node=\""), number(node_id), store("\""))); }
    // A direct text binding keeps the required DOM (no wrapper spans in tables).
    var child = n.list.head; var dynamic: i64 = -1;
    while child >= 0 { let value = nodes[edges[child].value]; if value.kind == INTERPOLATION { dynamic = value.a; } child = edges[child].next; }
    if dynamic >= 0 {
        if n.list.count != 1 { fail("client collection text bindings currently require one expression as their element's content"); }
        collection_bindings.push(CollectionBinding { expression: dynamic, env: env, row: row, node: node_id, attribute: Text {}, path: path, tag: n.text });
    }
    var p = n.attrs.head;
    while p >= 0 {
        let attr = nodes[edges[p].value]; let value = nodes[attr.a];
        if eq(attr.text, "onClick") || eq(attr.text, "onInput") {
            let event = collection_events.len; collection_events.push(CollectionEvent { handler: attr.a, env: env, row: row, node: node_id });
            collection_literal(out, cat(store(if eq(attr.text, "onInput") { " data-gx-input=\"" } else { " data-gx-click=\"" }), number(event), store("\"")));
        } else {
            if !allowed_attr(attr.text) { error(cat(store("unsupported attribute "), attr.text)); }
            if eq(attr.text, "href") && (value.kind != STRING || !safe_href(value.text)) { fail("href requires a safe static URL"); }
            if eq(attr.text, "disabled") {
                if value.kind == STRING { fail("disabled requires a boolean expression"); }
                if !row { format(out, "    if ", view(collection_expr(attr.a, env)), " { out.append(\" disabled\"); }\n"); }
                collection_bindings.push(CollectionBinding { expression: attr.a, env: env, row: row, node: node_id, attribute: attr.text, path: path, tag: n.text });
                p = edges[p].next; continue;
            }
            collection_literal(out, cat(store(" "), attr.text, store("=\"")));
            if value.kind == STRING { collection_literal(out, html_escape(value.text, true)); }
            else {
                if !row { format(out, "    gx_collection::append_value(out, ", view(collection_expr(attr.a, env)), ");\n"); }
                collection_bindings.push(CollectionBinding { expression: attr.a, env: env, row: row, node: node_id, attribute: attr.text, path: path, tag: n.text });
            }
            collection_literal(out, store("\""));
        }
        p = edges[p].next;
    }
    collection_literal(out, store(">"));
    p = n.list.head; var element_index: i64 = 0;
    while p >= 0 {
        let child_id = edges[p].value;
        let child_path = cat(path, if path.len > 0 { store("/") } else { Text {} }, number(element_index));
        collection_markup(out, child_id, env, row, depth + 1, false, child_path);
        if nodes[child_id].kind == ELEMENT { element_index++; }
        p = edges[p].next;
    }
    if !eq(n.text, "input") { collection_literal(out, cat(store("</"), n.text, store(">"))); }
}

fn emit_collections(root: Text, support: Text) -> Text {
    let index = component_index(root);
    if index < 0 || components[index].props.count > 0 { fail("client collection root must be a parameterless component"); }
    let component = components[index];
    var env = Env {}; var globals = Text {}; var p = component.declarations.head;
    while p >= 0 {
        let id = edges[p].value; let decl = declarations[id];
        if decl.kind == EFFECT { p = edges[p].next; continue; }
        if decl.kind != INFERRED { fail("client collection root currently supports source signal declarations only"); }
        let expression = nodes[decl.expression];
        var scalar_typ: i32 = INT_TYPE;
        if expression.kind == TYPED && !eq(expression.text, "i64") && !eq(expression.text, "bool") {
            if collection_decl >= 0 { fail("one client collection source is currently supported"); }
            let annotation = view(expression.text); collection_record = record_index(store(annotation[..annotation.len - 5]));
            if collection_record < 0 || (nodes[expression.a].kind != ARRAY && nodes[expression.a].kind != CALL) || (nodes[expression.a].kind == ARRAY && nodes[expression.a].list.count != 0) { fail("client collection source must start with an empty typed array or a synchronous loader call"); }
            collection_decl = id; scalar_typ = LIST_BASE + collection_record;
        } else {
            let value = if expression.kind == TYPED { nodes[expression.a] } else { expression };
            if value.kind != NUM && value.kind != BOOL { fail("client collection scalar sources must have literal integer/bool seeds; derived values are not implemented in this profile"); }
            scalar_typ = if value.kind == BOOL { BOOL_TYPE } else { INT_TYPE };
            append(collection_sources, id);
        }
        bind(env, Binding { name: decl.name, kind: SIGNAL, field: id, value: Value { code: decl.name, typ: scalar_typ } }); p = edges[p].next;
    }
    if collection_decl < 0 { fail("client collection profile requires signal items: Record[>..] = []"); }
    let items = declarations[collection_decl].name; let record = records[collection_record].name;
    var header: u8[>..] = [];
    header.append("// Generated by the Goose GSX compiler (experimental client collections).\nimport std;\nimport collections_runtime;\nextern fn host_input_value(slot:i64,node:i64,out:u8[:]) -> i64;\nextern fn host_input_value_id(id: const u8[:],out:u8[:]) -> i64;\nvar collection_input_slot:i64=-1; var collection_input_node:i64=-1;\nfn input_text(slot:i64,node:i64) -> gx_collection::String { var bytes:u8[256]=[0;256]; let len=host_input_value(slot,node,bytes); if len<0 || len>bytes.len { return gx_collection::String{}; } return gx_collection::text(bytes[..len]); }\nfn input_text_id(id: const u8[:]) -> gx_collection::String { var bytes:u8[256]=[0;256]; let len=host_input_value_id(id,bytes); if len<0 || len>bytes.len { return gx_collection::String{}; } return gx_collection::text(bytes[..len]); }\nfn inputValue() -> gx_collection::String { return input_text(collection_input_slot,collection_input_node); }\nfn inputValue(id: const u8[:]) -> gx_collection::String { return input_text_id(id); }\n");
    for r in records {
        format(header, "struct ", view(r.name), " {\n"); var q = r.fields.head;
        while q >= 0 { let f = nodes[edges[q].value]; format(header, "    ", view(f.text), ": ", if f.a == STRING_TYPE { "gx_collection::String = gx_collection::String {}" } else if f.a == BOOL_TYPE { "bool = false" } else { "i64 = 0" }, ",\n"); q = edges[q].next; }
        header.append("}\n");
    }
    format(header, "var collection_buffer_0: ", view(record), "[>..] = [];\nvar collection_buffer_1: ", view(record), "[>..] = [];\nvar collection_buffer_2: ", view(record), "[>..] = [];\nvar committed_buffer: i64 = 0;\nvar staged_buffer: i64 = 1;\nvar scratch_buffer: i64 = 2;\nfn collection_buffer(id: i64) -> ", view(record), "[>..]& {\n    if id==0 { return collection_buffer_0; } if id==1 { return collection_buffer_1; } return collection_buffer_2;\n}\nvar cells: ", view(record), "[>..] = [];\nvar plan = gx_collection::Plan {};\nvar pending_items = false;\nvar diagnostic_code: i32 = 0;\nvar disposed = false;\n");
    let seed = nodes[declarations[collection_decl].expression];
    let seed_expr = if seed.kind == TYPED { seed.a } else { declarations[collection_decl].expression };
    if nodes[seed_expr].kind == CALL {
        format(header, "fn load_initial_collection() {\n    var seed: ", view(record), "[>..] = ", view(collection_expr(seed_expr, env)), ";\n    if !valid_items(seed) { diagnostic_code = 1; return; }\n    for &row in seed { collection_buffer(staged_buffer).push(row); }\n}\n");
    }
    p = collection_sources.head;
    while p >= 0 { let decl = declarations[edges[p].value]; let expr = if nodes[decl.expression].kind == TYPED { nodes[decl.expression].a } else { decl.expression };
        format(header, "var ", view(decl.name), " = ", view(collection_expr(expr, env)), ";\nvar next_", view(decl.name), " = ", view(decl.name), ";\nvar pending_", view(decl.name), " = false;\n"); p = edges[p].next;
    }
    header.append(view(support)); header.push('\n');
    var collection_effect: Text = Text {};
    p = component.declarations.head;
    while p >= 0 {
        let decl = declarations[edges[p].value];
        if decl.kind == EFFECT {
            if collection_effect.len > 0 { fail("client collection profile supports one synchronous collection effect"); }
            if nodes[decl.expression].kind != NAME || !same(nodes[decl.expression].text, items) || decl.body.count != 1 { fail("collection effects must track the collection and contain one synchronous helper call"); }
            let call = nodes[edges[decl.body.head].value];
            if call.kind != CALL || call.list.count != 1 || nodes[edges[call.list.head].value].kind != NAME || !same(nodes[edges[call.list.head].value].text, decl.name) { fail("collection effect helper must receive its value parameter"); }
            collection_effect = call.text;
            format(header, "fn run_collection_effect() { ", view(collection_effect), "(collection_buffer(committed_buffer)); }\n");
        }
        p = edges[p].next;
    }
    // Derive semantic row equality from the declared schema. Fixed strings
    // compare their live bytes; fixed-record equality also walks unused slack.
    format(header, "var dirty_positions: i64[>..] = [];\n");
    if collection_effect.len > 0 { header.append("var collection_effect_initialized = false;\n"); }
    format(header, "fn same_row(a: const ", view(record), "&, b: const ", view(record), "&) -> bool {\n");
    var field = records[collection_record].fields.head;
    while field >= 0 {
        let member = nodes[edges[field].value];
        if member.a == STRING_TYPE { format(header, "    if !gx_collection::same_text(a.", view(member.text), ",b.", view(member.text), ") { return false; }\n"); }
        else { format(header, "    if a.", view(member.text), " != b.", view(member.text), " { return false; }\n"); }
        field = edges[field].next;
    }
    header.append("    return true;\n}\n");
    var html: u8[>..] = []; html.append("fn root_html(out: u8[>..]&) {\n"); collection_markup(html, component.tree, env, false); html.append("}\n");
    if collection_for < 0 { fail("client collection profile requires one For"); }
    html.append("fn row_template(out: u8[>..]&) {\n");
    collection_markup(html, collection_row, collection_env, true); html.append("}\n");
    header.append(html);
    var descriptors: u8[>..] = []; descriptors.push('['); var first_binding = true;
    format(header, "fn row_values(out: u8[>..]&, row: const ", view(record), "&, slot: i64, generation: i64) {\n    gx_collection::packet_number(out,slot,4); gx_collection::packet_number(out,generation,8);\n");
    for binding in collection_bindings {
        if !first_binding { descriptors.push(','); } first_binding = false;
        format(descriptors, "[", binding.node, ",", view(quoted(binding.path)), ",", view(quoted(binding.attribute)), ",", view(quoted(binding.tag)), ",", binding.row, "]");
        if !binding.row { continue; }
        format(header, "    gx_collection::packet_value(out,", view(collection_expr(binding.expression, binding.env)), ");\n");
    }
    descriptors.push(']'); header.append("}\n");
    format(header, "fn valid_items(xs: const ", view(record), "[:]) -> bool { var keys: i64[>..] = []; for &item in xs { keys.push(item.", view(collection_key), "); } return gx_collection::valid_keys(plan,keys); }\n");
    format(header, "export fn event(id: i32, slot: i32, generation: i64) {\n    if disposed { return; }\n    var row = ", view(record), " {};\n    if slot >= 0 { if slot >= plan.slots.len || !plan.slots[slot].active || plan.slots[slot].generation != generation { return; } row = cells[slot]; }\n");
    for event, i in collection_events {
        format(header, "    if id == ", i, " && ", if event.row { "slot >= 0" } else { "slot < 0" }, " {\n        collection_input_slot = slot; collection_input_node = ", event.node, ";\n");
        var q = nodes[event.handler].list.head;
        while q >= 0 {
            let action = nodes[edges[q].value];
            if action.kind == UPDATE {
                if !same(action.text, items) { fail("update target must be the owner collection"); }
                format(header, "        {\n            var ", view(action.aux), " .= collection_buffer(scratch_buffer);\n            ", view(action.aux), ".clear();\n            if pending_items { ", view(action.aux), ".append(collection_buffer(staged_buffer)); } else { ", view(action.aux), ".append(collection_buffer(committed_buffer)); }\n");
                // Capture a read-only committed view after scratch reset. The
                // view ends with this block, before a later draft can reset it.
                if !same(action.aux, items) { format(header, "            let ", view(items), ": const ", view(record), "[:] = collection_buffer(committed_buffer)[..];\n"); }
                // Bind the source-level row parameter in the synchronous draft block.
                for binding in event.env.entries[..event.env.count] { if binding.kind == PROP { format(header, "            let ", view(binding.name), " = row;\n"); } }
                format(header, view(nodes[action.a].text), "\n            if valid_items(", view(action.aux), ") { let prior_buffer = staged_buffer; staged_buffer = scratch_buffer; scratch_buffer = prior_buffer; pending_items = true; diagnostic_code = 0; } else { diagnostic_code = 1; gx_collection::host_schedule_flush(); return; }\n        }\n");
            } else if action.kind == FLUSH { header.append("        flush();\n        if disposed { return; }\n        if slot >= 0 { if !plan.slots[slot].active || plan.slots[slot].generation != generation { return; } row = cells[slot]; }\n"); }
            else if action.kind == ACTION && !action.flag && action.a >= 0 && nodes[action.a].kind == FLUSH_SCOPE {
                let scope = nodes[action.a]; let target = lookup(event.env, action.text);
                if target < 0 || event.env.entries[target].kind != SIGNAL || event.env.entries[target].field == collection_decl {
                    error_node(store("collection flush result target must be a writable scalar signal"), action);
                    q = edges[q].next; continue;
                }
                let typ = event.env.entries[target].value.typ;
                if typ != INT_TYPE && typ != BOOL_TYPE {
                    error_node(store("collection flush result targets require i64 or bool signals"), action);
                    q = edges[q].next; continue;
                }
                if scope.a < 0 { error_node(store("collection flush result requires a final expression"), scope); q = edges[q].next; continue; }
                // Collection declaration ids are not serialized field slots.
                // Type-check as values, without constructing signal dependency masks.
                var type_env = event.env;
                for &binding in type_env.entries[..type_env.count] { if binding.kind == SIGNAL { binding.kind = PROP; } }
                let inferred = lower_expression(scope.a, type_env);
                if inferred.typ != typ {
                    error_node(store("collection flush result expression type does not match its target signal"), nodes[scope.a]);
                    q = edges[q].next; continue;
                }
                let result = collection_expr(scope.a, event.env);
                let result_type = if typ == BOOL_TYPE { "bool" } else { "i64" };
                format(header, "        { let __gsx_collection_flush_result_", q, ": ", result_type, " = ", view(result), ";\n            flush();\n            if disposed { return; }\n            if slot >= 0 { if !plan.slots[slot].active || plan.slots[slot].generation != generation { return; } row = cells[slot]; }\n            next_", view(action.text), " = __gsx_collection_flush_result_", q, "; pending_", view(action.text), " = true; }\n");
            }
            else {
                let entry = lookup(event.env, action.text);
                if entry < 0 || event.env.entries[entry].kind != SIGNAL || event.env.entries[entry].field == collection_decl || action.flag { fail("collection events assign scalar owner signals or use update(collection)"); }
                format(header, "        next_", view(action.text), " = ", view(collection_expr(action.a, event.env)), "; pending_", view(action.text), " = true;\n");
            }
            q = edges[q].next;
        }
        header.append("        gx_collection::host_schedule_flush(); return;\n    }\n");
    }
    header.append("}\nexport fn flush() {\n    if disposed { return; }\n    let previous_item_count = collection_buffer(committed_buffer).len;\n");
    p = collection_sources.head;
    while p >= 0 { let name = declarations[edges[p].value].name;
        format(header, "    let previous_", view(name), " = ", view(name), "; if pending_", view(name), " { ", view(name), " = next_", view(name), "; pending_", view(name), " = false; }\n"); p = edges[p].next;
    }
    var scan = store("items_changed");
    var scalar_scan = store("false");
    for binding in collection_bindings {
        if binding.row {
            let delta = collection_delta(binding.expression, binding.env, false);
            // Combined data/scalar commits must also refresh clean rows whose
            // scalar inputs changed. Opaque expressions conservatively scan.
            scalar_scan = collection_any(scalar_scan, delta);
            if collection_key_source(binding).len == 0 { scan = collection_any(scan, delta); }
        }
    }
    header.append("    let items_changed = pending_items;\n    var semantic_items_changed = items_changed;\n    var structure_changed = false; dirty_positions.clear();\n");
    if collection_effect.len > 0 {
        format(header, "    if pending_items {\n        let incoming: const ", view(record), "[:] = collection_buffer(staged_buffer)[..]; let prior: const ", view(record), "[:] = collection_buffer(committed_buffer)[..];\n        semantic_items_changed = incoming.len != prior.len;\n        if !semantic_items_changed { for i in incoming.len { if !same_row(incoming[i],prior[i]) { semantic_items_changed = true; break; } } }\n    }\n");
    }
    format(header, "    if pending_items {\n        let prior_buffer = committed_buffer; committed_buffer = staged_buffer; staged_buffer = prior_buffer;\n        collection_buffer(staged_buffer).clear(); pending_items = false;\n        var keys: i64[>..] = []; for &row in collection_buffer(committed_buffer) { keys.push(row.", view(collection_key), "); }\n        structure_changed = !gx_collection::same_keys(plan,keys); if structure_changed { gx_collection::reconcile(plan,keys); if disposed { return; } } cells.resize(plan.slots.len, ", view(record), " {});\n    }\n    var ", view(items), " .= collection_buffer(committed_buffer);\n    var out: u8[>..] = []; var before: i32 = -1;\n    let item_count = ", view(items), ".len;\n    var full_refresh = structure_changed || ", view(scalar_scan), ";\n    if items_changed && !full_refresh { for slot,position in plan.order { if !same_row(", view(items), "[position],cells[slot]) { dirty_positions.push(position); if dirty_positions.len>=32 && dirty_positions.len*8>=plan.order.len { full_refresh=true; dirty_positions.clear(); break; } } } }\n    if ", view(scan), " {\n    var index = if full_refresh { plan.order.len } else { dirty_positions.len };\n    while index > 0 {\n        index--; let position = if full_refresh { index } else { dirty_positions[index] }; let slot = plan.order[position];\n        if plan.slots[slot].fresh {\n            var first = index;\n            while first > 0 && index-first+1 < gx_collection::INSERT_BATCH_SIZE && plan.slots[plan.order[first-1]].fresh { first--; }\n            out.clear(); gx_collection::packet_number(out,index-first+1,4);\n            for offset in index-first+1 {\n                let position = first+offset; let fresh_slot = plan.order[position];\n                let fresh_row: const ", view(record), "& = ", view(items), "[position];\n                row_values(out,fresh_row,fresh_slot,plan.slots[fresh_slot].generation);\n                cells[fresh_slot] = fresh_row; plan.slots[fresh_slot].fresh = false; plan.slots[fresh_slot].keep = true;\n            }\n            gx_collection::host_collection_clone(before,out); if disposed { return; }\n            before = plan.order[first] as i32; index = first;\n        } else {\n            let row: const ", view(record), "& = ", view(items), "[position]; let old_row: const ", view(record), "& = cells[slot];\n");
    for binding, i in collection_bindings {
        if binding.row { collection_update(header, binding, i); }
    }
    // Fixed records copy via bulk memory operations. A second whole-record
    // equality walk costs more here than copying an unchanged slot snapshot.
    header.append("            if !plan.slots[slot].keep { gx_collection::host_collection_place(slot as i32,plan.slots[slot].generation,before); if disposed { return; } }\n            if items_changed { cells[slot] = row; } plan.slots[slot].keep = true; before = slot as i32;\n        }\n    }\n    } else {\n");
    for binding, i in collection_bindings {
        if !binding.row { continue; }
        let scalar = collection_key_source(binding); if scalar.len == 0 { continue; }
        format(header, "        if ", view(scalar), " != previous_", view(scalar), " {\n            let candidates = [gx_collection::find_slot(plan,previous_", view(scalar), "),gx_collection::find_slot(plan,", view(scalar), ")];\n            for slot,i in candidates {\n                if slot < 0 || (i==1 && slot==candidates[0]) { continue; }\n                let row: const ", view(record), "& = cells[slot]; let old_row: const ", view(record), "& = row;\n");
        collection_update(header, binding, i);
        header.append("            }\n        }\n");
    }
    header.append("    }\n");
    for binding, i in collection_bindings {
        if binding.row { continue; }
        let next = collection_expr(binding.expression, binding.env); let previous = collection_expr(binding.expression, binding.env, true);
        format(header, "    if ", view(next), " != ", view(previous), " { out.clear(); gx_collection::raw_value(out,", view(next), "); ");
        format(header, "gx_collection::host_collection_binding(-1,", i, " as i32,out); if disposed { return; } }\n");
    }
    if collection_effect.len > 0 { format(header, "    if semantic_items_changed || !collection_effect_initialized { run_collection_effect(); collection_effect_initialized = true; }\n"); }
    header.append("}\nexport fn diagnostic() -> i32 { return diagnostic_code; }\nexport fn row_count() -> i64 { return plan.order.len; }\nexport fn dispose() { disposed = true; }\nfn main() { ");
    if nodes[seed_expr].kind == CALL { header.append("load_initial_collection(); if diagnostic_code == 0 { pending_items = true; } "); }
    header.append("var html: u8[>..] = []; root_html(html); gx_collection::host_collection_mount(html); html.clear(); row_template(html);\n");
    format(header, "    gx_collection::host_collection_template(html,", view(quoted(store(descriptors))), ");\n");
    if nodes[seed_expr].kind == CALL || collection_effect.len > 0 { header.append("    flush();\n"); }
    header.append("}\n");
    return store(header);
}
