namespace gs;
import syntax from "../highlight";
import std;
import common;
import head;
import async;

// deps is the conservative compile-time dependency union used for schema and
// downstream propagation. active_deps is an optional runtime mask expression
// used only when a value can select one of several dependency sets (currently
// synchronous conditional expressions). Keeping both lets unsupported or
// opaque expressions retain the established conservative behavior.
struct Value { code: Text = Text {}, typ: i32 = INT_TYPE, deps: u64 = 0, active_deps: Text = Text {}, root: i64 = -1, callback: i64 = -1, callback_type: i32 = INT_TYPE, literal_bytes: i64 = -1, children: i64 = -1 }
struct Binding { name: Text = Text {}, kind: i32 = 0, field: i64 = -1, value: Value = Value {} }
struct Env { entries: Binding[128] = [Binding {}; 128], count: i64 = 0 }
// Compile-time composition handles capture lexical bindings, never runtime pointers.
struct ChildSlot { tree: List, env: Env, component: i64, lexical_instance: i64, depth: i64, attached: bool = false }
var child_slots:      ChildSlot[>..] = [];
var lexical_instance: i64            = -1;
var output_depth:     i64            = 0;
struct BoundCallback { name: Text, param: Text, param_type: i32 = INT_TYPE, body: List, env: Env, owner: i64 = -1 }
struct CallbackScope { declaration: i64, instance: i64, env: Env, owner: i64 = -1 }
fn lookup(env: const Env&, name: Text) -> i64 {
    for i in env.count { if same(env.entries[i].name, name) { return i; } }
    return -1;
}

// B225 keeps unknown-name diagnostics useful without introducing fuzzy
// matching (which can suggest a wrong fix).  Declaration order is stable and
// the list is deliberately bounded so a generated diagnostic stays small.
fn component_name_hint() {
    var out: u8[>..] = [];
    out.append("supported components: ");
    var count: i64 = 0;
    for component in components {
        if count > 0 { out.append(", "); }
        out.append(view(component.name)); count++;
        if count >= 16 { if components.len > count { out.append(", ..."); } break; }
    }
    if count == 0 { out.append("(none)"); }
    hint_code("GSX001", out);
}
fn prop_name_hint(component: const Component&) {
    var out: u8[>..] = [];
    out.append("supported props: ");
    var count: i64 = 0; var cursor = component.props.head;
    while cursor >= 0 {
        if count > 0 { out.append(", "); }
        out.append(view(nodes[edges[cursor].value].text)); count++;
        if count >= 16 { if component.props.count > count { out.append(", ..."); } break; }
        cursor = edges[cursor].next;
    }
    if count == 0 { out.append("(none)"); }
    hint_code("GSX002", out);
}
fn component_name_like(name: Text) -> bool {
    if name.len == 0 { return false; }
    let c = view(name)[0]; return c >= 'A' && c <= 'Z';
}
fn bind(env: Env&, binding: Binding) {
    if env.count >= 128 { fail("component binding limit exceeded"); }
    env.entries[env.count] = binding; env.count++;
}
struct Field { instance: i64, name: Text, kind: i32, value: Value, owner: i64 = -1 }
struct Instruction { field: i64, code: Text, kind: i32 = ACTION }
struct Event { instance: i64, instructions: List, owner: i64 = -1, payload: i32 = 0 }
struct ActionTarget { field: i64, pending: i64 = -1 }
struct ActionCall { target: i64, function: i64, args: Value[4] = [Value {}; 4], arity: i32 = 0, event: i64 = -1 }
struct ViewBinding { instance: i64 = -1, kind: i32, value: Value, node: i64 = -1, name: Text = Text {}, owner: i64 = -1 }
struct Instance { name: Text, props: Env, parent: i64 = -1, branch: i64 = -1, loading: i64 = -1, errored: i64 = -1, error_fallback: bool = false }
struct Effect { instance: i64, trigger: Value, body: Text, owner: i64 = -1, apply: Text = Text {}, cleanup_start: i64 = 0, cleanup_count: i64 = 0 }
struct KeyedGroup {
    source: Value, key: Text, typ: i32,
    items:  i64[8] = [-1; 8], rows: Text[8] = [Text {}; 8],
}
var keyed_groups:  KeyedGroup[>..] = [];
var form_controls: bool            = false; var current_select: Value = Value {}; var in_select: bool = false;
fn forms_profile() -> bool { return form_controls; }
var current_owner:     i64 = -1;
var current_component: i64 = -1;
var current_instance:  i64 = -1;
struct ConditionalBranch { condition: Value, keyed: bool = false, key: Value = Value {}, parent: i64 = -1, first: i64 = -1, end: i64 = -1, html: Text = Text {} }
fn keyed_conditions() -> bool { for b in conditional_branches { if b.keyed { return true; } } return false; }
var conditional_branches: ConditionalBranch[>..] = [];
var current_branch:       i64                    = -1;
struct LoadingBoundary { first: i64, end: i64 = -1, branch: i64 = -1, parent: i64 = -1, html: Text = Text {}, fallback: Text = Text {}, errored: i64 = -1 }
var loading_boundaries: LoadingBoundary[>..] = [];
var current_loading:    i64                  = -1;
// Reveal coordinates direct Loading slots; it never schedules their work.
const REVEAL_SEQUENTIAL: i32 = 1; const REVEAL_TOGETHER: i32 = 2; const REVEAL_NATURAL: i32 = 3;
struct RevealGroup { parent: i64 = -1, order: i32 = REVEAL_SEQUENTIAL, collapsed: bool = false, members: i64[8] = [-1; 8], count: i64 = 0 }
var reveal_groups: RevealGroup[>..] = []; var current_reveal: i64 = -1;
fn nested_reveal() -> bool { for group in reveal_groups { if group.parent >= 0 { return true; } } return false; }
fn reveal_member(boundary: i64) -> bool { for group in reveal_groups { for i in group.count { if group.members[i] == boundary { return true; } } } return false; }
struct ErrorBoundary { parent: i64 = -1, first: i64, end: i64 = -1, branch: i64 = -1, html: Text = Text {}, fallback: Text = Text {}, fallback_first: i64 = -1, fallback_end: i64 = -1, loading: i64 = -1 }
var error_boundaries: ErrorBoundary[>..] = [];
var current_error:    i64                = -1; var current_error_fallback: bool = false;
fn multi_errors() -> bool { return error_boundaries.len > 1; }
fn error_descendant(var child: i64, parent: i64) -> bool { while child >= 0 { if child == parent { return true; } child = error_boundaries[child].parent; } return false; }
fn error_ancestors(var boundary: i64) -> u64 { var mask: u64 = 0; while boundary >= 0 { mask |= (1 as u64) << boundary; boundary = error_boundaries[boundary].parent; } return mask; }
fn errored_fields(boundary: i64) -> u64 { var mask: u64 = 0; for f, i in fields { if error_descendant(instances[f.instance].errored, boundary) && !instances[f.instance].error_fallback { mask |= (1 as u64) << i; } } return mask; }
fn errored_dependencies(boundary: i64) -> u64 {
    var mask: u64 = 0;
    for f in fields { if error_descendant(instances[f.instance].errored, boundary) && !instances[f.instance].error_fallback { mask |= f.value.deps; } }
    for binding in bindings { if error_descendant(instances[binding.instance].errored, boundary) && !instances[binding.instance].error_fallback { mask |= binding.value.deps; } }
    for effect in effects { if error_descendant(instances[effect.instance].errored, boundary) && !instances[effect.instance].error_fallback { mask |= effect.trigger.deps; } }
    return mask;
}
fn loading_fields(boundary: i64) -> u64 { var mask: u64 = 0; for f, i in fields { if instances[f.instance].loading == boundary { mask |= (1 as u64) << i; } } return mask; }
fn loading_dependencies(boundary: i64) -> u64 {
    var mask: u64 = 0;
    for f in fields { if instances[f.instance].loading == boundary { mask |= f.value.deps; } }
    for binding in bindings { if instances[binding.instance].loading == boundary { mask |= binding.value.deps; } }
    for effect in effects { if instances[effect.instance].loading == boundary { mask |= effect.trigger.deps; } }
    for inst in instances { if inst.loading == boundary { for i in inst.props.count { mask |= inst.props.entries[i].value.deps; } } }
    return mask;
}
fn branch_fields(branch: i64) -> u64 { var mask: u64 = 0; for f, i in fields { if instances[f.instance].branch == branch { mask |= (1 as u64) << i; } } return mask; }
var fields:               Field[>..]        = [];
var instructions:         Instruction[>..]  = [];
var events:               Event[>..]        = [];
var bindings:             ViewBinding[>..]  = [];
var class_tokens:         Text[>..]         = [];
var instances:            Instance[>..]     = [];
var effects:              Effect[>..]       = [];
var effect_cleanup_calls: Text[>..]         = [];
var action_targets:       ActionTarget[>..] = [];
var action_calls:         ActionCall[>..]   = [];
struct AsyncSignal { field: i64, function: i64, argument: Value, otherwise: i64 = -1, other_argument: Value = Value {}, selector: Value = Value {} }
var async_signals: AsyncSignal[>..] = [];
fn conditional_async() -> bool { for signal in async_signals { if signal.otherwise >= 0 { return true; } } return false; }
fn active_async_dependencies(field: i64) -> Text {
    for signal in async_signals { if signal.field == field {
        if signal.otherwise < 0 { return number(signal.argument.deps as i64); }
        var code: u8[>..] = [];
        format(code, "((", signal.selector.deps, ") | (if ", view(signal.selector.code), " { ", signal.argument.deps, " as u64 } else { ", signal.other_argument.deps, " as u64 }))");
        return store(code);
    } } return number(fields[field].value.deps as i64);
}
var async_influence:     u64        = 0;
var previews:            Value[>..] = [];
var in_event:            bool       = false;
var in_draft:            bool       = false;
var update_index_active: bool       = false;
var update_draft_name:   Text       = Text {};
var update_index_node:   i64        = -1;
var html_code:           u8[>..]    = [];
// Literal bytes accumulate until a dynamic statement or captured subtree boundary.
var html_static:     u8[>..]            = [];
var next_node_id:    i64                = 0;
var component_stack: Text[32]           = [Text {}; 32];
var bound_callbacks: BoundCallback[>..] = [];
var callback_scopes: CallbackScope[>..] = [];
const CALLBACK_ACTION: i32 = 2;
const REFRESH_ACTION:  i32 = 3;
fn field_name(id: i64) -> Text { cat(store("v"), number(id)) }
fn field_read(id: i64, typ: i32) -> Text {
    let code = cat(store("s.v"), number(id));
    return if typ == BOOL_TYPE { cat(store("("), code, store(" != 0)")) } else { code };
}
fn staged_read(id: i64, typ: i32) -> Text {
    let raw = cat(store("(if (q.mask & "), unsigned((1 as u64) << id), store(") != 0 { q.p"), number(id), store(" } else { s.v"), number(id), store(" })"));
    return if typ == BOOL_TYPE { cat(store("("), raw, store(" != 0)")) } else { raw };
}
var event_payload: i32 = 0;
fn text_inputs() -> bool { for e in events { if e.payload == 2 || e.payload == 3 { return true; } } return false; }
fn text_value(value: const Value&) -> bool { return value.typ == STRING_TYPE || value.typ == OWNED_TEXT_TYPE; }
fn action_target_for(field: i64) -> i64 { for target, i in action_targets { if target.field == field { return i; } } return -1; }
fn ensure_action_target(field: i64, typ: i32) -> i64 {
    let existing = action_target_for(field); if existing >= 0 { return existing; }
    if !actions_mode { fail("pending action state is only available in the server-action profile"); }
    if action_targets.len >= 4 { fail("server-action profile supports at most four pending results"); }
    if fields.len >= 63 { fail("prototype supports at most 63 reactive bindings per page"); }
    let source = fields[field]; let pending = fields.len;
    fields.push(Field { instance: source.instance, name: cat(store("__pending_"), number(field)), kind: SIGNAL, value: Value { code: store("false"), typ: BOOL_TYPE }, owner: source.owner });
    let target = action_targets.len; action_targets.push(ActionTarget { field: field, pending: pending }); return target;
}
fn validate_actions() {
    if !actions_mode { return; }
    for target, t in action_targets {
        var found = false; for call in action_calls { if call.target == t { found = true; break; } }
        if !found { fail("isPending result has no server-action submit handler"); }
    }
}
fn owned(value: Value) -> Value {
    if value.typ != STRING_TYPE || async_view_mode { return value; }
    if value.literal_bytes > 256 { fail("owned string literal exceeds 256 UTF-8 bytes"); }
    var result = value; result.typ = OWNED_TEXT_TYPE; result.code = cat(store("av::text("), value.code, store(")")); return result;
}
fn dependency_mask(value: Value) -> Text {
    if value.active_deps.len > 0 { return value.active_deps; }
    return number(value.deps as i64);
}
fn has_owned_text() -> bool {
    for f in fields { if f.value.typ == OWNED_TEXT_TYPE { return true; } }
    for f in imported_functions { if f.result == STRING_TYPE { return true; } }
    for record in records {
        var p = record.fields.head;
        while p >= 0 { if nodes[edges[p].value].a == STRING_TYPE { return true; } p = edges[p].next; }
    }
    return false;
}
fn stored(value: Value) -> Text {
    if value.typ == BOOL_TYPE { return cat(store("(if "), value.code, store(" { 1 } else { 0 })")); }
    return value.code;
}
recursive fn lower_array(id: i64, env: const Env&, expected: i32 = -1) -> Value {
    let n = nodes[id];
    if n.list.count > LIST_CAPACITY { fail("keyed collection capacity exceeded (8 records in this prototype)"); }
    var typ = expected; var deps: u64 = 0; var code = Text {}; var p = n.list.head;
    while p >= 0 {
        let value = lower_expression(edges[p].value, env);
        if value.typ < RECORD_BASE || value.typ >= LIST_BASE { fail("collections currently require scalar records"); }
        if record_has_nested(value.typ) { fail("collections do not support nested records in this profile"); }
        if typ < 0 { typ = value.typ; }
        if value.typ != typ { fail("collection items must have one record type"); }
        deps |= value.deps; code = cat(code, value.code, store(",")); p = edges[p].next;
    }
    if typ < 0 { fail("an empty collection needs an existing typed assignment target"); }
    for i in LIST_CAPACITY - n.list.count { code = cat(code, type_name(typ), store(" {},")); }
    var result: u8[>..] = [];
    format(result, view(type_name(LIST_BASE + typ - RECORD_BASE)), " { len: ", n.list.count, ", items: [", view(code), "] }");
    return Value { code: store(result), typ: LIST_BASE + typ - RECORD_BASE, deps: deps };
}
recursive fn lower_expression(id: i64, env: const Env&, local_name: Text = Text {}, local: Value = Value {}) -> Value {
    let n = nodes[id];
    if n.kind == NAME && !(local_name.len > 0 && same(n.text, local_name)) { let found = lookup(env, n.text); if found >= 0 && env.entries[found].value.typ == CHILDREN_TYPE { fail("Children may only be placed with {children} or forwarded as nested markup"); } }
    if n.kind == CALL && effects_mode && in_effect_apply {
        var code = cat(effects_support_namespace, store("::"), n.text, store("(")); var deps: u64 = 0; var p = n.list.head; var first = true;
        while p >= 0 { let arg = lower_expression(edges[p].value, env, local_name, local); if !first { code = cat(code, store(", ")); } first = false; if arg.typ == OWNED_TEXT_TYPE { code = cat(code, store("av::view("), arg.code, store(")")); } else { code = cat(code, arg.code); } deps |= arg.deps; p = edges[p].next; }
        return Value { code: cat(code, store(")")), typ: INT_TYPE, deps: deps };
    }
    if n.kind == CALL && actions_mode {
        if eq(n.text, "isPending") {
            if n.list.count != 1 { fail("isPending requires one server-action result"); }
            let p = n.list.head; let arg = lower_expression(edges[p].value, env, local_name, local);
            if arg.root < 0 { fail("isPending requires a named server-action result signal"); }
            let target = action_target_for(arg.root); let slot = if target >= 0 { target } else { ensure_action_target(arg.root, arg.typ) };
            let pending = action_targets[slot].pending;
            return Value { code: field_read(pending, BOOL_TYPE), typ: BOOL_TYPE, deps: (1 as u64) << pending };
        }
        fail("server actions may only be invoked from an event handler assignment");
    }
    if n.kind == CALL {
        let imported = imported_function_index(n.text);
        if imported >= 0 {
            let imported_fn = imported_functions[imported]; if n.list.count != imported_fn.arity { fail("imported helper argument count does not match its declaration"); }
            var args: Value[4] = [Value {}; 4]; var deps: u64 = 0; var p = n.list.head; var index: i32 = 0;
            while p >= 0 {
                let arg = lower_expression(edges[p].value, env, local_name, local); let expected = imported_fn.params[index];
                if arg.typ != expected && !(expected == STRING_TYPE && arg.typ == OWNED_TEXT_TYPE) { fail("imported helper argument type does not match its declaration"); }
                args[index] = arg; deps |= arg.deps; index++; p = edges[p].next;
            }
            var uses_adapter = imported_fn.result >= RECORD_BASE && imported_fn.result < LIST_BASE;
            for i in imported_fn.arity { if imported_fn.params[i] >= RECORD_BASE && imported_fn.params[i] < LIST_BASE { uses_adapter = true; } }
            var code: u8[>..] = []; code.append(view(cat(if uses_adapter { imported_fn.adapter } else { cat(imported_fn.module, store("::"), imported_fn.name) }, store("(")))); var first = true;
            for i in index {
                if !first { code.append(","); } first = false;
                if imported_fn.params[i] == STRING_TYPE && args[i].typ == OWNED_TEXT_TYPE { code.append(view(cat(store("av::view("), args[i].code, store(")")))); }
                else { code.append(view(args[i].code)); }
            }
            code.append(")");
            let imported_value = Value { code: store(code), typ: imported_fn.result, deps: deps };
            // Imported text crosses a module boundary as an owned value.  Use
            // the canonical runtime validator so malformed UTF-8 and values
            // exceeding TEXT_BYTES trap instead of being silently truncated.
            if imported_fn.result == STRING_TYPE {
                var text_value = imported_value;
                if async_view_mode { text_value.code = cat(store("av::text("), text_value.code, store(")")); }
                else { text_value = owned(text_value); }
                return text_value;
            }
            return imported_value;
        }
    }
    if n.kind == CALL && async_view_mode {
        let function = async_compiler::find(n.text);
        if function < 0 || n.list.count != async_compiler::functions[function].arity { fail("async-view function argument count does not match its declaration"); }
        if async_compiler::functions[function].server_only { fail("component expressions cannot reference private server helpers"); }
        if async_compiler::functions[function].async { fail("async calls must directly initialize a signal in the async-view profile"); }
        var code = cat(store("gsx_async_functions::sync_"), number(function), store("(")); var deps: u64 = 0; var p = n.list.head; var first = true; var argument_index: i64 = 0;
        while p >= 0 {
            let arg = lower_expression(edges[p].value, env, local_name, local);
            if arg.typ != async_compiler::functions[function].param_types[argument_index] { fail("async-view helper argument type does not match its declaration"); }
            if !first { code = cat(code, store(",")); } first = false; code = cat(code, arg.code); deps |= arg.deps; argument_index++; p = edges[p].next;
        }
        return Value { code: cat(code, store(")")), typ: async_compiler::functions[function].result_type, deps: deps };
    }
    if n.kind == ARRAY { if async_view_mode { fail("async record collections are not implemented"); } return lower_array(id, env); }
    if n.kind == RECORD {
        let typ = RECORD_BASE + record_index(n.text); let record = records[typ - RECORD_BASE];
        if n.list.count != record.fields.count { fail("record literal must initialize every declared field exactly once"); }
        var code = cat(type_name(typ), store(" {")); var deps: u64 = 0;
        var p = n.list.head; var seen = List {};
        while p >= 0 {
            let attr = nodes[edges[p].value]; let member = record_member(typ, attr.text);
            var q = seen.head;
            while q >= 0 { if edges[q].value == member { fail("duplicate field in record literal"); } q = edges[q].next; }
            append(seen, member);
            var value = lower_expression(attr.a, env, local_name, local);
            if value.typ == STRING_TYPE && nodes[member].a == STRING_TYPE { value = owned(value); }
            if value.typ != nodes[member].a && !(nodes[member].a == STRING_TYPE && value.typ == OWNED_TEXT_TYPE) { fail("record field initializer type mismatch"); }
            code = cat(code, attr.text, store(": "), stored(value), store(",")); deps |= value.deps; p = edges[p].next;
        }
        code = cat(code, store(" }")); return Value { code: code, typ: typ, deps: deps };
    }
    if n.kind == MEMBER {
        if nodes[n.a].kind == NAME { let qualified = cat(nodes[n.a].text, store("."), n.text); let member = imported_member_index(qualified); if member >= 0 { let m = imported_members[member]; return Value { code: qualified, typ: m.typ }; } }
        let value = lower_expression(n.a, env, local_name, local);
        if value.typ == FAILURE_INFO_TYPE {
            if !current_error_fallback { fail("FailureInfo reads are restricted to an Errored fallback"); }
            if !eq(n.text, "category") && !eq(n.text, "code") && !eq(n.text, "message") { fail("FailureInfo exposes only category, code and message"); }
            return Value { code: cat(store("(public_error(s,"), number(current_error), store(")."), n.text, store(if eq(n.text, "message") { ")" } else { " as i64)" })), typ: if eq(n.text, "message") { STRING_TYPE } else { INT_TYPE } };
        }
        if value.typ == EVENT_TYPE {
            if event_payload == 3 {
                if !eq(n.text, "key") { fail("keyboard event values only expose key"); }
                return Value { code: store("__gs_event_text"), typ: OWNED_TEXT_TYPE };
            }
            if !eq(n.text, "currentTarget") {
                if event_payload == 2 { fail("text input event values only expose currentTarget.value"); }
                fail("event values only expose currentTarget.checked in checkbox handlers");
            }
            return Value { code: store("__gs_event_target"), typ: EVENT_TARGET_TYPE };
        }
        if value.typ == EVENT_TARGET_TYPE {
            if event_payload == 2 { if !eq(n.text, "value") { fail("text input event targets only expose value"); } return Value { code: store("__gs_event_text"), typ: if async_view_mode { STRING_TYPE } else { OWNED_TEXT_TYPE } }; }
            if !eq(n.text, "checked") { fail("checkbox event targets only expose checked"); }
            return Value { code: store("(checked != 0)"), typ: BOOL_TYPE };
        }
        if text_value(value) { if !eq(n.text, "len") { fail("bounded strings currently expose len (UTF-8 bytes) only"); } return Value { code: cat(store("("), value.code, store(").len")), typ: INT_TYPE, deps: value.deps }; }
        if value.typ >= LIST_BASE {
            if !eq(n.text, "len") { fail("collection fields currently support len only"); }
            return Value { code: cat(store("("), value.code, store(").len")), deps: value.deps };
        }
        let member = nodes[record_member(value.typ, n.text)];
        let code = cat(store("("), value.code, store(")."), member.text);
        return Value { code: if member.a == BOOL_TYPE { cat(store("("), code, store(" != 0)")) } else { code }, typ: if member.a == STRING_TYPE && !async_view_mode { OWNED_TEXT_TYPE } else { member.a as i32 }, deps: value.deps };
    }
    if n.kind == INDEX {
        let list = lower_expression(n.a, env, local_name, local); let index = if update_index_active && n.b == update_index_node && n.a >= 0 && nodes[n.a].kind == NAME && same(nodes[n.a].text, update_draft_name) { Value { code: store("__gsx_index"), typ: INT_TYPE } } else { lower_expression(n.b, env, local_name, local) };
        if list.typ < LIST_BASE || index.typ != INT_TYPE { fail("indexing requires a record collection and an i64 index"); }
        return Value { code: cat(store("item_"), records[list.typ - LIST_BASE].name, store("("), list.code, store(", "), index.code, store(")")),
            typ: RECORD_BASE + list.typ - LIST_BASE, deps: list.deps | index.deps };
    }
    if n.kind == LATEST {
        if in_draft { fail("latest(...) inside update is not supported; read the draft for queued target values"); }
        if !in_event { fail("latest(...) currently requires an event expression; async views are not implemented"); }
        let value = lower_expression(n.a, env, local_name, local);
        if async_view_mode && (value.deps & async_influence) != 0 { fail("latest of async-dependent values is not implemented; only ready scalar source expressions are supported"); }
        let index = previews.len; previews.push(value);
        return Value { code: cat(store("preview"), number(index), store("(s, q)")), typ: value.typ, deps: value.deps };
    }
    if n.kind == STAGED {
        let index = lookup(env, n.text);
        if index < 0 || env.entries[index].kind != SIGNAL { fail("compound assignment requires a writable signal"); }
        let entry = env.entries[index]; return Value { code: staged_read(entry.field, entry.value.typ), typ: entry.value.typ };
    }
    if n.kind == UNTRACK {
        if async_view_mode && (raw_dependencies(n.a, env) & async_influence) != 0 { fail("untrack of a pending async value needs suspension-aware snapshot lowering"); }
        var value = lower_expression(n.a, env, local_name, local); value.deps = 0; return value;
    }
    if n.kind == NUM {
        let value, ok = parse_int(view(n.text));
        if !ok || value < 0 { fail("integer literal exceeds i64 range"); }
        return Value { code: number(value) };
    }
    if n.kind == BOOL { return Value { code: store(if n.a == 1 { "true" } else { "false" }), typ: BOOL_TYPE }; }
    if n.kind == STRING {
        if async_view_mode && n.text.len > 256 { fail("async string literal exceeds 256 UTF-8 bytes"); }
        return Value { code: if async_view_mode { cat(store("av::text("), quoted(n.text), store(")")) } else { quoted(n.text) }, typ: STRING_TYPE, literal_bytes: n.text.len };
    }
    if n.kind == TYPED {
        let value = lower_expression(n.a, env, local_name, local);
        if !same(type_name(value.typ), n.text) {
            error(cat(store("signal initializer requires "), n.text, store(", received "), type_name(value.typ)));
        }
        return value;
    }
    if n.kind == NAME || n.kind == READ {
        if local_name.len > 0 && same(n.text, local_name) {
            if n.kind == READ { error(cat(store("updater parameter "), n.text, store(" is an integer, not a callable getter"))); }
            return local;
        }
        let index = lookup(env, n.text);
        if index < 0 || env.entries[index].kind == SETTER { error_node(cat(store("unknown binding "), n.text, store("; declarations must precede their uses")), n); }
        let entry = env.entries[index];
        if entry.kind == CONSTANT { return Value { code: field_read(entry.field, entry.value.typ), typ: entry.value.typ, root: entry.field }; }
        if entry.kind == PROP {
            if entry.value.typ == CALLBACK_TYPE { fail("callback values may only be forwarded or invoked from an event"); }
            if n.kind == READ { error(cat(store("prop "), n.text, store(" is a value, not a signal getter"))); }
            return entry.value;
        }
        if n.kind == READ { hint_code("GANDR-R001", "use the bare signal name; signals are first-class reads"); error(cat(store("reactive binding "), n.text, store(" is not callable; use the bare name "), n.text)); }
        return Value { code: field_read(entry.field, entry.value.typ), typ: entry.value.typ, deps: (1 as u64) << entry.field, root: entry.field };
    }
    if n.kind == UNARY {
        let a = lower_expression(n.a, env, local_name, local);
        let expected = if eq(n.text, "!") { BOOL_TYPE } else { INT_TYPE };
        if a.typ != expected { error(cat(n.text, store(" requires "), type_name(expected))); }
        return Value { code: cat(store("("), n.text, store("("), a.code, store("))")), typ: a.typ, deps: a.deps };
    }
    if n.kind == BINARY {
        var a = lower_expression(n.a, env, local_name, local);
        var b = lower_expression(n.b, env, local_name, local);
        if a.typ == OWNED_TEXT_TYPE && b.typ == STRING_TYPE { b = owned(b); }
        if b.typ == OWNED_TEXT_TYPE && a.typ == STRING_TYPE { a = owned(a); }
        let logical = eq(n.text, "&&") || eq(n.text, "||");
        let equality = eq(n.text, "==") || eq(n.text, "!=");
        if (a.typ >= RECORD_BASE && a.typ < ENUM_BASE) || (b.typ >= RECORD_BASE && b.typ < ENUM_BASE) { fail("record/collection operators are not supported; read a scalar field"); }
        let comparison = equality || eq(n.text, "<") || eq(n.text, ">") || eq(n.text, "<=") || eq(n.text, ">=");
        let expected = if logical { BOOL_TYPE } else { INT_TYPE };
        if a.typ != b.typ || (!equality && a.typ != expected) {
            error(cat(store("incompatible operands for "), n.text, store(": "), type_name(a.typ), store(", "), type_name(b.typ)));
        }
        return Value { code: cat(store("(("), a.code, store(") "), n.text, store(" ("), b.code, store("))")),
            typ: if logical || comparison { BOOL_TYPE } else { INT_TYPE }, deps: a.deps | b.deps };
    }
    if n.kind == CONDITIONAL {
        let condition = lower_expression(n.a, env, local_name, local);
        var yes = lower_expression(n.b, env, local_name, local);
        var no = lower_expression(n.c, env, local_name, local);
        if yes.typ == OWNED_TEXT_TYPE && no.typ == STRING_TYPE { no = owned(no); }
        if no.typ == OWNED_TEXT_TYPE && yes.typ == STRING_TYPE { yes = owned(yes); }
        if condition.typ != BOOL_TYPE || yes.typ != no.typ { fail("conditional requires a boolean test and matching branch types"); }
        var active = Text {};
        // Keep async-view and opaque expressions on the conservative path.
        // The ordinary synchronous emitter can safely evaluate this mask at
        // settle time because the condition and branches use committed state.
        if !async_view_mode {
            var mask: u8[>..] = [];
            format(mask, "((", condition.deps, ") | (if ", view(condition.code), " { ", view(dependency_mask(yes)), " } else { ", view(dependency_mask(no)), " }))");
            active = store(mask);
        }
        return Value { code: cat(store("(if "), condition.code, store(" { "), yes.code, store(" } else { "), no.code, store(" })")),
            typ: yes.typ, deps: condition.deps | yes.deps | no.deps, active_deps: active, literal_bytes: if yes.literal_bytes >= 0 && no.literal_bytes >= 0 { max(yes.literal_bytes, no.literal_bytes) } else { -1 } };
    }
    fail("unsupported expression"); return Value {};
}
fn async_target(id: i64) -> i64 {
    let n = nodes[id]; if n.kind != CALL { return -1; }
    let target = async_compiler::find(n.text); if target < 0 || !async_compiler::functions[target].async { return -1; } return target;
}
fn async_record_argument(value: Value) -> Text {
    var code: u8[>..] = []; format(code, "av::object(arguments_payloads,", value.typ, ",["); var field = records[value.typ - RECORD_BASE].fields.head; var index: i64 = 0; var first = true;
    while field >= 0 { let member = nodes[edges[field].value]; if !first { code.push(','); } first = false; if member.a == STRING_TYPE { format(code, "av::put_text(arguments_payloads,av::view((", view(value.code), ").", view(member.text), "))"); } else { format(code, "(", view(value.code), ").", view(member.text)); } index++; field = edges[field].next; }
    code.append("])"); return store(code);
}
fn async_arguments(id: i64, env: const Env&, guarded: bool = false) -> Value {
    let init = nodes[id]; let target = async_target(id);
    if target < 0 { fail("both conditional async branches must call defined async functions"); }
    if init.list.count != async_compiler::functions[target].public_arity { fail("async signal argument count does not match its function declaration"); }
    if async_compiler::functions[target].server_only && !async_compiler::functions[target].server { fail("component signals cannot reference private server helpers"); }
    if async_compiler::functions[target].external { fail("async signals currently call a defined async function; wrap the external capability in async fn"); }
    var args: u8[>..] = []; args.push('['); var deps: u64 = 0; var p = init.list.head; var first = true; var index: i64 = 0;
    while p >= 0 {
        let arg = lower_expression(edges[p].value, env);
        if arg.typ != async_compiler::functions[target].param_types[async_compiler::parameter_index(async_compiler::functions[target], index)] { fail("async signal argument type does not match its declaration"); }
        if !first { args.push(','); } first = false;
        if arg.typ == STRING_TYPE { args.append("av::put_text(arguments_payloads,av::view("); args.append(view(arg.code)); args.append("))"); } else if arg.typ >= RECORD_BASE && arg.typ < LIST_BASE { args.append(view(async_record_argument(arg))); } else { args.append(view(stored(arg))); }
        deps |= arg.deps; index++; p = edges[p].next;
    }
    args.push(']');
    if !guarded && deps == 0 && async_compiler::functions[target].public_arity != 0 { fail("async signals require a tracked argument or a zero-argument function"); }
    return Value { code: store(args), deps: deps };
}
fn source_inputs(deps: u64) {
    for f, i in fields { if (deps & ((1 as u64) << i)) != 0 && f.kind != SIGNAL { fail("first conditional async slice requires synchronous source or constant selector/argument inputs"); } }
}
recursive fn raw_dependencies(id: i64, env: const Env&, depth: i64 = 0) -> u64 {
    if depth > 256 { fail("async dependency depth exceeded"); }
    let n = nodes[id];
    if n.kind == NAME || n.kind == READ {
        let index = lookup(env, n.text); if index < 0 { return 0; }
        let e = env.entries[index]; return if e.field >= 0 { (1 as u64) << e.field } else { e.value.deps };
    }
    if n.kind == UNTRACK || n.kind == LATEST || n.kind == UNARY || n.kind == TYPED { return raw_dependencies(n.a, env, depth + 1); }
    if n.kind == BINARY { return raw_dependencies(n.a, env, depth + 1) | raw_dependencies(n.b, env, depth + 1); }
    if n.kind == CONDITIONAL { return raw_dependencies(n.a, env, depth + 1) | raw_dependencies(n.b, env, depth + 1) | raw_dependencies(n.c, env, depth + 1); }
    if n.kind == MEMBER { return raw_dependencies(n.a, env, depth + 1); }
    if n.kind == RECORD || n.kind == CLASS_MAP { var deps: u64 = 0; var p = n.list.head; while p >= 0 { deps |= raw_dependencies(nodes[edges[p].value].a, env, depth + 1); p = edges[p].next; } return deps; }
    if n.kind == CALL { var deps: u64 = 0; var p = n.list.head; while p >= 0 { deps |= raw_dependencies(edges[p].value, env, depth + 1); p = edges[p].next; } return deps; }
    return 0;
}
fn html_flush() {
    if html_static.len == 0 { return; }
    let q = quoted(store(html_static));
    format(html_code, "    out.append(", view(q), ");\n");
    html_static.clear();
}
fn html_text(text: Text) { html_static.append(view(text)); }
// Captured row/branch/fallback renderers must not share a pending literal run.
fn html_mark() -> i64 { html_flush(); return html_code.len; }
fn html_capture(start: i64) -> Text {
    html_flush();
    let result = store(html_code[start..]);
    html_code.resize(start);
    return result;
}
fn formatted(value: Value) {
    html_flush();
    if value.typ == OWNED_TEXT_TYPE || (async_view_mode && value.typ == STRING_TYPE) { format(html_code, "    { let text=", view(value.code), "; escaped(out,av::view(text)); }\n"); return; }
    format(html_code, if value.typ == STRING_TYPE { "    escaped(out, " } else { "    format(out, " }, view(value.code), ");\n");
}
fn allowed_tag(tag: Text) -> bool {
    for name in ["section", "main", "div", "p", "span", "strong", "h1", "h2", "h3", "h4", "button", "label", "input", "textarea", "select", "option", "form", "fieldset", "legend", "output", "aside", "footer",
        "a", "header", "nav", "article", "pre", "code", "small", "em", "ul", "ol", "li", "table", "thead", "tbody", "tr", "th", "td", "caption", "iframe", "img", "progress", "h5", "h6", "details", "summary"] {
        if eq(tag, name) { return true; }
    }
    return false;
}
fn custom_data_attr(attr: Text) -> bool {
    let bytes = view(attr);
    let prefix = if starts_with(bytes, "data-") { 5 } else if starts_with(bytes, "aria-") { 5 } else { return false };
    let suffix = bytes[prefix..];
    if suffix.len == 0 || (starts_with(bytes, "data-") && starts_with(suffix, "gs-")) { return false; }
    for c, i in suffix {
        let alpha = c >= 'a' && c <= 'z'; let digit = c >= '0' && c <= '9';
        if !(alpha || digit || c == '-') || (i == 0 && !alpha) { return false; }
    }
    return true;
}
fn allowed_attr(attr: Text) -> bool {
    for name in ["id", "class", "title", "type", "value", "name", "aria-label", "aria-pressed", "aria-current", "aria-hidden", "aria-live",
        "role", "tabindex", "href", "rel", "disabled", "required", "checked", "hidden", "max", "src", "loading", "alt", "data-fragment-url", "data-fragment-target", "data-example-player"] { if eq(attr, name) { return true; } }
    return custom_data_attr(attr);
}
fn remember_class_tokens(text: Text) {
    let bytes = view(text); var start: i64 = 0; var i: i64 = 0;
    while i <= bytes.len {
        if i == bytes.len || bytes[i] == ' ' || bytes[i] == '\n' || bytes[i] == '\t' {
            if i > start {
                let token = store(bytes[start..i]);
                for prior in class_tokens { if same(prior, token) { fail("duplicate or overlapping class token in one class expression"); } }
                class_tokens.push(token);
            }
            start = i + 1;
        }
        i++;
    }
}
recursive fn lower_class_clause(id: i64, env: const Env&, node_id: i64) {
    let clause = nodes[id];
    if clause.kind == STRING {
        remember_class_tokens(clause.text);
        html_text(cat(html_escape(clause.text, true), store(" ")));
        return;
    }
    if clause.kind == ARRAY {
        var p = clause.list.head;
        while p >= 0 { lower_class_clause(edges[p].value, env, node_id); p = edges[p].next; }
        return;
    }
    if clause.kind != CLASS_MAP { fail("class arrays may contain strings and class objects"); }
    var p = clause.list.head;
    while p >= 0 {
        let member = nodes[edges[p].value];
        remember_class_tokens(member.text);
        let value = lower_expression(member.a, env);
        if value.typ != BOOL_TYPE { fail("conditional class values must be boolean"); }
        let initial = quoted(html_escape(cat(member.text, store(" ")), true));
        html_flush();
        format(html_code, "    if ", view(value.code), " { out.append(", view(initial), "); }\n");
        bindings.push(ViewBinding { instance: current_instance, kind: 4, value: value, node: node_id, name: member.text, owner: current_owner });
        p = edges[p].next;
    }
}
fn safe_href(text: Text) -> bool {
    let bytes = view(text); if bytes.len == 0 { return false; }
    for c in bytes { if c <= 32 || c == 127 || c == '\\' { return false; } }
    if bytes[0] == '#' || bytes[0] == '/' { return true; }
    for prefix in ["https://", "http://", "mailto:"] {
        if bytes.len >= prefix.len && bytes[..prefix.len] == prefix { return true; }
    }
    return false;
}
fn blank_text(t: Text) -> bool { for c in view(t) { if !is_space(c) { return false; } } return true; }
fn text_element(n: const Node&) -> bool {
    if eq(n.text, "textarea") { return true; } if !eq(n.text, "input") { return false; }
    var p = n.attrs.head; while p >= 0 { let a = nodes[edges[p].value]; if eq(a.text, "type") { return nodes[a.a].kind == STRING && (eq(nodes[a.a].text, "text") || eq(nodes[a.a].text, "search") || eq(nodes[a.a].text, "email") || eq(nodes[a.a].text, "password")); } p = edges[p].next; } return true;
}
fn checkbox_element(n: const Node&) -> bool {
    if !eq(n.text, "input") { return false; }
    var cursor = n.attrs.head;
    while cursor >= 0 {
        let attr = nodes[edges[cursor].value];
        if eq(attr.text, "type") && nodes[attr.a].kind == STRING && eq(nodes[attr.a].text, "checkbox") { return true; }
        cursor = edges[cursor].next;
    }
    return false;
}
fn radio_element(n: const Node&) -> bool {
    if !eq(n.text, "input") { return false; } var p = n.attrs.head; while p >= 0 { let a = nodes[edges[p].value]; if eq(a.text, "type") && nodes[a.a].kind == STRING && eq(nodes[a.a].text, "radio") { return true; } p = edges[p].next; } return false;
}
fn focusable_element(n: const Node&) -> bool {
    return eq(n.text, "input") || eq(n.text, "textarea") || eq(n.text, "select") || eq(n.text, "button");
}
fn option_value(n: const Node&) -> Text {
    var p = n.attrs.head; while p >= 0 { let a = nodes[edges[p].value]; if eq(a.text, "value") { if nodes[a.a].kind != STRING { fail("select options require static string values"); } return nodes[a.a].text; } p = edges[p].next; } fail("select options require an explicit value"); return Text {};
}
fn static_form_control() { if async_view_mode || current_owner >= 0 || collection_mode { fail("forms currently require the static default profile outside keyed rows"); } form_controls = true; }
// Async-view value controls use the existing text-event bridge, but must not
// opt the whole compilation into the static forms profile.  Keep this helper
// deliberately narrow: only controlled select/radio value changes use it.
fn async_value_form_control() { if current_owner >= 0 || collection_mode { fail("value controls are not supported inside keyed rows or collections"); } if !async_view_mode { static_form_control(); } }
fn lower_event(handler: i64, env: const Env&, instance: i64, payload: i32 = 0) -> i64 {
    let prior_payload = event_payload; event_payload = payload;
    let action_start = action_calls.len;
    var event_env = env;
    if payload != 0 {
        if collection_mode { fail("checkbox onChange is not supported in the client collection profile"); }
        let parameter = nodes[handler].aux;
        if parameter.len == 0 { fail("checkbox onChange requires a named event parameter"); }
        if lookup(env, parameter) >= 0 { fail("checkbox event parameter shadows an existing binding"); }
        bind(event_env, Binding { name: parameter, kind: PROP, value: Value { code: store("__gs_event"), typ: EVENT_TYPE } });
    }
    var list = List {}; var cursor = nodes[handler].list.head;
    while cursor >= 0 {
        let action = nodes[edges[cursor].value];
        if current_error_fallback {
            if action.kind != RESET_ACTION { fail("Errored fallback handlers may only call reset()"); }
            let instruction = instructions.len; instructions.push(Instruction { field: current_error, code: cat(store("error_epoch(s,"), number(current_error), store(")")), kind: RESET_ACTION }); append(list, instruction);
            cursor = edges[cursor].next; continue;
        }
        if action.kind == REFRESH {
            if !async_view_mode { fail("refresh(target) is only supported in the async-view profile"); }
            let target = lookup(env, action.text);
            if target < 0 || env.entries[target].kind != ASYNC_SIGNAL {
                fail("refresh(target) requires an async signal target");
            }
            let instruction = instructions.len;
            instructions.push(Instruction { field: env.entries[target].field, code: Text {}, kind: REFRESH_ACTION }); append(list, instruction);
            cursor = edges[cursor].next; continue;
        }
        if action.kind == FLUSH {
            if collection_mode { fail("event flush() is not supported in the client collection profile"); }
            if async_view_mode { fail("event flush() inside async owners is not implemented; use the host flush boundary"); }
            let instruction = instructions.len;
            instructions.push(Instruction { field: -1, code: Text {}, kind: FLUSH }); append(list, instruction);
            cursor = edges[cursor].next; continue;
        }
        if action.kind == UPDATE {
            if async_view_mode { fail("update draft blocks are not implemented in the async-view profile"); }
            let target = lookup(env, action.text);
            if target < 0 { error(cat(store("unknown update source "), action.text)); }
            let source = env.entries[target];
            if source.kind != SIGNAL || source.value.typ < RECORD_BASE || source.value.typ >= ENUM_BASE { fail("update currently requires a writable record or bounded record-list signal"); }
            let is_list = source.value.typ >= LIST_BASE;
            if is_list && (async_mode || async_view_mode || actions_mode) { fail("indexed list drafts are supported only in the default synchronous profile"); }
            let record = if is_list { RECORD_BASE + source.value.typ - LIST_BASE } else { source.value.typ };
            if is_list && record_has_nested(record) { fail("indexed list drafts do not support nested records"); }
            var draft_env = env;
            let draft_name = store("__gsx_draft");
            let draft_binding = Binding { name: action.aux, kind: PROP, value: Value { code: draft_name, typ: if is_list { source.value.typ } else { record } } };
            let shadow = lookup(draft_env, action.aux);
            if shadow >= 0 { draft_env.entries[shadow] = draft_binding; } else { bind(draft_env, draft_binding); }
            var code: u8[>..] = [];
            format(code, "        { var ", view(draft_name), ": ", view(type_name(if is_list { source.value.typ } else { record })), " = ", view(staged_read(source.field, if is_list { source.value.typ } else { record })), ";\n");
            var body = action.list.head;
            if body < 0 { fail("update block must contain a field assignment"); }
            while body >= 0 {
                let edit = nodes[edges[body].value];
                if !same(edit.text, action.aux) { fail("update blocks may only assign fields of their draft parameter"); }
                if is_list && edit.b < 0 { fail("list draft fields require an index, such as draft[index].active"); }
                if !is_list && edit.b >= 0 { fail("record drafts do not accept an index"); }
                var member = if edit.list.count > 0 { -1 } else { record_member(record, edit.aux) };
                if edit.list.count > 0 {
                    if is_list { fail("indexed collection drafts do not support nested field paths"); }
                    var path_cursor = edges[edit.list.head].next;
                    var path_type = record;
                    while path_cursor >= 0 {
                        let path_member = nodes[edges[path_cursor].value];
                        member = record_member(path_type, path_member.text);
                        path_type = nodes[member].a as i32;
                        path_cursor = edges[path_cursor].next;
                    }
                }
                if nodes[member].a != INT_TYPE && nodes[member].a != BOOL_TYPE && nodes[member].a != STRING_TYPE && (nodes[member].a < RECORD_BASE || nodes[member].a >= LIST_BASE) { fail("update leaves must be scalar or whole nested-record fields"); }
                if is_list { format(code, "            { let __gsx_index: i64 = "); let index_value = lower_expression(edit.b, draft_env); if index_value.typ != INT_TYPE { fail("list draft indexes require i64"); } code.append(view(index_value.code)); code.append("; assert(__gsx_index >= 0 && __gsx_index < "); format(code, view(draft_name), ".len);\n"); }
                in_draft = true;
                if is_list { update_index_active = true; update_draft_name = action.aux; update_index_node = edit.b; }
                let rhs = lower_expression(edit.a, draft_env);
                update_index_active = false; update_index_node = -1;
                in_draft = false;
                var draft_rhs = rhs;
                if nodes[member].a == STRING_TYPE && rhs.typ == STRING_TYPE { draft_rhs = owned(rhs); }
                if draft_rhs.typ != nodes[member].a as i32 && !(nodes[member].a == STRING_TYPE && draft_rhs.typ == OWNED_TEXT_TYPE) { error(cat(store("update field "), edit.aux, store(" requires "), type_name(nodes[member].a as i32))); }
                var target_code: u8[>..] = [];
                if is_list { format(target_code, view(draft_name), ".items[__gsx_index]"); }
                else { target_code.append(view(draft_name)); }
                if edit.list.count > 0 {
                    var target_cursor = edges[edit.list.head].next;
                    while target_cursor >= 0 { let path_member = nodes[edges[target_cursor].value]; target_code.push('.'); target_code.append(view(path_member.text)); target_cursor = edges[target_cursor].next; }
                } else { target_code.push('.'); target_code.append(view(edit.aux)); }
                if is_list { format(code, "            "); code.append(target_code); format(code, " = ", view(stored(draft_rhs)), ";\n            }\n"); }
                else { format(code, "            "); code.append(target_code); format(code, " = ", view(stored(draft_rhs)), ";\n"); }
                body = edges[body].next;
            }
            if is_list { format(code, "            assert(valid_draft_", source.field, "(", view(draft_name), "));\n"); }
            format(code, "            let next: ", view(type_name(if is_list { source.value.typ } else { record })), " = ", view(draft_name), ";\n",
                "            q.p", source.field, " = next;\n",
                "            if next != s.v", source.field, " { q.mask |= ", (1 as u64) << source.field, "; }\n",
                "            else { q.mask &= ~(", (1 as u64) << source.field, " as u64); }\n        }\n");
            let instruction = instructions.len;
            instructions.push(Instruction { field: source.field, code: store(code), kind: UPDATE }); append(list, instruction);
            cursor = edges[cursor].next; continue;
        }
        let index = lookup(event_env, action.text);
        if index >= 0 && env.entries[index].value.typ == CALLBACK_TYPE && action.flag {
            let callback = env.entries[index].value.callback; let target = bound_callbacks[callback];
            var callback_env = target.env; if lookup(callback_env, target.param) >= 0 { fail("callback parameter shadows an owner binding"); }
            var argument = Value {};
            if target.param_type == RESET_TYPE {
                if action.a >= 0 { fail("zero-argument callback does not accept an argument"); }
            } else {
                if action.a < 0 { fail("callback requires its declared argument"); }
                argument = lower_expression(action.a, event_env); if argument.typ != target.param_type && !(target.param_type == STRING_TYPE && argument.typ == OWNED_TEXT_TYPE) { fail("callback argument type does not match its fn signature"); }
                bind(callback_env, Binding { name: target.param, kind: PROP, value: argument });
            }
            var callback_code: u8[>..] = []; var body = target.body.head; var callback_step: i64 = 0;
            if target.owner >= 0 { format(callback_code, "        if ", view(owner_active(target.owner)), " {\n"); }
            while body >= 0 {
                let callback_action = nodes[edges[body].value];
                if callback_action.kind != ACTION || callback_action.flag || callback_action.a < 0 { fail("component callbacks currently support synchronous signal assignments only"); }
                let destination = lookup(callback_env, callback_action.text);
                if destination < 0 || callback_env.entries[destination].kind != SIGNAL { fail("callback may only update its owning writable signal"); }
                let entry = callback_env.entries[destination]; let local = Value { code: staged_read(entry.field, entry.value.typ), typ: entry.value.typ };
                in_event = true; var value = if target.param_type == RESET_TYPE { lower_expression(callback_action.a, callback_env) } else { lower_expression(callback_action.a, callback_env, target.param, argument) }; in_event = false;
                if value.typ == STRING_TYPE && entry.value.typ == OWNED_TEXT_TYPE { value = owned(value); }
                if value.typ != entry.value.typ { fail("callback assignment type does not match its signal"); }
                format(callback_code, "            let callback_next", entry.field, "_", callback_step, ": ", view(storage_type(entry.value.typ)), " = ", view(stored(value)), "; q.p", entry.field, " = callback_next", entry.field, "_", callback_step, "; if callback_next", entry.field, "_", callback_step, " != s.v", entry.field, " { q.mask |= ", (1 as u64) << entry.field, "; } else { q.mask &= ~(", (1 as u64) << entry.field, " as u64); }\n");
                callback_step++; body = edges[body].next;
            }
            if target.owner >= 0 { callback_code.append("        }\n"); }
            let instruction = instructions.len; instructions.push(Instruction { field: -1, code: store(callback_code), kind: CALLBACK_ACTION }); append(list, instruction);
            cursor = edges[cursor].next; continue;
        }
        if !action.flag && (index < 0 || event_env.entries[index].kind != SIGNAL) {
            hint_code("GANDR-R003", "assign only to a writable signal declared in this owner; props and derived signals are read-only"); error(cat(action.text, store(" is not a writable signal; props and memos are read-only")));
        }
        if action.flag && (index < 0 || event_env.entries[index].kind != SETTER) {
            error(cat(action.text, store(" is not a signal setter in this component")));
        }
        let entry = event_env.entries[index];
        let local = Value { code: staged_read(entry.field, entry.value.typ), typ: entry.value.typ };
        if actions_mode && !action.flag && action.a >= 0 && nodes[action.a].kind == CALL {
            if payload != 0 { fail("server actions currently require a form submit handler without an event payload"); }
            if list.count > 0 { fail("a server-action submit handler may contain only one action assignment"); }
            if edges[cursor].next >= 0 { fail("a server-action submit handler may contain only one final action assignment"); }
            let call = nodes[action.a]; let function = async_compiler::find(call.text);
            if function < 0 || !async_compiler::functions[function].mutation { fail("event calls must name a declared server action fn"); }
            if call.list.count > 4 || call.list.count != async_compiler::functions[function].public_arity { fail("server action argument count does not match its declaration"); }
            if !async_compiler::functions[function].server_only { fail("server action declarations must be server-only"); }
            let result_type = async_compiler::functions[function].result_type;
            if result_type != INT_TYPE && result_type != BOOL_TYPE { fail("the first server-action slice supports only i64 or bool results"); }
            if entry.value.typ != result_type { fail("server action result type must match its signal target"); }
            let target_slot = ensure_action_target(entry.field, entry.value.typ);
            let call_index = action_calls.len; var call_meta = ActionCall { target: target_slot, function: function, arity: call.list.count as i32, event: -1 };
            var p = call.list.head; var ai: i64 = 0;
            while p >= 0 {
                let arg = lower_expression(edges[p].value, event_env); let expected = async_compiler::functions[function].param_types[async_compiler::parameter_index(async_compiler::functions[function], ai)];
                if arg.typ != expected && !(text_value(arg) && expected == STRING_TYPE) { fail("server action argument type does not match its declaration"); }
                call_meta.args[ai] = arg; ai++; p = edges[p].next;
            }
            action_calls.push(call_meta);
            let instruction = instructions.len; instructions.push(Instruction { field: entry.field, code: Text {}, kind: SERVER_ACTION_INSTRUCTION }); append(list, instruction);
            cursor = edges[cursor].next; continue;
        }
        in_event = true;
        let value = if nodes[action.a].kind == ARRAY && entry.value.typ >= LIST_BASE {
            lower_array(action.a, event_env, RECORD_BASE + entry.value.typ - LIST_BASE)
        } else { lower_expression(action.a, event_env, action.aux, local) };
        in_event = false;
        let assignment = if entry.value.typ == OWNED_TEXT_TYPE { owned(value) } else { value };
        if assignment.typ != entry.value.typ {
            error(cat(action.text, store(if entry.value.typ == INT_TYPE { " requires an " } else { " requires a " }), type_name(entry.value.typ), store(" value")));
        }
        let instruction = instructions.len;
        instructions.push(Instruction { field: entry.field, code: stored(assignment) }); append(list, instruction);
        cursor = edges[cursor].next;
    }
    event_payload = prior_payload; let id = events.len; events.push(Event { instance: instance, instructions: list, owner: current_owner, payload: payload });
    var action_cursor = action_start; while action_cursor < action_calls.len { action_calls[action_cursor].event = id; action_cursor++; }
    return id;
}
recursive fn lower_component(name: Text, props: const Env&, depth: i64 = 0, source_pos: i64 = -1) {
    let index = component_index(name);
    if index < 0 { component_name_hint(); error(cat(store("unknown component "), name), source_pos); }
    if depth >= 32 || output_depth >= 32 { fail("recursive component expansion: maximum component depth exceeded"); }
    output_depth++;
    for i in depth { if same(component_stack[i], name) { error(cat(store("recursive component expansion: "), name)); } }
    component_stack[depth] = name;
    let component = components[index];
    var matches = component.props.count == props.count;
    var p = component.props.head;
    while p >= 0 {
        let prop = nodes[edges[p].value]; let found = lookup(props, prop.text);
        if found < 0 { matches = false; }
        else if props.entries[found].value.typ != prop.a && !(prop.a == STRING_TYPE && props.entries[found].value.typ == OWNED_TEXT_TYPE) { fail("component prop type does not match its declaration"); }
        p = edges[p].next;
    }
    if !matches { error(cat(name, store(" expects props matching its declaration"))); }
    let instance = instances.len; instances.push(Instance { name: name, props: props, parent: current_instance, branch: current_branch, loading: current_loading, errored: current_error, error_fallback: current_error_fallback });
    var env = props;
    var cursor = component.declarations.head;
    while cursor >= 0 {
        let decl = declarations[edges[cursor].value];
        if decl.kind == CALLBACK {
            if lookup(env, decl.setter) >= 0 { fail("callback parameter shadows an owner binding"); }
            var callback_env = env;
            if decl.param_type != RESET_TYPE { bind(callback_env, Binding { name: decl.setter, kind: PROP, value: Value { code: store("__callback_arg"), typ: decl.param_type } }); }
            var action = decl.body.head;
            while action >= 0 {
                let statement = nodes[edges[action].value];
                if statement.kind != ACTION || statement.flag || statement.a < 0 { fail("component callbacks currently support synchronous signal assignments only"); }
                let target = lookup(env, statement.text);
                if target < 0 || env.entries[target].kind != SIGNAL { fail("callback may only update its owning writable signal"); }
                in_event = true; var checked = if decl.param_type == RESET_TYPE { lower_expression(statement.a, callback_env) } else { lower_expression(statement.a, callback_env, decl.setter, Value { code: store("__callback_arg"), typ: decl.param_type }) }; in_event = false;
                if checked.typ == STRING_TYPE && env.entries[target].value.typ == OWNED_TEXT_TYPE { checked = owned(checked); }
                if checked.typ != env.entries[target].value.typ { fail("callback assignment type does not match its signal"); }
                action = edges[action].next;
            }
            var callback_node = -1; var known = components[index].callbacks.head;
            while known >= 0 { let candidate = edges[known].value; if same(nodes[candidate].text, decl.name) { callback_node = candidate; break; } known = edges[known].next; }
            callback_scopes.push(CallbackScope { declaration: callback_node, instance: instance, env: env, owner: current_owner });
            cursor = edges[cursor].next; continue;
        }
        if decl.kind == EFFECT {
            let trigger = lower_expression(decl.expression, env);
            if trigger.typ != INT_TYPE && trigger.typ != BOOL_TYPE && trigger.typ != OWNED_TEXT_TYPE && !(trigger.typ >= RECORD_BASE && trigger.typ < LIST_BASE) { fail("effect triggers require i64, bool, string or a declared record"); }
            in_effect_apply = true;
            var effect_env = env;
            var body: u8[>..] = []; let cleanup_start = effect_cleanup_calls.len; var cleanup_count: i64 = 0; var capture = Text {}; var capture_index: i64 = -1; var statement = decl.body.head;
            while statement >= 0 {
                let statement_node = nodes[edges[statement].value];
                if statement_node.kind == EFFECT_LET {
                    if capture.len > 0 { fail("effect cleanup local must be followed by cleanup"); }
                    if same(statement_node.text, decl.name) || lookup(effect_env, statement_node.text) >= 0 { fail("effect helper locals must not shadow component bindings or the effect parameter"); }
                    let value = lower_expression(statement_node.a, effect_env, decl.name, Value { code: store("effect_value"), typ: trigger.typ });
                    if value.typ != INT_TYPE { fail("effect cleanup handles must be i64"); }
                    capture = statement_node.text; capture_index = cleanup_count; format(body, "            let effect_capture", capture_index, "=", view(value.code), ";\n"); bind(effect_env, Binding { name: capture, kind: PROP, value: Value { code: cat(store("effect_capture"), number(capture_index)), typ: INT_TYPE } });
                } else if statement_node.kind == EFFECT_CLEANUP {
                    if capture.len == 0 || !same(capture, statement_node.text) { fail("cleanup must register the preceding effect local"); }
                    effect_cleanup_calls.push(statement_node.aux); cleanup_count++; capture = Text {}; capture_index = -1;
                } else {
                    var arguments: u8[>..] = []; var arg = statement_node.list.head; var first = true;
                    while arg >= 0 {
                        if !first { arguments.append(", "); } first = false;
                        let value = lower_expression(edges[arg].value, effect_env, decl.name, Value { code: store("effect_value"), typ: trigger.typ });
                        if async_view_mode && value.typ >= RECORD_BASE && value.typ < ENUM_BASE { fail("effect print requires a scalar or string record field"); }
                        if statement_node.kind == PRINT {
                            let temporary = cat(store("effect_argument"), number(edges[arg].value));
                            format(body, "            let ", view(temporary), " = ", view(value.code), ";\n");
                            if value.typ == OWNED_TEXT_TYPE || (async_view_mode && value.typ == STRING_TYPE) {
                                format(arguments, "av::view(", view(temporary), ")");
                            } else { arguments.append(view(temporary)); }
                        } else if value.typ == OWNED_TEXT_TYPE { format(arguments, "av::view(", view(value.code), ")"); }
                        else { arguments.append(view(value.code)); }
                        arg = edges[arg].next;
                    }
                    if statement_node.kind == PRINT { format(body, "            print(", arguments, ");\n"); }
                    else { format(body, "            ", view(effects_support_namespace), "::", view(statement_node.text), "(", arguments, ");\n"); }
                }
                statement = edges[statement].next;
            }
            if capture.len > 0 { fail("effect cleanup local must be followed by cleanup"); }
            effects.push(Effect { instance: instance, trigger: trigger, body: store(body), owner: current_owner, cleanup_start: cleanup_start, cleanup_count: cleanup_count });
            in_effect_apply = false;
            cursor = edges[cursor].next; continue;
        }
        if lookup(env, decl.name) >= 0 || (decl.setter.len > 0 && (lookup(env, decl.setter) >= 0 || same(decl.setter, decl.name))) {
            error(cat(store("duplicate binding in "), name, store(": "), decl.name));
        }
        var value = Value {}; var async_function: i64 = -1; var async_argument = Value {};
        var other_function: i64 = -1; var other_argument = Value {}; var selector = Value {};
        var initializer = decl.expression;
        if nodes[initializer].kind == TYPED { initializer = nodes[initializer].a; }
        let init = nodes[initializer];
        if async_view_mode && init.kind == CALL && async_target(initializer) >= 0 {
            if decl.kind != INFERRED { fail("async signal argument count does not match its function declaration"); }
            async_function = async_target(initializer); async_argument = async_arguments(initializer, env);
        } else if async_view_mode && init.kind == CONDITIONAL && (async_target(init.b) >= 0 || async_target(init.c) >= 0) {
            async_function = async_target(init.b); other_function = async_target(init.c);
            if async_function < 0 || other_function < 0 { fail("both conditional async branches must call defined async functions"); }
            selector = lower_expression(init.a, env);
            if selector.typ != BOOL_TYPE || selector.deps == 0 { fail("conditional async signal requires a tracked boolean selector"); }
            async_argument = async_arguments(init.b, env, true); other_argument = async_arguments(init.c, env, true);
            source_inputs(selector.deps | async_argument.deps | other_argument.deps);
            if async_compiler::functions[async_function].result_type != async_compiler::functions[other_function].result_type { fail("conditional async branches must return the same type"); }
        }
        if async_function >= 0 {
            if decl.kind != INFERRED { fail("async signal argument count does not match its function declaration"); }
            let typ = async_compiler::functions[async_function].result_type;
            if nodes[decl.expression].kind == TYPED && !same(nodes[decl.expression].text, type_name(typ)) { fail("async signal annotation does not match its function result type"); }
            value = Value { code: if typ == BOOL_TYPE { store("false") } else if typ == INT_TYPE { store("0") } else if typ == STRING_TYPE { store("av::Text{}") } else { cat(type_name(typ), store("{}")) }, typ: typ, deps: async_argument.deps | other_argument.deps | selector.deps };
        }
        if async_function < 0 { value = lower_expression(decl.expression, env); }
        if decl.kind == CONSTANT {
            if value.deps != 0 { hint_code("GANDR-R002", "use signal for a tracked value, or untrack(...) for an intentional snapshot"); fail("reactive let initializer requires signal; use untrack(...) for a constant snapshot"); }
            // Constants must be evaluated once, not inlined if they read state via untrack.
            // Scalar let snapshots use a read-only field; literal constants can be inlined.
        }
        if value.typ == STRING_TYPE && !async_view_mode { value = owned(value); }
        if fields.len >= 63 { fail("prototype supports at most 63 reactive bindings per page"); }
        let kind = if async_function >= 0 { ASYNC_SIGNAL } else if decl.kind == INFERRED { if value.deps == 0 { SIGNAL } else { MEMO } }
            else { decl.kind };
        let id = fields.len;
        fields.push(Field { instance: instance, name: decl.name, kind: kind, value: value, owner: current_owner });
        if async_function >= 0 {
            if async_signals.len >= 16 { fail("async-view supports at most sixteen async signals"); }
            async_signals.push(AsyncSignal { field: id, function: async_function, argument: async_argument, otherwise: other_function, other_argument: other_argument, selector: selector });
        }
        if async_function >= 0 || (value.deps & async_influence) != 0 { async_influence |= (1 as u64) << id; }
        bind(env, Binding { name: decl.name, kind: kind, field: id, value: value });
        if decl.setter.len > 0 { bind(env, Binding { name: decl.setter, kind: SETTER, field: id, value: value }); }
        cursor = edges[cursor].next;
    }
    let previous_component = current_component; current_component = index;
    let previous_instance = current_instance; current_instance = instance;
    let previous_lexical_instance = lexical_instance; lexical_instance = instance;
    lower_element(component.tree, env, instance, depth + 1, 0);
    for i in props.count { let value = props.entries[i].value; if value.typ == CHILDREN_TYPE && !child_slots[value.children].attached { fail("required Children must be placed exactly once; insert {children} or forward it through nested markup"); } }
    lexical_instance = previous_lexical_instance;
    current_component = previous_component; current_instance = previous_instance;
    output_depth--;
}
recursive fn lower_element(id: i64, env: const Env&, instance: i64, component_depth: i64, markup_depth: i64, code_language: i32 = 0) {
    if markup_depth > 256 { fail("markup nesting limit exceeded"); }
    let n = nodes[id];
    if n.kind == TEXT { if stream_output_mode { stream_add(StreamNode { kind: STREAM_TEXT, text: n.text, pos: n.pos }); } html_text(html_escape(n.text)); return; }
    if n.kind == FRAGMENT {
        var fragment_child = n.list.head;
        while fragment_child >= 0 { lower_element(edges[fragment_child].value, env, instance, component_depth, markup_depth + 1, code_language); fragment_child = edges[fragment_child].next; }
        return;
    }
    if n.kind == INTERPOLATION {
        if nodes[n.a].kind == NAME {
            let found = lookup(env, nodes[n.a].text);
            if found >= 0 && env.entries[found].value.typ == CHILDREN_TYPE {
                let slot = env.entries[found].value.children;
                if slot < 0 || slot >= child_slots.len { fail("invalid Children attachment"); }
                if child_slots[slot].attached { fail("Children may be placed only once; instantiate separate components for repeated output"); }
                child_slots[slot].attached = true;
                let saved = child_slots[slot];
                let previous_component = current_component; let previous_lexical_instance = lexical_instance;
                let previous_stack = component_stack;
                current_component = saved.component; lexical_instance = saved.lexical_instance;
                var p = saved.tree.head;
                while p >= 0 { lower_element(edges[p].value, saved.env, instance, saved.depth, markup_depth + 1, code_language); p = edges[p].next; }
                component_stack = previous_stack;
                current_component = previous_component; lexical_instance = previous_lexical_instance;
                return;
            }
        }
        if code_language > 0 && nodes[n.a].kind == STRING {
            var highlighted: u8[>..] = [];
            syntax::code(highlighted, view(nodes[n.a].text), code_language);
            html_text(store(highlighted)); return;
        }
        let value = lower_expression(n.a, env);
        if stream_output_mode { stream_add(StreamNode { kind: STREAM_VALUE, value: value.code, typ: value.typ, deps: value.deps, binding: bindings.len, pos: n.pos }); }
        if value.typ >= RECORD_BASE && value.typ < ENUM_BASE { fail("render a scalar record field, not an entire record/collection"); }
        let index = bindings.len; bindings.push(ViewBinding { instance: instance, kind: 0, value: value, owner: current_owner });
        html_text(cat(store("<span data-gs-text=\""), number(index), store("\">")));
        formatted(value); html_text(store("</span>")); return;
    }
    if eq(n.text, "Show") { if stream_output_mode { fail("--stream-output does not support Show; lower a static component boundary"); } if current_error >= 0 { fail("Show inside Errored is not supported in the first slice"); } lower_show(n, env, instance, component_depth, markup_depth); return; }
    if eq(n.text, "Errored") { if stream_output_mode { fail("--stream-output does not support Errored boundaries"); } lower_errored(n, env, instance, component_depth, markup_depth); return; }
    if eq(n.text, "Reveal") { lower_reveal(n, env, instance, component_depth, markup_depth); return; }
    if eq(n.text, "Loading") { lower_loading(n, env, instance, component_depth, markup_depth); return; }
    if eq(n.text, "For") { if stream_output_mode { fail("--stream-output does not support keyed lists"); } if current_error >= 0 { fail("For inside Errored is not supported in the first slice"); } lower_keyed(n, env, instance, component_depth, markup_depth); return; }
    if stream_output_mode && (eq(n.text, "Title") || eq(n.text, "Meta")) { fail("--stream-output document head integration is not implemented"); }
    if lower_head(id) { if current_error_fallback { fail("document head components inside Errored fallback are not supported"); } if current_loading >= 0 { fail("document head components inside Loading need dynamic head ownership, which is not implemented"); } if current_branch >= 0 { fail("document head components inside Show require dynamic head ownership, which is not implemented"); } if current_owner >= 0 { fail("document head components inside keyed rows need dynamic head ownership, which is not implemented"); } return; }
    if component_index(n.text) >= 0 {
        if current_error_fallback { fail("Errored fallback may contain only intrinsic HTML and error/reset expressions"); }
        let definition = components[component_index(n.text)]; var children_parameter = -1; var parameter = definition.props.head;
        while parameter >= 0 { let candidate = edges[parameter].value; if nodes[candidate].a == CHILDREN_TYPE { children_parameter = candidate; } parameter = edges[parameter].next; }
        if children_parameter < 0 && n.list.count > 0 { fail("nested component content requires a Children parameter"); }
        if children_parameter >= 0 && n.list.count == 0 { fail("component requires nested Children content; use <>...</> for an explicit empty group"); }
        var props = Env {}; var cursor = n.attrs.head;
        while cursor >= 0 {
            let attr = nodes[edges[cursor].value]; var value = Value {};
            let child = components[component_index(n.text)]; var declaration = -1; var q = child.props.head;
            while q >= 0 { let expected = nodes[edges[q].value]; if same(expected.text, attr.text) { declaration = edges[q].value; break; } q = edges[q].next; }
            if declaration >= 0 && nodes[declaration].a == CHILDREN_TYPE { fail("supply Children as nested markup, not an attribute"); }
            if declaration >= 0 && nodes[declaration].a == CALLBACK_TYPE {
                if current_owner >= 0 { fail("typed callbacks inside keyed rows are not implemented in this profile"); }
                if nodes[attr.a].kind != NAME { fail("callback props require a named local handler"); }
                let handler_name = nodes[attr.a].text; var callback = -1; var local = components[current_component].callbacks.head;
                let forwarded = lookup(env, handler_name);
                if forwarded >= 0 && env.entries[forwarded].value.typ == CALLBACK_TYPE { value = env.entries[forwarded].value; callback = value.callback; }
                while local >= 0 { let candidate = nodes[edges[local].value]; if same(candidate.text, handler_name) { callback = edges[local].value; break; } local = edges[local].next; }
                if callback < 0 { error(cat(store("unknown callback handler "), handler_name)); }
                if value.typ != CALLBACK_TYPE {
                    let declaration_node = nodes[callback]; var scope = -1; var scope_cursor = callback_scopes.len;
                    while scope_cursor > 0 { scope_cursor--; let candidate = callback_scopes[scope_cursor]; if candidate.declaration == callback && candidate.instance == lexical_instance { scope = scope_cursor; break; } }
                    if scope < 0 { fail("callback handler is not available at this component declaration"); }
                    let bound = bound_callbacks.len;
                    bound_callbacks.push(BoundCallback { name: handler_name, param: declaration_node.aux, param_type: nodes[declaration].b as i32, body: declaration_node.list, env: callback_scopes[scope].env, owner: callback_scopes[scope].owner });
                    value = Value { typ: CALLBACK_TYPE, callback: bound, callback_type: nodes[callback].b as i32 };
                }
                if value.callback_type != nodes[declaration].b as i32 { fail("callback signature does not match the component declaration"); }
            } else {
                if declaration < 0 {
                    prop_name_hint(child);
                    error_node(cat(store("unknown prop "), attr.text, store(" on "), n.text), attr);
                }
                value = lower_expression(attr.a, env);
                if value.typ != INT_TYPE && value.typ != BOOL_TYPE && value.typ < ENUM_BASE && !text_value(value) && (value.typ < RECORD_BASE || value.typ >= LIST_BASE) { fail("component props currently require i64, bool, enum, text or scalar records"); }
            }
            bind(props, Binding { name: attr.text, kind: PROP, value: value });
            cursor = edges[cursor].next;
        }
        if children_parameter >= 0 {
            if child_slots.len >= 128 { fail("page supports at most 128 Children attachments"); }
            let slot = child_slots.len;
            child_slots.push(ChildSlot { tree: n.list, env: env, component: current_component, lexical_instance: lexical_instance, depth: component_depth });
            bind(props, Binding { name: nodes[children_parameter].text, kind: PROP, value: Value { typ: CHILDREN_TYPE, children: slot } });
        }
        if stream_output_mode { let marker = stream_add(StreamNode { kind: STREAM_COMPONENT_OPEN, text: n.text, instance: instance, pos: n.pos }); let previous = stream_parent; stream_enter(marker); lower_component(n.text, props, component_depth, n.pos); stream_leave(previous); stream_add(StreamNode { kind: STREAM_COMPONENT_CLOSE, text: n.text, instance: instance, pos: n.pos }); }
        else { lower_component(n.text, props, component_depth, n.pos); } return;
    }
    if !allowed_tag(n.text) {
        if component_name_like(n.text) { component_name_hint(); error_node(cat(store("unknown component "), n.text), n); }
        error_node(cat(store("unsupported intrinsic element or unknown component "), n.text), n);
    }
    if eq(n.text, "form") { static_form_control(); }
    if eq(n.text, "select") || eq(n.text, "option") || radio_element(n) { async_value_form_control(); }
    if eq(n.text, "option") && !in_select { fail("option requires a directly enclosing controlled select"); }
    if (eq(n.text, "input") || eq(n.text, "img")) && n.list.count > 0 { fail("input cannot have children"); }
    if stream_output_mode && (n.attrs.count > 0 || !(eq(n.text, "main") || eq(n.text, "section") || eq(n.text, "h1") || eq(n.text, "p") || eq(n.text, "footer") || eq(n.text, "div"))) { fail("--stream-output supports only static main/section/h1/p/footer/div elements without attributes"); }
    let node_id = next_node_id; next_node_id++;
    let stream_marker = if stream_output_mode { stream_add(StreamNode { kind: STREAM_OPEN, tag: n.text, instance: instance, pos: n.pos }) } else { -1 };
    let stream_before = stream_parent; if stream_output_mode { stream_enter(stream_marker); }
    html_text(cat(store("<"), n.text, store(" data-gs-node=\""), number(node_id), store("\"")));
    if current_owner >= 0 {
        html_text(cat(store(" data-gs-owner=\""), number(current_owner), store("\" data-gs-generation=\"")));
        html_flush();
        format(html_code, "    format(out, s.g", current_owner / 8, ".generation[", current_owner % 8, "]);\n"); html_text(store("\""));
    }
    if current_branch >= 0 {
        html_text(cat(store(" data-gs-component=\""), number(instance), store("\" data-gs-component-generation=\"")));
        html_flush();
        format(html_code, "    format(out,s.branch_generation[", current_branch, "]);\n"); html_text(store("\""));
    }
    if current_error_fallback {
        html_text(cat(store(" data-gs-component=\""), number(instance), store("\" data-gs-component-generation=\"")));
        html_flush();
        format(html_code, "    format(out,error_epoch(s,", current_error, "));\n"); html_text(store("\""));
    }
    var cursor = n.attrs.head;
    var child_language: i32 = 0; var textarea_value: i64 = -1; var select_value: i64 = -1;
    while cursor >= 0 {
        let attr = nodes[edges[cursor].value];
        let val = nodes[attr.a];
        if eq(attr.text, "required") {
            if async_view_mode && (eq(n.text, "select") || radio_element(n)) { async_value_form_control(); }
            else { static_form_control(); }
        }
        if eq(n.text, "code") && eq(attr.text, "class") && val.kind == STRING { child_language = syntax::language_class(view(val.text)); }
        if eq(attr.text, "onClick") {
            if val.kind != HANDLER { fail("onClick requires an arrow function"); }
            let event = lower_event(attr.a, env, instance);
            html_text(cat(store(" data-gs-click=\""), number(event), store("\"")));
        } else if eq(attr.text, "onFocus") || eq(attr.text, "onBlur") {
            if !focusable_element(n) { fail("onFocus/onBlur require a static focusable input, textarea, select or button"); }
            if current_owner >= 0 || collection_mode || async_view_mode { fail("onFocus/onBlur are supported only in the static default profile"); }
            if val.kind != HANDLER || nodes[attr.a].aux.len != 0 { fail("onFocus/onBlur require a no-argument arrow handler"); }
            let event = lower_event(attr.a, env, instance);
            html_text(cat(store(if eq(attr.text, "onFocus") { " data-gs-focus=\"" } else { " data-gs-blur=\"" }), number(event), store("\"")));
        } else if eq(attr.text, "onInput") {
            if !text_element(n) || current_owner >= 0 || collection_mode { fail("onInput requires a static text/search/email/password input or textarea outside keyed rows and collections"); }
            if val.kind != HANDLER { fail("onInput requires a typed event arrow function"); }
            let event = lower_event(attr.a, env, instance, 2); html_text(cat(store(" data-gs-input=\""), number(event), store("\"")));
            // Static async owners start at generation one; branch/error lifetimes
            // already emit their serialized generation above.
            if async_view_mode && current_branch < 0 && !current_error_fallback {
                html_text(cat(store(" data-gs-component=\""), number(instance), store("\" data-gs-component-generation=\"")));
                html_flush();
                format(html_code, "    format(out, static_event_generation());\n"); html_text(store("\""));
            }
        } else if eq(attr.text, "onKeyDown") {
            if !text_element(n) { fail("onKeyDown requires a text input or textarea"); }
            if current_owner >= 0 || collection_mode || async_view_mode { fail("onKeyDown is supported only in the static default profile"); }
            if val.kind != HANDLER { fail("onKeyDown requires a typed event arrow function"); }
            let event = lower_event(attr.a, env, instance, 3);
            html_text(cat(store(" data-gs-keydown=\""), number(event), store("\"")));
        } else if eq(attr.text, "onSubmit") {
            if !eq(n.text, "form") { fail("onSubmit requires a form"); } static_form_control();
            if val.kind != HANDLER { fail("onSubmit requires a no-argument arrow handler"); }
            let event = lower_event(attr.a, env, instance); html_text(cat(store(" data-gs-submit=\""), number(event), store("\"")));
        } else if eq(attr.text, "onChange") {
            if eq(n.text, "select") || radio_element(n) {
                async_value_form_control(); if val.kind != HANDLER { fail("value onChange requires a named event arrow handler"); }
                let event = lower_event(attr.a, env, instance, 2); html_text(cat(store(" data-gs-value-change=\""), number(event), store("\"")));
                // Static async owners start at generation one, matching text
                // inputs. Branch/error nodes already emitted their generation.
                if async_view_mode && current_branch < 0 && !current_error_fallback {
                    html_text(cat(store(" data-gs-component=\""), number(instance), store("\" data-gs-component-generation=\"")));
                    html_flush();
                    format(html_code, "    format(out, static_event_generation());\n"); html_text(store("\""));
                }
                cursor = edges[cursor].next; continue;
            }
            if !checkbox_element(n) { fail("onChange requires a checkbox, radio or single select"); }
            if val.kind != HANDLER { fail("checkbox onChange requires an arrow function"); }
            let event = lower_event(attr.a, env, instance, 1);
            html_text(cat(store(" data-gs-change=\""), number(event), store("\"")));
        } else {
            if !allowed_attr(attr.text) { error(cat(store("unsupported attribute "), attr.text)); }
            if eq(attr.text, "class") && (val.kind == CLASS_MAP || val.kind == ARRAY) {
                class_tokens = [];
                html_text(store(" class=\""));
                lower_class_clause(attr.a, env, node_id);
                html_text(store("\""));
                cursor = edges[cursor].next; continue;
            }
            if eq(attr.text, "href") {
                if !eq(n.text, "a") { fail("href is supported only on a elements"); }
                if val.kind != STRING || !safe_href(val.text) {
                    fail("href requires a static fragment, root-relative, HTTP(S), or mailto URL");
                }
            }
            if eq(attr.text, "src") {
                if (!eq(n.text, "iframe") && !eq(n.text, "img")) || val.kind != STRING || !safe_href(val.text) {
                    fail("src requires an iframe or img with a static same-origin root-relative URL");
                }
                let path = view(val.text);
                if path.len < 2 || path[0] != '/' || path[1] == '/' {
                    fail("src requires an iframe or img with a static same-origin root-relative URL");
                }
            }
            if eq(attr.text, "loading") {
                var valid = val.kind == STRING && (eq(val.text, "lazy") || eq(val.text, "eager"));
                if val.kind == CONDITIONAL {
                    let yes = nodes[val.b]; let no = nodes[val.c];
                    valid = yes.kind == STRING && no.kind == STRING &&
                        (eq(yes.text, "lazy") || eq(yes.text, "eager")) &&
                        (eq(no.text, "lazy") || eq(no.text, "eager"));
                }
                if !eq(n.text, "iframe") || !valid {
                    fail("loading requires lazy/eager literals or a conditional between them on an iframe");
                }
            }
            if eq(n.text, "progress") && (eq(attr.text, "value") || eq(attr.text, "max")) {
                let numeric = lower_expression(attr.a, env);
                if numeric.typ != INT_TYPE { fail("progress value and max require an integer expression"); }
                html_text(cat(store(" "), attr.text, store("=\""))); formatted(numeric); html_text(store("\""));
                bindings.push(ViewBinding { instance: instance, kind: 1, value: numeric, node: node_id, name: attr.text, owner: current_owner });
                cursor = edges[cursor].next; continue;
            }
            if eq(attr.text, "value") && (text_element(n) || eq(n.text, "select")) {
                let value = lower_expression(attr.a, env); if !text_value(value) { fail("text control value requires string"); }
                if eq(n.text, "textarea") { textarea_value = attr.a; }
                else if eq(n.text, "select") { select_value = attr.a; }
                else { html_text(store(" value=\"")); formatted(value); html_text(store("\"")); }
                bindings.push(ViewBinding { instance: instance, kind: 3, value: value, node: node_id, name: attr.text, owner: current_owner }); cursor = edges[cursor].next; continue;
            }
            if val.kind == STRING {
                if eq(attr.text, "disabled") || eq(attr.text, "required") || eq(attr.text, "hidden") { fail("boolean attributes require a boolean, not a string"); }
                if eq(attr.text, "checked") { fail("checked requires a boolean expression on input type=\"checkbox\""); }
                html_text(cat(store(" "), attr.text, store("=\""), html_escape(val.text, true), store("\"")));
            } else {
                let value = lower_expression(attr.a, env);
                if eq(attr.text, "checked") {
                    if (!checkbox_element(n) && !radio_element(n)) || value.typ != BOOL_TYPE { fail("checked requires a boolean on checkbox or radio input"); }
                    html_flush();
                    format(html_code, "    if ", view(value.code), " { out.append(\" checked\"); }\n");
                    bindings.push(ViewBinding { instance: instance, kind: 2, value: value, node: node_id, name: attr.text, owner: current_owner });
                    cursor = edges[cursor].next; continue;
                } else if eq(attr.text, "disabled") || eq(attr.text, "required") {
                    if value.typ != BOOL_TYPE { fail("disabled requires a boolean"); }
                    html_flush();
                    format(html_code, "    if ", view(value.code), " { out.append(\" ", view(attr.text), "\"); }\n");
                } else if eq(attr.text, "hidden") {
                    if value.typ != BOOL_TYPE { fail("hidden requires a boolean"); }
                    html_flush();
                    format(html_code, "    if ", view(value.code), " { out.append(\" hidden\"); }\n");
                } else {
                    html_text(cat(store(" "), attr.text, store("=\""))); formatted(value); html_text(store("\""));
                }
                if value.typ >= RECORD_BASE && value.typ < ENUM_BASE { fail("attributes require scalar values"); }
                bindings.push(ViewBinding { instance: instance, kind: 1, value: value, node: node_id, name: attr.text, owner: current_owner });
            }
        }
        cursor = edges[cursor].next;
    }
    if eq(n.text, "option") {
        let option = option_value(n); let value = if current_select.typ == OWNED_TEXT_TYPE || (async_view_mode && current_select.typ == STRING_TYPE) { cat(store("av::view("), current_select.code, store(")")) } else { current_select.code };
        html_flush();
        format(html_code, "    if ", view(value), "==", view(quoted(option)), " {out.append(\" selected\");}\n");
    }
    let previous_select = current_select; let previous_in_select = in_select;
    if eq(n.text, "select") {
        if select_value < 0 { fail("single select requires a string value binding"); } current_select = lower_expression(select_value, env); in_select = true;
        var child = n.list.head; while child >= 0 { let item = nodes[edges[child].value]; if !(item.kind == TEXT && blank_text(item.text)) && !(item.kind == ELEMENT && eq(item.text, "option")) { fail("single select currently requires direct static option children"); } child = edges[child].next; }
    }
    html_text(store(">"));
    if textarea_value >= 0 {
        var child = n.list.head; while child >= 0 { let content = nodes[edges[child].value]; if content.kind != TEXT || !blank_text(content.text) { fail("textarea value cannot be combined with authored children"); } child = edges[child].next; }
        // The HTML parser consumes a first LF in textarea text; preserve an initial LF value.
        html_text(store("\n")); formatted(lower_expression(textarea_value, env));
    } else {
        cursor = n.list.head;
        while cursor >= 0 { lower_element(edges[cursor].value, env, instance, component_depth, markup_depth + 1, child_language); cursor = edges[cursor].next; }
    }
    if eq(n.text, "select") { current_select = previous_select; in_select = previous_in_select; }
    if !eq(n.text, "input") && !eq(n.text, "img") { html_text(cat(store("</"), n.text, store(">"))); }
    if stream_output_mode { stream_leave(stream_before); stream_add(StreamNode { kind: STREAM_CLOSE, tag: n.text, instance: instance, pos: n.pos }); }
}

recursive fn lower_keyed(n: Node, env: const Env&, instance: i64, component_depth: i64, markup_depth: i64) {
    if reveal_groups.len > 0 { fail("Reveal does not support keyed children in the first slice"); }
    if current_error >= 0 || error_boundaries.len > 0 { fail("For and Errored cannot share a page in this bounded profile"); }
    if current_loading >= 0 { fail("For inside Loading requires nested dynamic ownership, which is not implemented"); }
    if current_branch >= 0 { fail("For inside Show requires nested dynamic ownership, which is not implemented"); }
    if current_owner >= 0 { fail("nested For requires nested dynamic ownership; the first keyed slice supports sibling lists only"); }
    if n.attrs.count != 2 || n.list.count != 1 { fail("For requires each, keyed, and exactly one child block"); }
    var each: i64 = -1; var selector = Text {}; var p = n.attrs.head;
    while p >= 0 {
        let attr = nodes[edges[p].value];
        if eq(attr.text, "each") { each = attr.a; }
        else if eq(attr.text, "keyed") && nodes[attr.a].kind == NAME { selector = nodes[attr.a].text; }
        else { fail("For requires each and an explicit named keyed function"); }
        p = edges[p].next;
    }
    if each < 0 || selector.len == 0 || nodes[each].kind != NAME { fail("For each currently requires a named source collection"); }
    let source = lower_expression(each, env);
    if source.typ < LIST_BASE || source.root < 0 { fail("For each requires a scalar-record source collection"); }
    if fields[source.root].kind != SIGNAL && fields[source.root].kind != CONSTANT { fail("derived collections need reconciliation support beyond this first keyed slice"); }
    let record = RECORD_BASE + source.typ - LIST_BASE;
    var key = Text {};
    for function in key_functions {
        if !same(function.name, selector) { continue; }
        if function.record != record { fail("key function parameter does not match collection item type"); }
        let expr = nodes[function.expression];
        if expr.kind != MEMBER || nodes[expr.a].kind != NAME || !same(nodes[expr.a].text, function.param) {
            fail("key functions currently return one i64 record field directly");
        }
        let member = nodes[record_member(record, expr.text)];
        if member.a != INT_TYPE { fail("key functions must return an i64 field"); }
        key = expr.text;
    }
    if key.len == 0 { fail("For keyed requires a declared synchronous record key function"); }
    let row_block = nodes[edges[n.list.head].value];
    if row_block.kind != ROW_BLOCK { fail("For requires a named child block: { item => <Child ... /> }"); }
    let group = keyed_groups.len; keyed_groups.push(KeyedGroup { source: source, key: key, typ: record });
    for slot in LIST_CAPACITY {
        let owner = group * LIST_CAPACITY + slot; current_owner = owner;
        if fields.len >= 63 { fail("prototype supports at most 63 reactive bindings per page, including keyed row slots"); }
        let item = fields.len;
        fields.push(Field { instance: instance, name: cat(row_block.text, store("_item"), number(slot)), kind: ITEM,
            value: Value { code: cat(type_name(record), store(" {}")), typ: record }, owner: owner });
        keyed_groups[group].items[slot] = item;
        var child_env = env;
        if lookup(child_env, row_block.text) >= 0 { fail("keyed child parameter shadows an existing binding"); }
        bind(child_env, Binding { name: row_block.text, kind: PROP, value: Value { code: field_read(item, record), typ: record, deps: (1 as u64) << item, root: item } });
        let mark = html_mark();
        lower_element(row_block.a, child_env, instance, component_depth, markup_depth + 1);
        keyed_groups[group].rows[slot] = html_capture(mark);
    }
    current_owner = -1;
    html_text(cat(store("<template data-gs-list-start=\""), number(group), store("\"></template>")));
    html_flush();
    format(html_code, "    html_group", group, "(out, s);\n");
    html_text(cat(store("<template data-gs-list-end=\""), number(group), store("\"></template>")));
}

// First conditional slice: a boolean selector and exactly one static component template.
recursive fn lower_show(n: Node, env: const Env&, instance: i64, component_depth: i64, markup_depth: i64) {
    if error_boundaries.len > 0 { fail("Show and Errored cannot share a page in this bounded profile"); }
    if current_loading >= 0 { fail("Show inside Loading is not supported in the first Loading slice; put Loading in the conditional component instead"); }
    if !async_view_mode { fail("Show currently requires the async-view profile"); }
    if current_owner >= 0 { fail("Show inside keyed rows is not supported in this conditional slice"); }
    if conditional_branches.len >= 8 { fail("conditional async-view supports at most eight Show branches"); }
    if n.list.count != 1 || n.attrs.count < 1 || n.attrs.count > 2 { fail("Show requires when and exactly one component child; optional keyed must be literal true"); }
    var when: i64 = -1; var keyed = false; var p = n.attrs.head;
    while p >= 0 {
        let attr = nodes[edges[p].value];
        if eq(attr.text, "when") { when = attr.a; }
        else if eq(attr.text, "keyed") { if nodes[attr.a].kind != BOOL || nodes[attr.a].a != 1 { fail("Show keyed requires literal true; omit it for preserved children"); } keyed = true; }
        else { fail("Show requires when and exactly one component child; accepts only when and optional keyed"); }
        p = edges[p].next;
    }
    if when < 0 { fail("Show requires when"); }
    if current_branch >= 0 {
        var parent = current_branch;
        if keyed { fail("nested Show currently requires unkeyed boolean branches", n.pos); }
        while parent >= 0 {
            if conditional_branches[parent].keyed { fail("nested Show currently requires unkeyed boolean ancestors", n.pos); }
            parent = conditional_branches[parent].parent;
        }
    }
    var condition = lower_expression(when, env); let key = condition;
    if (condition.deps & async_influence) != 0 || (condition.typ != BOOL_TYPE && !(keyed && condition.typ == INT_TYPE)) { fail("Show when requires a synchronous boolean expression, or an integer with keyed"); }
    if condition.typ == INT_TYPE { condition.code = cat(store("("), condition.code, store(" != 0)")); condition.typ = BOOL_TYPE; }
    for f, i in fields { if (condition.deps & ((1 as u64) << i)) != 0 && instances[f.instance].branch >= 0 { fail("Show selectors cannot depend on conditional child state"); } }
    let child = edges[n.list.head].value;
    if nodes[child].kind != ELEMENT || component_index(nodes[child].text) < 0 { fail("Show requires one component child, such as <Panel />"); }
    let branch = conditional_branches.len; let parent_branch = current_branch;
    conditional_branches.push(ConditionalBranch { condition: condition, keyed: keyed, key: key, parent: parent_branch, first: instances.len });
    html_text(cat(store("<!--gs-branch:"), number(branch), store(":start-->")));
    let start = html_mark(); current_branch = branch;
    lower_element(child, env, instance, component_depth, markup_depth + 1);
    current_branch = parent_branch; conditional_branches[branch].end = instances.len;
    conditional_branches[branch].html = html_capture(start);
    html_flush();
    format(html_code, "    if (s.branches & ", (1 as u64) << branch, ")!=0 { branch_html(out,s,", branch, "); }\n");
    html_text(cat(store("<!--gs-branch:"), number(branch), store(":end-->")));
}

recursive fn static_fallback(id: i64, depth: i64 = 0) {
    if depth > 256 { fail("Loading fallback nesting limit exceeded"); }
    let n = nodes[id]; if n.kind == TEXT { return; }
    if n.kind != ELEMENT || !allowed_tag(n.text) { fail("Loading fallback currently requires static intrinsic HTML without components or expressions"); }
    var p = n.attrs.head;
    while p >= 0 { let attr = nodes[edges[p].value]; if nodes[attr.a].kind != STRING { fail("Loading fallback attributes currently require string literals; reactive values and handlers are not supported"); } p = edges[p].next; }
    p = n.list.head; while p >= 0 { static_fallback(edges[p].value, depth + 1); p = edges[p].next; }
}
recursive fn stream_fallback(id: i64, out: u8[>..]&, depth: i64 = 0) {
    if depth > 256 { fail("stream Loading fallback nesting limit exceeded"); }
    let n = nodes[id];
    if n.kind == TEXT { out.append(view(html_escape(n.text))); return; }
    out.append("<"); out.append(view(n.text));
    var a = n.attrs.head;
    while a >= 0 { let attr = nodes[edges[a].value]; out.append(" "); out.append(view(attr.text)); out.append("=\""); out.append(view(html_escape(nodes[attr.a].text, true))); out.append("\""); a = edges[a].next; }
    out.append(">"); var p = n.list.head; while p >= 0 { stream_fallback(edges[p].value, out, depth + 1); p = edges[p].next; }
    out.append("</"); out.append(view(n.text)); out.append(">");
}
recursive fn lower_errored(n: Node, env: const Env&, instance: i64, component_depth: i64, markup_depth: i64) {
    if conditional_branches.len > 0 || keyed_groups.len > 0 { fail("Show/For and Errored cannot share a page in this bounded profile"); }
    if !async_view_mode { fail("Errored currently requires the async-view profile"); }
    if error_boundaries.len >= 8 { fail("async-view supports at most eight static Errored boundaries"); }
    if n.attrs.count != 1 || n.list.count != 1 { fail("Errored requires fallback={Failure} and exactly one component child or direct Loading/Reveal boundary"); }
    let attr = nodes[edges[n.attrs.head].value]; if !eq(attr.text, "fallback") || nodes[attr.a].kind != NAME { fail("Errored fallback must name a typed Failure(error: FailureInfo, reset: fn()) component"); }
    let fallback_component = component_index(nodes[attr.a].text); if fallback_component < 0 { component_name_hint(); error(store("unknown Errored fallback component"), nodes[attr.a].pos); }
    let fallback_def = components[fallback_component]; if fallback_def.props.count != 2 || fallback_def.declarations.count != 0 || fallback_def.callbacks.count != 0 { fail("Errored fallback must have exactly FailureInfo and fn() parameters with no declarations, callbacks or async work"); }
    let fp = fallback_def.props.head; let first_prop = nodes[edges[fp].value]; let second_edge = edges[fp].next; let second_prop = nodes[edges[second_edge].value]; if first_prop.a != FAILURE_INFO_TYPE || second_prop.a != RESET_TYPE || !eq(second_prop.text, "reset") { fail("Errored fallback parameters must be (error: FailureInfo, reset: fn())"); }
    let child = edges[n.list.head].value; if nodes[child].kind != ELEMENT || (component_index(nodes[child].text) < 0 && !eq(nodes[child].text, "Loading") && !eq(nodes[child].text, "Reveal") && !eq(nodes[child].text, "Errored")) { fail("Errored requires one normal component child or Loading/Reveal/Errored"); }
    let parent_error = current_error; let parent_fallback = current_error_fallback; let boundary = error_boundaries.len; error_boundaries.push(ErrorBoundary { parent: parent_error, first: instances.len, branch: current_branch, loading: current_loading });
    let child_start = html_mark(); current_error = boundary; current_error_fallback = false;
    lower_element(child, env, instance, component_depth, markup_depth + 1);
    error_boundaries[boundary].end = instances.len; error_boundaries[boundary].html = html_capture(child_start);
    let fallback_start = html_mark(); current_error_fallback = true;
    var props = Env {}; bind(props, Binding { name: first_prop.text, kind: PROP, value: Value { code: cat(store("public_error(s,"), number(boundary), store(")")), typ: FAILURE_INFO_TYPE } }); bind(props, Binding { name: second_prop.text, kind: PROP, value: Value { code: store("__gs_reset_error"), typ: RESET_TYPE } });
    lower_component(nodes[attr.a].text, props, component_depth, nodes[attr.a].pos);
    current_error_fallback = parent_fallback; current_error = parent_error;
    error_boundaries[boundary].fallback = html_capture(fallback_start); error_boundaries[boundary].fallback_first = error_boundaries[boundary].end; error_boundaries[boundary].fallback_end = instances.len;
    html_flush();
    format(html_code, "    errored_range(out,s,", boundary, ");\n");
}
fn error_composition() -> bool { return error_boundaries.len > 0 && (error_boundaries[0].loading >= 0 || reveal_groups.len > 0); }
fn nested_loading() -> bool {
    for boundary in loading_boundaries { if boundary.parent >= 0 { return true; } }
    return false;
}
fn stream_descendant(index: i64, ancestor: i64) -> bool {
    var p = stream_nodes[index].parent;
    for depth in 64 {
        if p < 0 { return false; }
        if p == ancestor { return true; }
        p = stream_nodes[p].parent;
    }
    return false;
}
fn stream_boundary_deps(ancestor: i64) -> u64 {
    var mask: u64 = 0;
    for node, i in stream_nodes { if i != ancestor && stream_descendant(i, ancestor) { mask |= node.deps; } }
    return mask;
}
fn loading_ancestors(var boundary: i64) -> u64 {
    var mask: u64 = 0;
    while boundary >= 0 { mask |= (1 as u64) << boundary; boundary = loading_boundaries[boundary].parent; }
    return mask;
}
recursive fn lower_reveal(n: Node, env: const Env&, instance: i64, component_depth: i64, markup_depth: i64) {
    if stream_output_mode {
        if n.attrs.count > 1 || n.list.count < 1 || n.list.count > 8 { fail("stream Reveal requires one to eight direct Loading children"); }
        var order: i32 = REVEAL_SEQUENTIAL; var seen = false; var a = n.attrs.head;
        while a >= 0 { let attr = nodes[edges[a].value]; let value = nodes[attr.a]; if !eq(attr.text, "order") || value.kind != STRING || seen { fail("stream Reveal accepts one static order prop"); } seen = true;
            if eq(value.text, "sequential") { order = REVEAL_SEQUENTIAL; } else if eq(value.text, "together") { order = REVEAL_TOGETHER; } else if eq(value.text, "natural") { order = REVEAL_NATURAL; } else { fail("stream Reveal order must be sequential, together or natural"); } a = edges[a].next; }
        let group = stream_reveal_next; stream_reveal_next++; var slot: i32 = 0; let old_group = stream_reveal_group; let old_order = stream_reveal_order; let old_slot = stream_reveal_slot; let old_count = stream_reveal_count;
        stream_reveal_group = group; stream_reveal_order = order; stream_reveal_count = n.list.count as i32; var p = n.list.head;
        while p >= 0 { let child = edges[p].value; if nodes[child].kind != ELEMENT || !eq(nodes[child].text, "Loading") { fail("stream Reveal requires direct Loading children"); } stream_reveal_slot = slot; lower_element(child, env, instance, component_depth, markup_depth + 1); slot++; p = edges[p].next; }
        stream_reveal_group = old_group; stream_reveal_order = old_order; stream_reveal_slot = old_slot; stream_reveal_count = old_count; return;
    }
    if !async_view_mode { fail("Reveal currently requires the async-view profile"); }
    if current_owner >= 0 || keyed_groups.len > 0 { fail("Reveal does not support keyed children in the first slice"); }
    if reveal_groups.len >= 8 { fail("async-view supports at most eight Reveal groups"); }
    if n.list.count < 1 || n.list.count > 8 { fail("Reveal requires one to eight direct Loading or Reveal children"); }
    var group = RevealGroup { parent: current_reveal }; var p = n.attrs.head; var order_seen = false; var collapsed_seen = false;
    while p >= 0 {
        let attr = nodes[edges[p].value]; let value = nodes[attr.a];
        if eq(attr.text, "order") {
            if order_seen || value.kind != STRING { fail("Reveal order must be a static sequential, together or natural string"); }
            order_seen = true;
            if eq(value.text, "sequential") { group.order = REVEAL_SEQUENTIAL; }
            else if eq(value.text, "together") { group.order = REVEAL_TOGETHER; }
            else if eq(value.text, "natural") { group.order = REVEAL_NATURAL; }
            else { fail("Reveal order must be sequential, together or natural"); }
        } else if eq(attr.text, "collapsed") {
            if collapsed_seen || value.kind != BOOL { fail("Reveal collapsed must be a static boolean"); }
            collapsed_seen = true; group.collapsed = value.a != 0;
        } else { fail("Reveal accepts only order and collapsed"); }
        p = edges[p].next;
    }
    let index = reveal_groups.len; reveal_groups.push(group);
    if group.parent >= 0 {
        let slot = reveal_groups[group.parent].count;
        reveal_groups[group.parent].members[slot] = -index - 1; reveal_groups[group.parent].count++;
    }
    current_reveal = index; p = n.list.head;
    while p >= 0 {
        let child = edges[p].value;
        if nodes[child].kind != ELEMENT { fail("Reveal requires direct Loading or Reveal children"); }
        if eq(nodes[child].text, "Loading") {
            let slot = reveal_groups[index].count;
            reveal_groups[index].members[slot] = loading_boundaries.len; reveal_groups[index].count++;
            lower_loading(nodes[child], env, instance, component_depth, markup_depth + 1);
        } else if eq(nodes[child].text, "Reveal") {
            lower_reveal(nodes[child], env, instance, component_depth, markup_depth + 1);
        } else { fail("Reveal requires direct Loading or Reveal children; arbitrary component discovery is not supported"); }
        p = edges[p].next;
    }
    current_reveal = group.parent;
}
recursive fn lower_loading(n: Node, env: const Env&, instance: i64, component_depth: i64, markup_depth: i64) {
    if stream_output_mode {
        if n.attrs.count != 1 || n.list.count != 1 { fail("stream Loading requires fallback={<p>Loading...</p>} and exactly one component child"); }
        let attr = nodes[edges[n.attrs.head].value]; if !eq(attr.text, "fallback") { fail("stream Loading accepts only fallback={static HTML}"); }
        static_fallback(attr.a);
        var marker: i64 = -1;
        {
            var fallback_bytes: u8[>..] = []; stream_fallback(attr.a, fallback_bytes); let fallback = store(fallback_bytes);
            if fallback.len > 128 { fail("stream Loading fallback must fit 128 UTF-8 bytes", n.pos); }
            marker = stream_add(StreamNode { kind: STREAM_OPEN, tag: store("Loading"), fallback: fallback, instance: instance, pos: n.pos, reveal_group: stream_reveal_group, reveal_order: stream_reveal_order, reveal_slot: stream_reveal_slot, reveal_count: stream_reveal_count });
        }
        let child = edges[n.list.head].value;
        if nodes[child].kind != ELEMENT || component_index(nodes[child].text) < 0 { fail("stream Loading requires one component child"); }
        let previous = stream_parent; stream_enter(marker); lower_element(child, env, instance, component_depth, markup_depth + 1); stream_leave(previous);
        // Initial boundary release is driven by compiler-known async fields.
        // Nested Loading scopes have no independent stream lifetime yet.
        for node, i in stream_nodes { if i != marker && stream_descendant(i, marker) && eq(node.tag, "Loading") { fail("nested Loading boundaries are not supported in stream-output"); } }
        stream_nodes[marker].deps = stream_boundary_deps(marker);
        stream_add(StreamNode { kind: STREAM_CLOSE, tag: store("Loading"), instance: instance, pos: n.pos }); return;
    }
    if !async_view_mode { fail("Loading currently requires the async-view profile"); }
    if current_owner >= 0 { fail("Loading inside keyed rows is not supported in the first Loading slice"); }
    if loading_boundaries.len >= 16 { fail("async-view supports at most sixteen Loading boundaries"); }
    if n.attrs.count != 1 || n.list.count != 1 { fail("Loading requires fallback={<p>Loading...</p>} and exactly one component child or direct Loading/Reveal/Errored boundary; on/reset props are not supported yet"); }
    let attr = nodes[edges[n.attrs.head].value]; if !eq(attr.text, "fallback") { fail("Loading currently accepts only fallback={static HTML}"); }
    static_fallback(attr.a);
    let child = edges[n.list.head].value;
    if nodes[child].kind != ELEMENT || (component_index(nodes[child].text) < 0 && !eq(nodes[child].text, "Loading") && !eq(nodes[child].text, "Reveal") && !eq(nodes[child].text, "Errored")) { fail("Loading requires one component child or a direct Loading/Reveal/Errored boundary"); }
    let fallback_start = html_mark(); lower_element(attr.a, env, instance, component_depth, markup_depth + 1);
    let fallback = html_capture(fallback_start);
    let boundary = loading_boundaries.len;
    loading_boundaries.push(LoadingBoundary { first: instances.len, branch: current_branch, parent: current_loading, fallback: fallback, errored: current_error });
    let start = html_mark(); current_loading = boundary;
    let enclosing_reveal = current_reveal; current_reveal = -1;
    lower_element(child, env, instance, component_depth, markup_depth + 1);
    current_reveal = enclosing_reveal;
    current_loading = loading_boundaries[boundary].parent; loading_boundaries[boundary].end = instances.len;
    loading_boundaries[boundary].html = html_capture(start);
    if (loading_dependencies(boundary) & async_influence & ~loading_fields(boundary)) != 0 { fail("Loading currently requires async values owned by its child; move the async signal into that component"); }
    // Reserve range IDs after Show discovery has completed; no DOM policy lives in JS.
    html_flush();
    format(html_code, "    loading_range(out,s,", boundary, ");\n");
}
