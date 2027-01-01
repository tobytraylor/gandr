// Experimental client-only collection emitter. Uses the same GSX AST/parser;
// row templates are emitted once, independent of collection capacity/count.
namespace gs;
import std;
import common;
import lower;
import collection_async;
import async;

fn collection_helper(name: Text) -> Text {
    return if collection_async_mode { cat(async_compiler::support_namespace, store("::"), name) } else { name };
}

struct CollectionEvent { handler: i64, env: Env, row: bool, node: i64 = -1, actions: List = List {}, error_reset: bool = false }
struct CollectionEventHook { event: i64, edge: i64, hook: i64 }
struct CollectionCallback { name: Text, param: Text, body: List, param_type: i32, result_type: i32, pos: i64 = -1 }
struct CollectionBinding { expression: i64, env: Env, row: bool, node: i64, attribute: Text, path: Text, tag: Text, async_kind: i32 = 0 }
var collection_events:          CollectionEvent[>..]     = [];
var collection_event_hooks:     CollectionEventHook[>..] = [];
var collection_callbacks:       CollectionCallback[>..]  = [];
var collection_callback_stack:  i64[>..]                 = [];
var collection_callback_budget: i64                      = 0;
// Synthetic captures are emitted immediately before an expanded callback
// body.  They make a callback argument a single generated local, so a body
// that crosses flush() never reevaluates the call-site expression.
const COLLECTION_CALLBACK_CAPTURE: i32 = 10001;
var collection_callback_capture_next: i64                    = 0;
var collection_bindings:              CollectionBinding[>..] = [];
var collection_node:                  i64                    = 0;
var collection_for:                   i64                    = -1;
var collection_decl:                  i64                    = -1;
var collection_record:                i32                    = -1;
var collection_key:                   Text                   = Text {};
var collection_row:                   i64                    = -1;
var collection_env = Env {};
var collection_sources:    List = List {};
var collection_input_node: i64  = -1;
var collection_input_slot: i64  = -1;

// Negative Binding.field values identify template-local fields. Root source
// declaration ids remain nonnegative and are never used as local mask bits.
struct CollectionLocal { expression: i64, env: Env, typ: i32, derived: bool, deps: u64, props: bool, async: bool = false, async_dependent: bool = false }
// Root selected record/field projections are read-only. Their
// generated value is refreshed after the committed collection/index snapshot;
// the previous value is retained for ordinary binding comparisons.
struct CollectionRootMemo { name: Text, index: Text, field: Text, typ: i32 }
var collection_locals:              CollectionLocal[>..]    = [];
var collection_root_memos:          CollectionRootMemo[>..] = [];
var collection_async_function:      i64                     = -1;
var collection_async_local:         i64                     = -1;
var collection_async_name:          Text                    = Text {};
var collection_async_argument:      Text                    = Text {};
var collection_async_loading_depth: i64                     = 0;
var collection_error_depth:         i64                     = 0;
var collection_error_fallback:      bool                    = false;
var collection_error_name:          Text                    = Text {};
var collection_error_reset:         Text                    = Text {};
var collection_error_handled:       bool                    = false;

fn collection_error_binding_kind(id: i64, env: const Env&) -> i32 {
    let n = nodes[id]; if n.kind != MEMBER || nodes[n.a].kind != NAME || !collection_error_fallback || !same(nodes[n.a].text, collection_error_name) { return 0; }
    if same(n.text, store("category")) { return 6; } if same(n.text, store("code")) { return 7; } if same(n.text, store("message")) { return 8; }
    error_node(store("Errored fallback exposes only FailureInfo category, code and message"), n); return 0;
}

recursive fn collection_validate_error_tree(id: i64, env: const Env&, depth: i64 = 0) {
    if depth > 32 { error_node(store("Errored fallback exceeds 32 levels"), nodes[id]); return; }
    let n = nodes[id];
    if n.kind == TEXT { return; }
    if n.kind == INTERPOLATION {
        if collection_error_binding_kind(n.a, env) == 0 { error_node(store("Errored fallback text may only read FailureInfo category, code or message"), n); }
        return;
    }
    if n.kind != ELEMENT || !allowed_tag(n.text) { error_node(store("Errored fallback must be a pure intrinsic tree"), n); return; }
    var p = n.attrs.head;
    while p >= 0 {
        let attr = nodes[edges[p].value]; let value = nodes[attr.a];
        if eq(attr.text, "data-gx-error-generation") { error_node(store("Errored owns data-gx-error-generation"), attr); }
        if eq(attr.text, "onClick") {
            if value.kind != HANDLER || value.list.count != 1 { error_node(store("Errored fallback onClick may only call reset()"), attr); }
            let action = nodes[edges[value.list.head].value];
            if action.kind != RESET_ACTION || !same(action.text, collection_error_reset) { error_node(store("Errored fallback onClick may only call reset()"), attr); }
        } else if value.kind != STRING { error_node(store("Errored fallback attributes must be static"), attr); }
        p = edges[p].next;
    }
    var child = n.list.head;
    while child >= 0 { collection_validate_error_tree(edges[child].value, env, depth + 1); child = edges[child].next; }
}

fn collection_async_next_path(path: Text) -> Text {
    var raw: u8[>..] = []; raw.append(view(path)); var last: i64 = -1;
    for c, i in raw { if c == '/' { last = i; } }
    let start = last + 1; let value, ok = parse_int(raw[start..]); if !ok { return cat(path, store("/1")); }
    var prefix: u8[>..] = []; if last >= 0 { prefix.append(raw[..start]); }
    format(prefix, value + 1); return store(prefix);
}
struct CollectionRowCleanup { fields: Text, setup: Text, call: Text }
struct CollectionRowEffect { expression: i64, env: Env, typ: i32, helper: Text, cleanup_start: i64, cleanup_count: i64, async_dependent: bool = false }
struct CollectionRowSetupCleanup { fields: Text, call: Text }
// Row lifecycle hooks are lowered once per static template site. Queue entries
// retain only compiled ids plus row slot/generation, never borrowed row/event
// values; owned setup captures live in generation-qualified cleanup storage.
struct CollectionRowHook { body: Text, kind: i32, initial: bool, required: i64 = 0, reads_async: bool = false }
struct CollectionNestedHook { parent: i64, edge: i64, hook: i64 }
var collection_row_effects:        CollectionRowEffect[>..]       = [];
var collection_row_cleanups:       CollectionRowCleanup[>..]      = [];
var collection_row_setup_cleanups: CollectionRowSetupCleanup[>..] = [];
var collection_row_hooks:          CollectionRowHook[>..]         = [];
var collection_nested_hooks:       CollectionNestedHook[>..]      = [];

fn collection_reserve_nested(body: List, parent: i64, site: const Node&) {
    var edge = body.head;
    while edge >= 0 {
        let statement = nodes[edges[edge].value];
        if statement.kind == ON_FLUSH || statement.kind == ON_SETTLED {
            if collection_row_hooks.len >= 16 { error_node(store("at most 16 row lifecycle sites are supported per template"), if statement.pos >= 0 { statement } else { site }); }
            if parent >= 0 { collection_row_hooks[parent].required++; }
            let child = collection_row_hooks.len;
            collection_row_hooks.push(CollectionRowHook { body: Text {}, kind: statement.kind, initial: false });
            collection_nested_hooks.push(CollectionNestedHook { parent: parent, edge: edge, hook: child });
        }
        edge = edges[edge].next;
    }
}

fn collection_actions_have_callback(body: List, env: const Env&) -> bool {
    var edge = body.head;
    while edge >= 0 { let n = nodes[edges[edge].value]; if n.kind == ACTION && n.flag { let binding = lookup(env, n.text); if binding >= 0 && env.entries[binding].value.typ == CALLBACK_TYPE { return true; } } edge = edges[edge].next; }
    return false;
}
recursive fn collection_clone_callback_node(id: i64, parameter: Text, capture: Text, depth: i64 = 0) -> i64 {
    let source = nodes[id];
    if depth > 128 { error_node(store("row callback expression depth exceeded"), source); }
    if source.kind == UPDATE || source.kind == ON_FLUSH || source.kind == ON_SETTLED { error_node(store("typed row callback bodies may not contain collection updates or lifecycle hooks"), source); }
    if source.kind == ACTION && !source.flag && same(source.text, parameter) { error_node(store("row callback parameters are read-only"), source); }
    var clone = source;
    if source.kind == NAME && same(source.text, parameter) { clone.text = capture; return node(clone); }
    if source.kind == TYPED || source.kind == UNTRACK || source.kind == UNARY { clone.a = collection_clone_callback_node(source.a, parameter, capture, depth + 1); }
    else if source.kind == BINARY || source.kind == INDEX { clone.a = collection_clone_callback_node(source.a, parameter, capture, depth + 1); clone.b = collection_clone_callback_node(source.b, parameter, capture, depth + 1); }
    else if source.kind == CONDITIONAL { clone.a = collection_clone_callback_node(source.a, parameter, capture, depth + 1); clone.b = collection_clone_callback_node(source.b, parameter, capture, depth + 1); clone.c = collection_clone_callback_node(source.c, parameter, capture, depth + 1); }
    else if source.kind == MEMBER { clone.a = collection_clone_callback_node(source.a, parameter, capture, depth + 1); }
    else if source.kind == CALL {
        var args = List {}; var edge = source.list.head;
        while edge >= 0 { append(args, collection_clone_callback_node(edges[edge].value, parameter, capture, depth + 1)); edge = edges[edge].next; }
        clone.list = args;
    } else if source.kind == ACTION || source.kind == FLUSH_SCOPE {
        if source.a >= 0 { clone.a = collection_clone_callback_node(source.a, parameter, capture, depth + 1); }
        if source.kind == FLUSH_SCOPE && source.list.count > 0 {
            var nested = List {}; var edge = source.list.head;
            while edge >= 0 { append(nested, collection_clone_callback_node(edges[edge].value, parameter, capture, depth + 1)); edge = edges[edge].next; }
            clone.list = nested;
        }
    }
    return node(clone);
}
fn collection_clone_callback_body(body: List, parameter: Text, capture: Text) -> List {
    var result = List {}; var edge = body.head;
    while edge >= 0 { append(result, collection_clone_callback_node(edges[edge].value, parameter, capture)); edge = edges[edge].next; }
    return result;
}
recursive fn collection_expand_actions(out: List&, body: List, env: Env&, depth: i64 = 0, event_capture: bool = true) {
    if depth > 32 && body.head >= 0 { error_node(store("row callback expansion depth exceeded"), nodes[edges[body.head].value]); }
    var edge = body.head;
    while edge >= 0 {
        let action = edges[edge].value; let n = nodes[action];
        if n.kind == ACTION && n.flag {
            let binding = lookup(env, n.text);
            if binding >= 0 && env.entries[binding].value.typ == CALLBACK_TYPE {
                let callback_id = env.entries[binding].value.callback;
                if callback_id < 0 || callback_id >= collection_callbacks.len { error_node(store("unknown row callback"), n); }
                for active in collection_callback_stack { if active == callback_id { error_node(store("recursive row callbacks are not supported"), n); } }
                let callback = collection_callbacks[callback_id];
                if callback.result_type != RESET_TYPE || (callback.param_type != RESET_TYPE && callback.param_type != INT_TYPE && callback.param_type != BOOL_TYPE) { error_node(store("row callbacks support only void, i64 or bool parameters"), n); }
                if callback.param_type == RESET_TYPE && n.a >= 0 { callback_arity_error(n.text, 0, 1, n); }
                if callback.param_type != RESET_TYPE && n.a < 0 { callback_arity_error(n.text, 1, 0, n); }
                var callback_body = callback.body;
                if callback.param_type != RESET_TYPE {
                    if collection_async_mode { error_node(store("typed row callbacks require synchronous collection rows"), n); }
                    if !event_capture { error_node(store("typed row callback arguments are only supported in event handlers"), n); }
                    let argument_type = collection_type(n.a, env);
                    if argument_type != callback.param_type { expected_type_error("row callback argument type does not match its fn signature", n.text, callback.param_type, argument_type, nodes[n.a]); }
                    var callback_statement = callback.body.head;
                    while callback_statement >= 0 {
                        let callback_node = nodes[edges[callback_statement].value];
                        if callback_node.kind == UPDATE || callback_node.kind == ON_FLUSH || callback_node.kind == ON_SETTLED { error_node(store("typed row callback bodies may not contain collection updates or lifecycle hooks"), callback_node); }
                        callback_statement = edges[callback_statement].next;
                    }
                    var capture = cat(store("__gsx_collection_callback_arg_"), number(collection_callback_capture_next)); collection_callback_capture_next++;
                    while lookup(env, capture) >= 0 { capture = cat(store("__gsx_collection_callback_arg_"), number(collection_callback_capture_next)); collection_callback_capture_next++; }
                    bind(env, Binding { name: capture, kind: CONSTANT, value: Value { code: capture, typ: callback.param_type } });
                    append(out, node(Node { kind: COLLECTION_CALLBACK_CAPTURE, text: capture, a: n.a, b: callback.param_type, pos: n.pos, file: n.file, source_text: n.source_text }));
                    callback_body = collection_clone_callback_body(callback.body, callback.param, capture);
                }
                if depth >= 32 { error_node(store("row callback expansion depth exceeded"), n); }
                collection_callback_stack.push(callback_id);
                collection_expand_actions(out, callback_body, env, depth + 1, event_capture);
                collection_callback_stack.pop();
                edge = edges[edge].next; continue;
            }
        }
        collection_callback_budget++;
        if collection_callback_budget > 4096 { error_node(store("row callback expansion exceeds 4096 actions"), n); }
        append(out, action); edge = edges[edge].next;
    }
}

recursive fn collection_hook_body(body: List, env: const Env&, site: const Node&, message: Text, setup: bool = false, hook_id: i64 = -1) -> Text {
    let first_child = collection_row_hooks.len;
    collection_reserve_nested(body, hook_id, site);
    let direct_children_end = collection_row_hooks.len;
    var child = first_child;
    while child < direct_children_end {
        var edge_id: i64 = -1;
        for mapping in collection_nested_hooks { if mapping.hook == child { edge_id = mapping.edge; break; } }
        if edge_id >= 0 {
            let nested_node = nodes[edges[edge_id].value];
            let child_body = collection_hook_body(nested_node.list, env, site, if nested_node.kind == ON_SETTLED { store("flush() is not allowed inside row onSettled; its writes join the current flush continuation") } else { store("row onFlush callback bodies support only scalar local assignments without nested flush scopes") }, false, child);
            collection_row_hooks[child].body = child_body;
        }
        child++;
    }
    var out:     u8[>..] = []; var action = body.head;
    var capture: Text    = Text {}; var capture_code: Text = Text {}; var capture_type: i32 = INT_TYPE;
    while action >= 0 {
        let statement = nodes[edges[action].value];
        let at_node = if statement.pos >= 0 { statement } else { site };
        if setup && statement.kind == EFFECT_LET {
            if capture.len > 0 { error_node(store("row onSettled cleanup local must be followed by cleanup"), at_node); }
            if lookup(env, statement.text) >= 0 { error_node(store("row onSettled cleanup local shadows a binding"), at_node); }
            let value_node = nodes[statement.a]; var value_type = if statement.b >= 0 { statement.b as i32 } else { INT_TYPE };
            if value_node.kind != CALL { error_node(store("row onSettled cleanup locals must be initialized by a helper call"), at_node); }
            if value_node.list.count > 4 { error_node(store("row onSettled cleanup helper calls support at most four scalar arguments"), at_node); }
            var args: u8[>..] = []; var arg = value_node.list.head; var first = true;
            while arg >= 0 { if !first { args.append(","); } first = false; let arg_node = nodes[edges[arg].value]; let arg_type = collection_type(edges[arg].value, env); if arg_type != INT_TYPE && arg_type != BOOL_TYPE { error_node(store("row onSettled cleanup helper arguments support only i64 or bool"), arg_node); } let ignored_deps, ignored_props = collection_local_deps(edges[arg].value, env); args.append(view(collection_expr(edges[arg].value, env))); arg = edges[arg].next; }
            if value_type != INT_TYPE && value_type != BOOL_TYPE { error_node(store("row onSettled cleanup handles support only i64 or bool"), at_node); }
            capture = statement.text; capture_type = value_type; capture_code = cat(collection_helper(value_node.text), store("("), store(args), store(")"));
            format(out, "let __gsx_row_setup_capture_", collection_row_setup_cleanups.len, " = ", view(capture_code), ";\n");
            action = edges[action].next; continue;
        }
        if setup && statement.kind == EFFECT_CLEANUP {
            if capture.len == 0 || !same(capture, statement.text) { error_node(store("row onSettled cleanup must register the preceding local"), at_node); }
            if collection_row_setup_cleanups.len >= 63 { error_node(store("at most 63 row onSettled cleanup registrations are supported per template"), at_node); }
            let cleanup_id = collection_row_setup_cleanups.len; var fields: u8[>..] = [];
            format(fields, "h", cleanup_id, ":", if capture_type == BOOL_TYPE { "bool=false" } else { "i64=0" }, ",active", cleanup_id, ":bool=false,");
            var call_args: u8[>..] = []; var arg = statement.list.head; var first = true; var arg_index: i64 = 0;
            while arg >= 0 {
                if first { first = false; arg = edges[arg].next; continue; }
                let argument_node = nodes[edges[arg].value]; let argument_type = collection_type(edges[arg].value, env);
                if arg_index >= 4 { error_node(store("row onSettled cleanup supports at most four scalar arguments"), argument_node); }
                if argument_type != INT_TYPE && argument_type != BOOL_TYPE { error_node(store("row onSettled cleanup arguments support only i64 or bool"), argument_node); }
                let ignored_deps, ignored_props = collection_local_deps(edges[arg].value, env);
                if call_args.len > 0 { call_args.append(","); }
                format(fields, "a", cleanup_id, "_", arg_index, ":", if argument_type == BOOL_TYPE { "bool=false" } else { "i64=0" }, ",");
                format(out, "__gsx_row_setup[slot].a", cleanup_id, "_", arg_index, "=", view(collection_expr(edges[arg].value, env)), ";\n");
                format(call_args, "__gsx_setup_saved.a", cleanup_id, "_", arg_index); arg_index++; arg = edges[arg].next;
            }
            let call = cat(collection_helper(statement.aux), store("(__gsx_setup_saved.h"), number(cleanup_id), if call_args.len > 0 { store(",") } else { Text {} }, store(call_args), store(");"));
            collection_row_setup_cleanups.push(CollectionRowSetupCleanup { fields: store(fields), call: call });
            format(out, "__gsx_row_setup[slot].h", cleanup_id, "=__gsx_row_setup_capture_", cleanup_id, "; __gsx_row_setup[slot].active", cleanup_id, "=true; if disposed { __gsx_cleanup_row_setup(slot); return false; }\n");
            capture = Text {}; capture_code = Text {}; action = edges[action].next; continue;
        }
        if setup && capture.len > 0 { error_node(store("row onSettled cleanup local must be followed by cleanup"), at_node); }
        if statement.kind == ON_FLUSH || statement.kind == ON_SETTLED {
            var child_id: i64 = -1;
            for mapping in collection_nested_hooks { if mapping.parent == hook_id && mapping.edge == action { child_id = mapping.hook; break; } }
            if child_id < 0 { error_node(store("internal nested row lifecycle registration mismatch"), at_node); }
            format(out, "if !__gsx_enqueue_reserved_row_hook(", if statement.kind == ON_FLUSH { 1 } else { 2 }, ",", child_id, ",slot,generation) { return false; }\n");
            action = edges[action].next; continue;
        }
        if statement.kind == FLUSH || statement.kind == FLUSH_SCOPE || (statement.kind == ACTION && statement.a >= 0 && nodes[statement.a].kind == FLUSH_SCOPE) {
            error_node(message, at_node);
        }
        if statement.kind != ACTION || statement.flag || statement.a < 0 {
            error_node(message, at_node);
        }
        let target = lookup(env, statement.text);
        if target < 0 || !collection_is_writable_local(env.entries[target]) {
            error_node(store("row lifecycle callbacks may only update a writable row-local signal"), at_node);
        }
        let binding = env.entries[target]; let typ = collection_type(statement.a, env);
        if collection_async_mode && collection_async_uses(statement.a, env) && hook_id >= 0 { collection_row_hooks[hook_id].reads_async = true; if collection_row_hooks[hook_id].kind == ON_FLUSH { error_node(store("async row onFlush bodies may not read the async result"), at_node); } }
        if typ != binding.value.typ { expected_type_error("row lifecycle assignment type does not match its local signal", statement.text, binding.value.typ, typ, at_node); }
        let ignored_deps, ignored_props = collection_local_deps(statement.a, env);
        collection_assign(out, binding, statement.text, collection_expr(statement.a, env));
        action = edges[action].next;
    }
    if capture.len > 0 { error_node(store("row onSettled cleanup local must be followed by cleanup"), site); }
    return store(out);
}
fn collection_scalar_annotation(annotation: const Node&) -> i32 {
    if eq(annotation.text, "bool") { return BOOL_TYPE; }
    if eq(annotation.text, "string") { return STRING_TYPE; }
    return INT_TYPE;
}
fn collection_effect_has_cleanup(decl: const Decl) -> bool {
    var at = decl.body.head;
    while at >= 0 { let kind = nodes[edges[at].value].kind; if kind == EFFECT_LET || kind == EFFECT_CLEANUP { return true; } at = edges[at].next; }
    return false;
}
fn collection_is_local(b: const Binding&) -> bool { return b.field < 0 && (b.kind == SIGNAL || b.kind == MEMO || (b.kind == PROP && (b.value.typ == INT_TYPE || b.value.typ == BOOL_TYPE))); }
fn collection_is_writable_local(b: const Binding&) -> bool { return b.field < 0 && b.kind == SIGNAL; }
fn collection_type(id: i64, env: const Env&) -> i32 {
    var values = env;
    for &b in values.entries[..values.count] { if b.kind == SIGNAL || b.kind == MEMO { b.kind = PROP; } }
    // The shared type checker uses serialized signal addresses for STAGED.
    // Collections only need its type, so normalize the compiler-made target
    // read of a compound assignment without mutating the authored AST.
    var expression = id; var n = nodes[id];
    if n.kind == STAGED { n.kind = NAME; expression = node(n); }
    else if n.kind == BINARY && nodes[n.a].kind == STAGED {
        var target = nodes[n.a]; target.kind = NAME; n.a = node(target); expression = node(n);
    }
    return lower_expression(expression, values).typ;
}
recursive fn collection_local_deps(id: i64, env: const Env&, track: bool = true, depth: i64 = 0) -> u64, bool {
    let n = nodes[id]; if depth > 128 { error_node(store("row-local expression depth exceeded"), n); }
    if n.kind == NUM || n.kind == BOOL { return 0, false; }
    if n.kind == TYPED || n.kind == UNARY { return collection_local_deps(n.a, env, track, depth + 1); }
    if n.kind == UNTRACK { return collection_local_deps(n.a, env, false, depth + 1); }
    if n.kind == NAME || n.kind == READ || n.kind == STAGED {
        let at = lookup(env, n.text);
        if at < 0 { error_node(cat(store("unknown row-local binding "), n.text), n); return 0, false; }
        let b = env.entries[at];
        if b.value.typ != INT_TYPE && b.value.typ != BOOL_TYPE { error_node(store("row-local expressions require i64/bool values or scalar record fields"), n); }
        return if track && collection_is_local(b) { (1 as u64) << (-b.field - 1) } else { 0 }, track && (b.kind == PROP || (b.kind == MEMO && b.field >= 0));
    }
    if n.kind == MEMBER && nodes[n.a].kind == NAME {
        let at = lookup(env, nodes[n.a].text);
        if at < 0 || (env.entries[at].kind != PROP && !(env.entries[at].kind == MEMO && env.entries[at].field >= 0)) { error_node(store("row-local record reads require a live item prop or selected projection"), n); return 0, false; }
        let typ = collection_type(id, env);
        if typ != INT_TYPE && typ != BOOL_TYPE { error_node(store("row-local expressions support only i64/bool record fields"), n); }
        return 0, track;
    }
    if n.kind == BINARY {
        let a, pa = collection_local_deps(n.a, env, track, depth + 1); let b, pb = collection_local_deps(n.b, env, track, depth + 1); return a | b, pa || pb;
    }
    if n.kind == CONDITIONAL {
        let a, pa = collection_local_deps(n.a, env, track, depth + 1); let b, pb = collection_local_deps(n.b, env, track, depth + 1); let c, pc = collection_local_deps(n.c, env, track, depth + 1); return a | b | c, pa || pb || pc;
    }
    error_node(store("row-local expressions require pure scalar reads and operators; helpers, resources and async calls are not supported"), n); return 0, false;
}
fn collection_bind_locals(child: const Component&, env: Env&, row: bool, origin: const Node&) {
    if row {
        var callbacks = child.declarations.head;
        while callbacks >= 0 {
            let callback_decl = declarations[edges[callbacks].value];
            if callback_decl.kind == CALLBACK {
                var callback_node: i64 = -1; var known = child.callbacks.head;
                while known >= 0 { let candidate = nodes[edges[known].value]; if same(candidate.text, callback_decl.name) { callback_node = edges[known].value; break; } known = edges[known].next; }
                let callback_pos = if callback_node >= 0 { nodes[callback_node].pos } else { origin.pos };
                let result_type = if callback_node >= 0 { nodes[callback_node].c as i32 } else { RESET_TYPE };
                if (callback_decl.param_type != RESET_TYPE && callback_decl.param_type != INT_TYPE && callback_decl.param_type != BOOL_TYPE) || result_type != RESET_TYPE { error_node(store("row callbacks support only void, i64 or bool parameters"), if callback_node >= 0 { nodes[callback_node] } else { origin }); }
                if lookup(env, callback_decl.name) >= 0 { error_node(store("row callback shadows an existing binding"), if callback_node >= 0 { nodes[callback_node] } else { origin }); }
                let callback_id = collection_callbacks.len;
                collection_callbacks.push(CollectionCallback { name: callback_decl.name, param: callback_decl.setter, body: callback_decl.body, param_type: callback_decl.param_type, result_type: result_type, pos: callback_pos });
                bind(env, Binding { name: callback_decl.name, kind: CONSTANT, value: Value { typ: CALLBACK_TYPE, callback: callback_id } });
            }
            callbacks = edges[callbacks].next;
        }
    }
    var at = child.declarations.head;
    while at >= 0 {
        let d = declarations[edges[at].value];
        if d.kind == CALLBACK { if !row { error_node(store("local row callbacks are only supported inside a For row component"), origin); } at = edges[at].next; continue; }
        if d.kind == ON_SETTLED {
            var site = nodes[child.tree]; if d.name_pos >= 0 { site.pos = d.name_pos; }
            if !row { error_node(store("collection onSettled is only supported inside a For row component"), site); }
            if collection_row_hooks.len >= 16 { error_node(store("at most 16 row lifecycle sites are supported per template"), site); }
            var expanded = d.body;
            if collection_actions_have_callback(d.body, env) { expanded = List {}; collection_callback_budget = 0; collection_callback_stack.clear(); collection_expand_actions(expanded, d.body, env, 0, false); }
            let hook = collection_row_hooks.len; collection_row_hooks.push(CollectionRowHook { body: Text {}, kind: ON_SETTLED, initial: true });
            let body = collection_hook_body(expanded, env, site, store("flush() is not allowed inside row onSettled setup; its writes join the current flush continuation"), true, hook);
            collection_row_hooks[hook].body = body; at = edges[at].next; continue;
        }
        if d.kind == ON_FLUSH { error_node(store("collection onFlush is only supported as a row event handler"), nodes[child.tree]); at = edges[at].next; continue; }
        if d.kind == EFFECT {
            if !row { error_node(store("collection row effects are only supported inside a For row component"), origin); at = edges[at].next; continue; }
            if nodes[d.expression].kind != NAME { error_node(store("row effects require a direct local scalar trigger"), nodes[d.expression]); at = edges[at].next; continue; }
            let trigger_type = collection_type(d.expression, env);
            if trigger_type != INT_TYPE && trigger_type != BOOL_TYPE { error_node(store("row effects support only i64 or bool local triggers"), nodes[d.expression]); at = edges[at].next; continue; }
            let deps, props = collection_local_deps(d.expression, env);
            if deps == 0 { error_node(store("row effects require a row-local signal or memo trigger"), nodes[d.expression]); at = edges[at].next; continue; }
            if collection_row_effects.len >= 63 { error_node(store("at most 63 row effects are supported per collection template"), nodes[d.expression]); at = edges[at].next; continue; }
            let cleanup_start = collection_row_cleanups.len; let effect_id = collection_row_effects.len; let effect_value_name = cat(store("__gsx_row_effect_value_"), number(effect_id)); var cleanup_count: i64 = 0; var capture = Text {}; var capture_code = Text {}; var capture_type: i32 = INT_TYPE; var body_helper = Text {};
            var effect_env = env; let parameter = Binding { name: d.name, kind: CONSTANT, value: Value { code: effect_value_name, typ: trigger_type } }; let parameter_slot = lookup(effect_env, d.name); if parameter_slot >= 0 { effect_env.entries[parameter_slot] = parameter; } else { bind(effect_env, parameter); }
            var statement = d.body.head;
            while statement >= 0 {
                let statement_node = nodes[edges[statement].value];
                if statement_node.kind == EFFECT_LET {
                    if body_helper.len > 0 { error_node(store("row effects use either one helper call or cleanup pairs"), nodes[d.expression]); }
                    if capture.len > 0 { error_node(store("row effect cleanup local must be followed by cleanup"), nodes[d.expression]); }
                    if same(statement_node.text, d.name) || lookup(env, statement_node.text) >= 0 { error_node(store("row effect cleanup local shadows a binding"), nodes[d.expression]); }
                    let value_node = nodes[statement_node.a]; var value_code = Text {}; var value_type = if statement_node.b >= 0 { statement_node.b as i32 } else { INT_TYPE };
                    if value_node.kind == CALL {
                        if value_node.list.count > 4 { error_node(store("row cleanup helper calls support at most four scalar arguments"), nodes[d.expression]); }
                        var args: u8[>..] = []; var arg = value_node.list.head; var first = true;
                        while arg >= 0 { if !first { args.append(","); } first = false; let arg_node = nodes[edges[arg].value]; let arg_type = collection_type(edges[arg].value, effect_env); if arg_type != INT_TYPE && arg_type != BOOL_TYPE { error_node(store("row cleanup helper arguments support only i64 or bool"), arg_node); } let ignored_deps, ignored_props = collection_local_deps(edges[arg].value, effect_env); args.append(view(collection_expr(edges[arg].value, effect_env))); arg = edges[arg].next; }
                        value_code = cat(collection_helper(value_node.text), store("("), store(args), store(")"));
                    } else { value_type = collection_type(statement_node.a, effect_env); value_code = collection_expr(statement_node.a, effect_env); }
                    if value_type != INT_TYPE && value_type != BOOL_TYPE { error_node(store("row cleanup handles support only i64 or bool"), nodes[d.expression]); }
                    capture = statement_node.text; capture_code = value_code; capture_type = value_type;
                } else if statement_node.kind == EFFECT_CLEANUP {
                    if capture.len == 0 || !same(capture, statement_node.text) { error_node(store("row cleanup must follow its matching effect handle"), nodes[d.expression]); }
                    if collection_row_cleanups.len >= 63 { error_node(store("at most 63 row cleanup registrations are supported per collection template"), nodes[d.expression]); }
                    let cleanup_id = collection_row_cleanups.len; var fields: u8[>..] = []; format(fields, "h", cleanup_id, ":", if capture_type == BOOL_TYPE { "bool=false" } else { "i64=0" }, ",active", cleanup_id, ":bool=false,");
                    var setup:     u8[>..] = []; format(setup, "__gsx_row_effects[slot].h", cleanup_id, "=", view(capture_code), ";__gsx_row_effects[slot].active", cleanup_id, "=true;");
                    var call_args: u8[>..] = [];
                    var arg = statement_node.list.head; var first = true; var arg_index: i64 = 0;
                    while arg >= 0 {
                        if first { first = false; arg = edges[arg].next; continue; }
                        let argument_node = nodes[edges[arg].value]; if arg_index >= 4 { error_node(store("row cleanup supports at most four scalar arguments"), nodes[d.expression]); } let argument_type = collection_type(edges[arg].value, effect_env); if argument_type != INT_TYPE && argument_type != BOOL_TYPE { error_node(store("row cleanup arguments support only i64 or bool"), argument_node); } let ignored_deps, ignored_props = collection_local_deps(edges[arg].value, effect_env);
                        if call_args.len > 0 { call_args.append(","); }
                        format(fields, "a", cleanup_id, "_", arg_index, ":", if argument_type == BOOL_TYPE { "bool=false" } else { "i64=0" }, ",");
                        format(setup, "__gsx_row_effects[slot].a", cleanup_id, "_", arg_index, "=", view(collection_expr(edges[arg].value, effect_env)), ";");
                        format(call_args, "__gsx_row_effects[slot].a", cleanup_id, "_", arg_index); arg_index++; arg = edges[arg].next;
                    }
                    let call = cat(collection_helper(statement_node.aux), store("(__gsx_row_effects[slot].h"), number(cleanup_id), if call_args.len > 0 { store(",") } else { Text {} }, store(call_args), store(");"));
                    collection_row_cleanups.push(CollectionRowCleanup { fields: store(fields), setup: store(setup), call: call });
                    cleanup_count++; capture = Text {}; capture_code = Text {};
                } else {
                    let call = statement_node;
                    if capture.len > 0 || body_helper.len > 0 || (call.kind != CALL && call.kind != PRINT) || call.list.count != 1 || nodes[edges[call.list.head].value].kind != NAME || !same(nodes[edges[call.list.head].value].text, d.name) || cleanup_count > 0 { error_node(store("row effects allow one helper(value), print(value), or cleanup pairs"), nodes[d.expression]); }
                    body_helper = call.text;
                }
                statement = edges[statement].next;
            }
            if capture.len > 0 { error_node(store("row effect cleanup local must be followed by cleanup"), nodes[d.expression]); }
            if cleanup_count == 0 && body_helper.len == 0 { error_node(store("row effect requires a helper call or cleanup pair"), nodes[d.expression]); }
            collection_row_effects.push(CollectionRowEffect { expression: d.expression, env: env, typ: trigger_type, helper: body_helper, cleanup_start: cleanup_start, cleanup_count: cleanup_count, async_dependent: collection_async_mode && collection_async_uses(d.expression, env) });
            at = edges[at].next; continue;
        }
        if !row || d.kind != INFERRED { error_node(store("collection row components currently support scalar signals without callbacks, effects or context"), origin); at = edges[at].next; continue; }
        let n = nodes[d.expression];
        if collection_async_mode && n.kind == CALL {
            if collection_error_handled && collection_error_depth == 0 { error_node(store("async row results outside the Errored content are not owned by that boundary"), n); }
            if collection_async_local >= 0 { error_node(store("async collection rows support one async result signal only"), n); }
            collection_async_function = async_compiler::find(n.text);
            if collection_async_function < 0 { error_node(cat(store("unknown async row function "), n.text), n); }
            let f = async_compiler::functions[collection_async_function];
            if !f.async || f.external || f.public_arity != 1 || f.result_type != INT_TYPE || async_compiler::parameter_type(f, 0) != INT_TYPE { error_node(store("async collection row functions must be async fn(i64) -> i64"), n); }
            if n.list.count != 1 { error_node(store("async collection row calls require one direct integer key argument"), n); }
            let arg = nodes[edges[n.list.head].value];
            if arg.kind != MEMBER || nodes[arg.a].kind != NAME { error_node(store("async row arguments must be a direct i64 field of the keyed item"), arg); }
            let prop = lookup(env, nodes[arg.a].text);
            if prop < 0 || env.entries[prop].kind != PROP || env.entries[prop].value.typ != RECORD_BASE + collection_record || collection_type(edges[n.list.head].value, env) != INT_TYPE { error_node(store("async row arguments must be a direct i64 field of the keyed item"), arg); }
            collection_async_argument = arg.text;
            collection_async_local = collection_locals.len; collection_async_name = d.name;
            collection_locals.push(CollectionLocal { expression: d.expression, env: env, typ: INT_TYPE, derived: true, deps: 0, props: true, async: true, async_dependent: true });
            bind(env, Binding { name: d.name, kind: MEMO, field: -collection_async_local - 1, value: Value { typ: INT_TYPE } });
            at = edges[at].next; continue;
        }
        if lookup(env, d.name) >= 0 { error_node(store("row-local declaration shadows an existing prop or signal"), n); }
        if collection_locals.len >= 63 { error_node(store("at most 63 row-local fields are supported per template"), n); }
        let async_reads = collection_async_mode && collection_async_uses(d.expression, env);
        let deps, props = collection_local_deps(d.expression, env); let typ = collection_type(d.expression, env);
        if async_reads && deps == 0 && !props { error_node(store("untracked async row result reads require a tracked derived memo"), n); at = edges[at].next; continue; }
        if typ != INT_TYPE && typ != BOOL_TYPE { error_node(store("row-local signals require i64 or bool values"), n); }
        let id = collection_locals.len; let derived = deps != 0 || props;
        collection_locals.push(CollectionLocal { expression: d.expression, env: env, typ: typ, derived: derived, deps: deps, props: props, async_dependent: async_reads });
        bind(env, Binding { name: d.name, kind: if derived { MEMO } else { SIGNAL }, field: -id - 1, value: Value { typ: typ } });
        at = edges[at].next;
    }
}
fn collection_emit_local_runtime(out: u8[>..]&, record: Text) {
    if collection_locals.len == 0 && collection_row_hooks.len == 0 { return; }
    out.append("struct __GsxRowLocalState { generation:i64=0,\n");
    for f, i in collection_locals { format(out, "v", i, ":", if f.typ == BOOL_TYPE { "bool=false" } else { "i64=0" }, ",\n"); }
    out.append("}\nstruct __GsxRowLocalWrites { generation:i64=0, mask:u64=0,\n");
    for f, i in collection_locals { if !f.derived { format(out, "v", i, ":", if f.typ == BOOL_TYPE { "bool=false" } else { "i64=0" }, ",\n"); } }
    out.append("}\nvar __gsx_row_local_states:__GsxRowLocalState[>..]=[];\nvar __gsx_row_local_previous:__GsxRowLocalState[>..]=[];\nvar __gsx_row_local_writes:__GsxRowLocalWrites[>..]=[];\nfn __gsx_sync_row_locals() {\n__gsx_row_local_states.resize(plan.slots.len,__GsxRowLocalState{}); __gsx_row_local_previous.resize(plan.slots.len,__GsxRowLocalState{}); __gsx_row_local_writes.resize(plan.slots.len,__GsxRowLocalWrites{});\nfor slot in plan.slots.len { if !plan.slots[slot].active { __gsx_row_local_states[slot]=__GsxRowLocalState{}; __gsx_row_local_writes[slot]=__GsxRowLocalWrites{}; } }\n}\nfn __gsx_pending_row_locals()->bool {\nfor w,i in __gsx_row_local_writes { if w.mask!=0 && plan.slots[i].active && w.generation==plan.slots[i].generation {return true;} } return false;\n}\n");
    format(out, "fn __gsx_init_row_locals(slot:i64,generation:i64,row:const ", view(record), "&) {\n__gsx_row_local_states[slot]=__GsxRowLocalState{generation:generation}; __gsx_row_local_writes[slot]=__GsxRowLocalWrites{generation:generation};\n");
    let async_ready = if collection_async_mode && collection_error_handled { store("__gsx_async_rows[slot].ready && !__gsx_async_rows[slot].error_visible") } else if collection_async_mode { store("__gsx_async_rows[slot].ready") } else { store("true") };
    for f, i in collection_locals { if !f.async { if f.async_dependent { format(out, "if ", view(async_ready), " { __gsx_row_local_states[slot].v", i, "=", view(collection_expr(f.expression, f.env)), "; }\n"); } else { format(out, "__gsx_row_local_states[slot].v", i, "=", view(collection_expr(f.expression, f.env)), ";\n"); } } }
    out.append("}\nfn __gsx_commit_row_locals(slot:i64,generation:i64)->u64 {\nif __gsx_row_local_writes[slot].generation!=generation {__gsx_row_local_writes[slot]=__GsxRowLocalWrites{generation:generation};return 0;}\nvar dirty:u64=0;\n");
    for f, i in collection_locals { if !f.derived { format(out, "if (__gsx_row_local_writes[slot].mask&", (1 as u64) << i, ")!=0 && __gsx_row_local_states[slot].v", i, "!=__gsx_row_local_writes[slot].v", i, " {__gsx_row_local_states[slot].v", i, "=__gsx_row_local_writes[slot].v", i, ";dirty|=", (1 as u64) << i, ";}\n"); } }
    out.append("__gsx_row_local_writes[slot].mask=0; return dirty;\n}\n");
    format(out, "fn __gsx_settle_row_locals(slot:i64,row:const ", view(record), "&,input_dirty:u64,props_changed:bool) {\nvar dirty=input_dirty;\n");
    if collection_async_mode && collection_async_local >= 0 { format(out, "if __gsx_async_rows[slot].ready && (__gsx_async_rows[slot].result!=__gsx_async_rows[slot].previous_result || __gsx_async_rows[slot].ready!=__gsx_async_rows[slot].previous_ready", if collection_error_handled { " || (__gsx_async_rows[slot].previous_error_visible && !__gsx_async_rows[slot].error_visible)" } else { "" }, ") { dirty|=", (1 as u64) << collection_async_local, "; }\n"); }
    for f, i in collection_locals { if f.derived && !f.async { if f.async_dependent { format(out, "if ", view(async_ready), " && (!__gsx_async_rows[slot].previous_ready", if collection_error_handled { " || __gsx_async_rows[slot].previous_error_visible" } else { "" }, " || (dirty&", f.deps, ")!=0", if f.props { " || props_changed" } else { "" }, ") { let next=", view(collection_expr(f.expression, f.env)), "; if next!=__gsx_row_local_states[slot].v", i, " {__gsx_row_local_states[slot].v", i, "=next;dirty|=", (1 as u64) << i, ";} }\n"); } else { format(out, "if (dirty&", f.deps, ")!=0", if f.props { " || props_changed" } else { "" }, " { let next=", view(collection_expr(f.expression, f.env)), "; if next!=__gsx_row_local_states[slot].v", i, " {__gsx_row_local_states[slot].v", i, "=next;dirty|=", (1 as u64) << i, ";} }\n"); } } }
    out.append("}\n");
    if collection_row_setup_cleanups.len > 0 {
        out.append("struct __GsxRowSetupState { generation:i64=0,\n");
        for cleanup in collection_row_setup_cleanups { out.append(view(cleanup.fields)); }
        out.append("}\nvar __gsx_row_setup:__GsxRowSetupState[>..]=[];\nfn __gsx_sync_row_setup() { __gsx_row_setup.resize(plan.slots.len,__GsxRowSetupState{}); }\nfn __gsx_cleanup_row_setup(slot:i64) { if slot<0 || slot>=__gsx_row_setup.len { return; }\n");
        out.append("let __gsx_setup_saved=__gsx_row_setup[slot];\n");
        for reverse in collection_row_setup_cleanups.len { let i = collection_row_setup_cleanups.len - 1 - reverse; let cleanup = collection_row_setup_cleanups[i]; format(out, "if __gsx_row_setup[slot].active", i, " { __gsx_row_setup[slot].active", i, "=false; ", view(cleanup.call), " }\n"); }
        out.append("}\nvar __gsx_row_setup_retained:bool[>..]=[];\nfn __gsx_cleanup_row_setup_removed(keys:const i64[:]) { __gsx_row_setup_retained.resize(plan.slots.len,false); for slot in plan.order { __gsx_row_setup_retained[slot]=false; } for key in keys { let slot=gx_collection::find_slot(plan,key); if slot>=0 { __gsx_row_setup_retained[slot]=true; } } for slot in plan.order { if !__gsx_row_setup_retained[slot] { __gsx_cleanup_row_setup(slot); } } }\n");
    }
    if collection_row_hooks.len > 0 {
        out.append("struct __GsxRowHookEntry { id:i64=0, slot:i64=0, generation:i64=0 }\nvar __gsx_row_flush_queue:__GsxRowHookEntry[>..]=[]; var __gsx_row_flush_head:i64=0;\nvar __gsx_row_settled_queue:__GsxRowHookEntry[>..]=[]; var __gsx_row_settled_head:i64=0;\nvar __gsx_row_hook_counts:i64[>..]=[]; var __gsx_row_hook_generations:i64[>..]=[];\nfn __gsx_sync_row_hooks() { __gsx_row_hook_counts.resize(plan.slots.len,0); __gsx_row_hook_generations.resize(plan.slots.len,0); for slot in plan.slots.len { if !plan.slots[slot].active { __gsx_row_hook_counts[slot]=0; __gsx_row_hook_generations[slot]=0; } } }\nfn __gsx_preflight_row_hooks(slot:i64,generation:i64,needed:i64)->bool { if disposed || slot<0 || slot>=plan.slots.len || slot>=__gsx_row_hook_counts.len || !plan.slots[slot].active || plan.slots[slot].generation!=generation { return false; } if __gsx_row_hook_generations[slot]!=generation { diagnostic_code=2; return false; } if __gsx_row_hook_counts[slot]+needed>16 { diagnostic_code=2; return false; } return true; }\nfn __gsx_register_row_hook(kind:i64,id:i64,slot:i64,generation:i64)->bool { if !__gsx_preflight_row_hooks(slot,generation,1) { return false; } let entry=__GsxRowHookEntry{id:id,slot:slot,generation:generation}; if kind==1 { __gsx_row_flush_queue.push(entry); } else { __gsx_row_settled_queue.push(entry); } __gsx_row_hook_counts[slot]++; return true; }\nfn __gsx_clear_row_hook_queue() { __gsx_row_flush_queue.clear(); __gsx_row_flush_head=0; __gsx_row_settled_queue.clear(); __gsx_row_settled_head=0; for &count in __gsx_row_hook_counts { count=0; } }\n");
        var nested_hooks = false; for hook in collection_row_hooks { if hook.required > 0 { nested_hooks = true; } }
        if nested_hooks { out.append("fn __gsx_enqueue_reserved_row_hook(kind:i64,id:i64,slot:i64,generation:i64)->bool { if !__gsx_preflight_row_hooks(slot,generation,0) { return false; } let entry=__GsxRowHookEntry{id:id,slot:slot,generation:generation}; if kind==1 { __gsx_row_flush_queue.push(entry); } else { __gsx_row_settled_queue.push(entry); } return true; }\n"); }
    }
    if collection_row_effects.len > 0 {
        out.append("struct __GsxRowEffectState { generation:i64=0, ready:u64=0,\n");
        for effect, i in collection_row_effects { format(out, "v", i, ":", if effect.typ == BOOL_TYPE { "bool=false" } else { "i64=0" }, ",\n"); }
        for effect in collection_row_effects { for cleanup in effect.cleanup_count { let c = collection_row_cleanups[effect.cleanup_start + cleanup]; out.append(view(c.fields)); } }
        out.append("}\nvar __gsx_row_effects:__GsxRowEffectState[>..]=[];\n");
        out.append("fn __gsx_sync_row_effects() { __gsx_row_effects.resize(plan.slots.len,__GsxRowEffectState{}); for slot in plan.slots.len { if !plan.slots[slot].active { __gsx_row_effects[slot]=__GsxRowEffectState{}; } } }\n");
        for effect, i in collection_row_effects { for cleanup in effect.cleanup_count { let c = collection_row_cleanups[effect.cleanup_start + cleanup]; let cleanup_id = effect.cleanup_start + cleanup; format(out, "fn __gsx_cleanup_row_effect_", i, "_", cleanup, "(slot:i64) { if slot<0 || slot>=__gsx_row_effects.len || !__gsx_row_effects[slot].active", cleanup_id, " { return; } __gsx_row_effects[slot].active", cleanup_id, "=false; ", view(c.call), " }\n"); } }
        for effect, i in collection_row_effects { if effect.cleanup_count > 0 { format(out, "fn __gsx_cleanup_row_effect_", i, "(slot:i64) { "); for reverse in effect.cleanup_count { let cleanup = effect.cleanup_count - 1 - reverse; format(out, "__gsx_cleanup_row_effect_", i, "_", cleanup, "(slot); "); } out.append("}\n"); } }
        out.append("fn __gsx_run_row_effects() { if disposed { return; } __gsx_sync_row_effects(); for slot,position in plan.order { if disposed { return; } if !plan.slots[slot].active { continue; } let row:const ");
        out.append(view(record)); out.append("& = cells[slot]; if __gsx_row_effects[slot].generation!=plan.slots[slot].generation { ");
        for effect, i in collection_row_effects { if effect.cleanup_count > 0 { format(out, "__gsx_cleanup_row_effect_", i, "(slot); "); } }
        out.append("if disposed { return; } __gsx_row_effects[slot]=__GsxRowEffectState{generation:plan.slots[slot].generation}; }\n");
        for effect, i in collection_row_effects {
            let trigger = collection_expr(effect.expression, effect.env);
            let invoke = if same(effect.helper, store("print")) { cat(store("print(__gsx_row_effect_value_"), number(i), store(");")) } else if effect.helper.len > 0 { cat(collection_helper(effect.helper), store("(__gsx_row_effect_value_"), number(i), store(");")) } else { Text {} };
            let effect_guard = if effect.async_dependent && collection_error_handled { store("__gsx_async_rows[slot].ready && !__gsx_async_rows[slot].error_visible && ") } else if effect.async_dependent { store("__gsx_async_rows[slot].ready && ") } else { Text {} };
            format(out, "let __gsx_row_effect_value_", i, " = ", view(trigger), "; if ", view(effect_guard), "((__gsx_row_effects[slot].ready&", (1 as u64) << i, ") == 0 || __gsx_row_effects[slot].v", i, " != __gsx_row_effect_value_", i, ") { __gsx_row_effects[slot].v", i, "=__gsx_row_effect_value_", i, "; __gsx_row_effects[slot].ready|=", (1 as u64) << i, "; ", view(if effect.cleanup_count > 0 { cat(store("__gsx_cleanup_row_effect_"), number(i), store("(slot); if disposed { return; } ")) } else { Text {} }), view(invoke));
            for cleanup in effect.cleanup_count { let c = collection_row_cleanups[effect.cleanup_start + cleanup]; format(out, view(c.setup), " if disposed { __gsx_cleanup_row_effect_", i, "_", cleanup, "(slot); return; }\n"); }
            out.append(" if disposed { return; } }\n");
        }
        if collection_row_cleanups.len > 0 {
            out.append("} }\nvar __gsx_row_retained:bool[>..]=[];\nfn __gsx_cleanup_removed(keys:const i64[:]) { __gsx_row_retained.resize(plan.slots.len,false); for slot in plan.order { __gsx_row_retained[slot]=false; } for key in keys { let slot=gx_collection::find_slot(plan,key); if slot>=0 { __gsx_row_retained[slot]=true; } } for slot in plan.order { if !__gsx_row_retained[slot] { ");
            for effect, i in collection_row_effects { if effect.cleanup_count > 0 { format(out, "__gsx_cleanup_row_effect_", i, "(slot); "); } }
            out.append("} } }\nfn __gsx_dispose_row_effects() { for slot in plan.order { ");
            for effect, i in collection_row_effects { if effect.cleanup_count > 0 { format(out, "__gsx_cleanup_row_effect_", i, "(slot); "); } }
            out.append("} }\n");
        } else { out.append("} }\n"); }
    }
    if collection_row_hooks.len > 0 {
        format(out, "fn __gsx_run_one_row_flush()->bool { if disposed { return false; } while __gsx_row_flush_head<__gsx_row_flush_queue.len { let entry=__gsx_row_flush_queue[__gsx_row_flush_head]; __gsx_row_flush_head++; if entry.slot>=0 && entry.slot<plan.slots.len && __gsx_row_hook_generations[entry.slot]==entry.generation && __gsx_row_hook_counts[entry.slot]>0 { __gsx_row_hook_counts[entry.slot]--; } if entry.slot<0 || entry.slot>=plan.slots.len || !plan.slots[entry.slot].active || plan.slots[entry.slot].generation!=entry.generation { continue; } let slot=entry.slot; let generation=entry.generation; let row:const ", view(record), "& = cells[slot];\n");
        for hook, i in collection_row_hooks { if hook.kind == ON_FLUSH { format(out, "if entry.id==", i, " { "); if hook.required > 0 { format(out, "if !__gsx_preflight_row_hooks(slot,generation,", hook.required, ") { continue; } __gsx_row_hook_counts[slot]+=", hook.required, "; "); } format(out, view(hook.body), " }\n"); } }
        out.append("return true; } __gsx_row_flush_queue.clear(); __gsx_row_flush_head=0; return false; }\n");
        if collection_async_mode { collection_emit_async_settled(out, record); } else {
            format(out, "fn __gsx_run_row_settled()->bool { if disposed || __gsx_row_settled_head>=__gsx_row_settled_queue.len { if __gsx_row_settled_head>=__gsx_row_settled_queue.len { __gsx_row_settled_queue.clear(); __gsx_row_settled_head=0; } return false; } var ran=false; while __gsx_row_settled_head<__gsx_row_settled_queue.len { if disposed { return ran; } let entry=__gsx_row_settled_queue[__gsx_row_settled_head]; __gsx_row_settled_head++; if entry.slot>=0 && entry.slot<plan.slots.len && __gsx_row_hook_generations[entry.slot]==entry.generation && __gsx_row_hook_counts[entry.slot]>0 { __gsx_row_hook_counts[entry.slot]--; } if entry.slot<0 || entry.slot>=plan.slots.len || !plan.slots[entry.slot].active || plan.slots[entry.slot].generation!=entry.generation { continue; } let slot=entry.slot; let generation=entry.generation; let row:const ", view(record), "& = cells[slot];\n");
            for hook, i in collection_row_hooks { if hook.kind == ON_SETTLED { format(out, "if entry.id==", i, " { "); if hook.required > 0 { format(out, "if !__gsx_preflight_row_hooks(slot,generation,", hook.required, ") { continue; } __gsx_row_hook_counts[slot]+=", hook.required, "; "); } format(out, view(hook.body), " }\n"); } }
            out.append("ran=true; } __gsx_row_settled_queue.clear(); __gsx_row_settled_head=0; return ran; }\n");
        }
    }
}
// Held settled entries keep their reservations and row order while unrelated
// ready rows progress. Initial setup belongs to successful row content.
fn collection_emit_async_settled(out: u8[>..]&, record: Text) {
    out.append("fn __gsx_run_row_settled()->bool { if disposed { return false; } var ran=false; var blocked:u64=0; var retained:__GsxRowHookEntry[>..]=[];\nwhile __gsx_row_settled_head<__gsx_row_settled_queue.len { if disposed { return ran; } let entry=__gsx_row_settled_queue[__gsx_row_settled_head]; __gsx_row_settled_head++;\nlet live=entry.slot>=0 && entry.slot<plan.slots.len && plan.slots[entry.slot].active && plan.slots[entry.slot].generation==entry.generation;\nif !live { if entry.slot>=0 && entry.slot<__gsx_row_hook_counts.len && __gsx_row_hook_generations[entry.slot]==entry.generation && __gsx_row_hook_counts[entry.slot]>0 { __gsx_row_hook_counts[entry.slot]--; } continue; }\nvar eligible=false;\n");
    for hook, i in collection_row_hooks {
        if hook.kind != ON_SETTLED { continue; }
        format(out, "if entry.id==", i, " { eligible=__gsx_async_rows[entry.slot].generation==entry.generation && !__gsx_async_rows[entry.slot].refresh_requested && ");
        if hook.initial || hook.reads_async { out.append("__gsx_async_rows[entry.slot].phase==2 && __gsx_async_rows[entry.slot].ready"); if collection_error_handled { out.append(" && !__gsx_async_rows[entry.slot].error_visible"); } }
        else { out.append("(__gsx_async_rows[entry.slot].phase==2 || __gsx_async_rows[entry.slot].phase==4)"); }
        out.append("; }\n");
    }
    out.append("let bit=(1 as u64)<<entry.slot; if (blocked&bit)!=0 || !eligible { blocked|=bit; retained.push(entry); continue; }\nif __gsx_row_hook_generations[entry.slot]==entry.generation && __gsx_row_hook_counts[entry.slot]>0 { __gsx_row_hook_counts[entry.slot]--; }\nlet slot=entry.slot;let generation=entry.generation;\n");
    format(out, "let row:const ", view(record), "& = cells[slot];\n");
    for hook, i in collection_row_hooks {
        if hook.kind != ON_SETTLED { continue; }
        format(out, "if entry.id==", i, " { ");
        if hook.required > 0 { format(out, "if !__gsx_preflight_row_hooks(slot,generation,", hook.required, ") { continue; } __gsx_row_hook_counts[slot]+=", hook.required, "; "); }
        format(out, view(hook.body), " }\n");
    }
    out.append("ran=true; } __gsx_row_settled_queue.clear(); __gsx_row_settled_queue.append(retained); __gsx_row_settled_head=0; return ran; }\n");
}

fn collection_write_local(out: u8[>..]&, b: const Binding&, value: Text) {
    let id = -b.field - 1;
    format(out, "        if __gsx_row_local_writes[slot].generation!=generation {__gsx_row_local_writes[slot]=__GsxRowLocalWrites{generation:generation};}\n        __gsx_row_local_writes[slot].v", id, "=", view(value), "; __gsx_row_local_writes[slot].mask|=", (1 as u64) << id, ";\n");
}

fn collection_assign(out: u8[>..]&, b: const Binding&, name: Text, code: Text) {
    if collection_is_local(b) { if !collection_is_writable_local(b) { fail("row-local props and derived values are read-only"); } collection_write_local(out, b, code); }
    else {
        for memo in collection_root_memos {
            if same(memo.index, name) {
                format(out, "        { let __gsx_projection_candidate_", view(name), " = ", view(code), "; let __gsx_projection_len_", view(name), " = if pending_items { collection_buffer(staged_buffer).len } else { collection_buffer(committed_buffer).len }; if __gsx_projection_candidate_", view(name), " < 0 || __gsx_projection_candidate_", view(name), " >= __gsx_projection_len_", view(name), " { diagnostic_code = 1; return; } next_", view(name), " = __gsx_projection_candidate_", view(name), "; pending_", view(name), " = true; diagnostic_code = 0; }\n");
                return;
            }
        }
        format(out, "        next_", view(name), " = ", view(code), "; pending_", view(name), " = true;\n");
    }
}
fn collection_replace(out: u8[>..]&, needle: const u8[:], replacement: const u8[:], required: bool = true) {
    var next: u8[>..] = []; var i: i64 = 0; var count: i64 = 0;
    while i < out.len {
        if i + needle.len <= out.len && out[i..i + needle.len] == needle { next.append(replacement); i += needle.len; count++; }
        else { next.push(out[i]); i++; }
    }
    if required { assert(count > 0); } out.clear(); out.append(next);
}
fn collection_extend_locals(out: u8[>..]&, record: Text, items: Text) {
    if collection_locals.len == 0 && collection_row_hooks.len == 0 { return; }
    var helpers: u8[>..] = [];
    format(helpers, "fn __gsx_publish_row_local_state(items:const ", view(record), "[:])->bool {\n__gsx_sync_row_locals();");
    if collection_row_hooks.len > 0 { helpers.append("__gsx_sync_row_hooks();"); }
    if collection_row_setup_cleanups.len > 0 { helpers.append("__gsx_sync_row_setup();"); }
    helpers.append("let __gsx_root_projection_changed=false");
    for memo in collection_root_memos {
        if memo.field.len == 0 { format(helpers, " || !same_row(", view(memo.name), ",previous_", view(memo.name), ")"); }
        else if memo.typ == STRING_TYPE { format(helpers, " || !gx_collection::same_text(", view(memo.name), ",previous_", view(memo.name), ")"); }
        else { format(helpers, " || (", view(memo.name), "!=previous_", view(memo.name), ")"); }
    }
    helpers.append(";\n");
    format(helpers, "var changed=false;\nfor slot,position in plan.order {\nlet row:const ", view(record), "& = items[position];\nif __gsx_row_local_states[slot].generation!=plan.slots[slot].generation {\n");
    if collection_row_setup_cleanups.len > 0 { helpers.append("__gsx_cleanup_row_setup(slot); __gsx_row_setup[slot]=__GsxRowSetupState{generation:plan.slots[slot].generation};"); }
    helpers.append("__gsx_init_row_locals(slot,plan.slots[slot].generation,row);");
    if collection_row_hooks.len > 0 { helpers.append("__gsx_row_hook_generations[slot]=plan.slots[slot].generation; __gsx_row_hook_counts[slot]=0;"); }
    for hook, i in collection_row_hooks { if hook.initial && hook.kind == ON_SETTLED { format(helpers, "if !__gsx_register_row_hook(2,", i, ",slot,plan.slots[slot].generation) { return false; }"); } }
    helpers.append("__gsx_row_local_previous[slot]=__gsx_row_local_states[slot];\n}else {\n");
    helpers.append("__gsx_row_local_previous[slot]=__gsx_row_local_states[slot];let dirty=__gsx_commit_row_locals(slot,plan.slots[slot].generation);\n__gsx_settle_row_locals(slot,row,dirty,!same_row(row,cells[slot]) || __gsx_root_projection_changed);\n");
    for f, i in collection_locals { if !f.async { format(helpers, "if __gsx_row_local_previous[slot].v", i, "!=__gsx_row_local_states[slot].v", i, " {changed=true;}\n"); } }
    helpers.append("}\n}\nreturn changed;\n}\n"); out.append(helpers);
    collection_replace(out, "row = cells[slot]; }", "if slot>=__gsx_row_local_states.len || __gsx_row_local_states[slot].generation!=generation {return;} row = cells[slot]; }");
    var needle:      u8[>..] = []; format(needle, "    var ", view(items), " .= collection_buffer(committed_buffer);");
    var replacement: u8[>..] = []; format(replacement, "    let __gsx_local_updates=__gsx_publish_row_local_state(collection_buffer(committed_buffer));\n"); replacement.append(needle); collection_replace(out, needle, replacement);
    collection_replace(out, "var full_refresh = structure_changed || ", "var full_refresh = structure_changed || __gsx_local_updates || ");
    // Both general row refresh and scalar-key routing need the saved values.
    needle.clear(); format(needle, "let old_row: const ", view(record), "& = cells[slot];"); replacement.clear(); replacement.append(needle); replacement.append(" let __gsx_previous_local=__gsx_row_local_previous[slot];"); collection_replace(out, needle, replacement);
    needle.clear(); format(needle, "let old_row: const ", view(record), "& = row;"); replacement.clear(); replacement.append(needle); replacement.append(" let __gsx_previous_local=__gsx_row_local_previous[slot];"); collection_replace(out, needle, replacement, false);
}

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
        if n.kind == READ { hint_code("GANDR-R001", "use the bare value name"); error_node(cat(n.text, store(" is a value, not a callable getter")), n); }
        if binding.field == collection_decl && binding.kind == SIGNAL { error_node(store("render collection.len or scalar item fields; whole-collection expressions are not supported in this profile"), n); }
        if collection_is_local(binding) {
            let id = -binding.field - 1; let current = cat(store(if previous { "__gsx_previous_local.v" } else { "__gsx_row_local_states[slot].v" }), number(id));
            if collection_async_mode && id == collection_async_local { return store(if previous { "__gsx_async_rows[slot].previous_result" } else { "__gsx_async_rows[slot].result" }); }
            if n.kind == STAGED && binding.kind == SIGNAL && !previous { return cat(store("(if __gsx_row_local_writes[slot].generation==generation && (__gsx_row_local_writes[slot].mask&"), number(((1 as u64) << id) as i64), store(")!=0 {__gsx_row_local_writes[slot].v"), number(id), store("}else{"), current, store("})")); }
            return current;
        }
        if binding.kind == MEMO && binding.value.code.len > 0 {
            return if previous { cat(store("previous_"), binding.value.code) } else { binding.value.code };
        }
        if binding.kind == PROP { return cat(store(if previous { "old_row" } else { "row" }), binding.value.code); }
        if previous { return cat(store("previous_"), n.text); }
        if n.kind == STAGED { return cat(store("(if pending_"), n.text, store(" { next_"), n.text, store(" } else { "), n.text, store(" })")); }
        return binding.value.code;
    }
    if n.kind == MEMBER {
        if collection_async_mode && collection_error_fallback && nodes[n.a].kind == NAME && same(nodes[n.a].text, collection_error_name) {
            if same(n.text, store("category")) { return store("__gsx_async_rows[slot].error_info.category as i64"); }
            if same(n.text, store("code")) { return store("__gsx_async_rows[slot].error_info.code as i64"); }
            if same(n.text, store("message")) { return store("av::view(__gsx_async_rows[slot].error_info.message)"); }
            error_node(store("Errored fallback exposes only FailureInfo category, code and message"), n);
        }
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
        let bound = lookup(env, n.text);
        if bound >= 0 && env.entries[bound].value.typ != CALLBACK_TYPE { hint_code("GANDR-R001", "use the bare value name"); error_node(cat(n.text, store(" is a value, not a callable getter")), n); }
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
recursive fn collection_projection_text(id: i64, env: const Env&, depth: i64 = 0) -> bool {
    if id < 0 || depth > 64 { return false; }
    let n = nodes[id];
    if n.kind == TYPED || n.kind == UNTRACK { return collection_projection_text(n.a, env, depth + 1); }
    let base = if n.kind == MEMBER { n.a } else { id };
    if nodes[base].kind != NAME { return false; }
    let at = lookup(env, nodes[base].text);
    if at < 0 || env.entries[at].kind != MEMO || env.entries[at].field < 0 { return false; }
    let typ = env.entries[at].value.typ;
    if n.kind == NAME { return typ == STRING_TYPE; }
    if n.kind == MEMBER && typ >= RECORD_BASE && typ < LIST_BASE { return nodes[record_member(typ, n.text, id)].a == STRING_TYPE; }
    return false;
}
fn collection_unequal(id: i64, env: const Env&, next: Text, previous: Text) -> Text {
    if collection_projection_text(id, env) { return cat(store("!gx_collection::same_text("), next, store(","), previous, store(")")); }
    return cat(next, store(" != "), previous);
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
        if (env.entries[at].kind == PROP || collection_is_local(env.entries[at])) && !row_fields { return store("false"); }
        return cat(store("("), collection_unequal(id, env, collection_expr(id, env), collection_expr(id, env, true)), store(")"));
    }
    if n.kind == MEMBER {
        if nodes[n.a].kind == NAME {
            let at = lookup(env, nodes[n.a].text);
            if at >= 0 && env.entries[at].kind == PROP {
                if !row_fields { return store("false"); }
                return cat(store("("), collection_expr(id, env), store(" != "), collection_expr(id, env, true), store(")"));
            }
            if at >= 0 && env.entries[at].kind == MEMO && env.entries[at].field >= 0 {
                return cat(store("("), collection_unequal(id, env, collection_expr(id, env), collection_expr(id, env, true)), store(")"));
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
recursive fn collection_async_uses(id: i64, env: const Env) -> bool {
    let n = nodes[id];
    if n.kind == NAME || n.kind == READ || n.kind == STAGED {
        let at = lookup(env, n.text); if at < 0 || !collection_is_local(env.entries[at]) || env.entries[at].field >= 0 { return false; }
        let local = -env.entries[at].field - 1; if local < 0 || local >= collection_locals.len { return false; }
        return local == collection_async_local || collection_locals[local].async_dependent;
    }
    if n.kind == UNARY || n.kind == TYPED || n.kind == UNTRACK { return collection_async_uses(n.a, env); }
    if n.kind == BINARY { return collection_async_uses(n.a, env) || collection_async_uses(n.b, env); }
    if n.kind == CONDITIONAL { return collection_async_uses(n.a, env) || collection_async_uses(n.b, env) || collection_async_uses(n.c, env); }
    if n.kind == MEMBER || n.kind == INDEX { return collection_async_uses(n.a, env) || (n.b >= 0 && collection_async_uses(n.b, env)); }
    if n.kind == CALL { error_node(store("async collection result expressions support only scalar arithmetic, not helper calls"), n); }
    return false;
}
// Narrow only equality-to-key expressions whose other outputs are constants.
// Other expressions retain the general dependency scan, including helper calls.
fn collection_key_source(binding: const CollectionBinding&) -> Text {
    if collection_async_mode && binding.async_kind > 0 { return Text {}; }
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
        if prop < 0 || scalar < 0 || binding.env.entries[prop].kind != PROP || binding.env.entries[scalar].kind != SIGNAL || binding.env.entries[scalar].field == collection_decl || binding.env.entries[scalar].field < 0 { continue; }
        let expression = nodes[declarations[binding.env.entries[scalar].field].expression];
        if expression.kind == NUM || (expression.kind == TYPED && eq(expression.text, "i64")) { return source.text; }
    }
    return Text {};
}
fn collection_update(out: u8[>..]&, binding: const CollectionBinding&, index: i64) {
    let next = if collection_async_mode && binding.async_kind == 1 { store("__gsx_async_rows[slot].ready") } else if collection_async_mode && binding.async_kind == 2 { store("!__gsx_async_rows[slot].ready") } else if collection_async_mode && binding.async_kind == 4 { store("!__gsx_async_rows[slot].error_visible") } else if collection_async_mode && binding.async_kind == 5 { store("__gsx_async_rows[slot].error_visible") } else if collection_async_mode && binding.async_kind == 6 { store("__gsx_async_rows[slot].error_info.category as i64") } else if collection_async_mode && binding.async_kind == 7 { store("__gsx_async_rows[slot].error_info.code as i64") } else if collection_async_mode && binding.async_kind == 8 { store("av::view(__gsx_async_rows[slot].error_info.message)") } else if collection_async_mode && binding.async_kind == 9 { store("__gsx_async_rows[slot].error_epoch") } else { collection_expr(binding.expression, binding.env) };
    let previous = if collection_async_mode && binding.async_kind == 1 { store("__gsx_async_rows[slot].previous_ready") } else if collection_async_mode && binding.async_kind == 2 { store("!__gsx_async_rows[slot].previous_ready") } else if collection_async_mode && binding.async_kind == 4 { store("!__gsx_async_rows[slot].previous_error_visible") } else if collection_async_mode && binding.async_kind == 5 { store("__gsx_async_rows[slot].previous_error_visible") } else if collection_async_mode && binding.async_kind == 6 { store("__gsx_async_rows[slot].previous_error_info.category as i64") } else if collection_async_mode && binding.async_kind == 7 { store("__gsx_async_rows[slot].previous_error_info.code as i64") } else if collection_async_mode && binding.async_kind == 8 { store("av::view(__gsx_async_rows[slot].previous_error_info.message)") } else if collection_async_mode && binding.async_kind == 9 { store("__gsx_async_rows[slot].previous_error_epoch") } else { collection_expr(binding.expression, binding.env, true) };
    let error_kind = collection_async_mode && binding.async_kind >= 4 && binding.async_kind <= 9;
    let delta = if collection_async_mode && error_kind { store("__gsx_async_error_changed(slot)") } else if collection_async_mode && (binding.async_kind == 1 || binding.async_kind == 2) { store("(__gsx_async_rows[slot].ready != __gsx_async_rows[slot].previous_ready)") } else if collection_async_mode && binding.async_kind == 3 { cat(store("(__gsx_async_rows[slot].ready && (__gsx_async_rows[slot].ready != __gsx_async_rows[slot].previous_ready || "), collection_delta(binding.expression, binding.env, true), store("))")) } else { collection_delta(binding.expression, binding.env, true) };
    let unequal = if collection_async_mode && binding.async_kind == 8 { store("!av::same(__gsx_async_rows[slot].error_info.message,__gsx_async_rows[slot].previous_error_info.message)") } else { collection_unequal(binding.expression, binding.env, next, previous) };
    format(out, "            if ", view(delta), " {\n            if ", if collection_async_mode && binding.async_kind == 3 { "__gsx_async_rows[slot].ready != __gsx_async_rows[slot].previous_ready || " } else { "" }, view(unequal), " {\n                out.clear(); gx_collection::raw_value(out,", view(next), ");\n");
    format(out, "                gx_collection::host_collection_binding(slot as i32,", index, " as i32,out); if disposed { return; }\n");
    out.append("            }\n            }\n");
}
recursive fn collection_markup(out: u8[>..]&, id: i64, env: const Env&, row: bool, depth: i64 = 0, row_root: bool = true, path: Text = Text {}, hidden: Text = Text {}) {
    if depth > 32 { fail("collection component expansion exceeds 32 levels"); }
    let n = nodes[id];
    if n.kind == FRAGMENT { fail("fragments are not supported in the experimental client collection profile"); }
    if n.kind == TEXT { collection_literal(out, html_escape(n.text)); return; }
    if n.kind == INTERPOLATION { if row { if collection_async_mode && collection_async_uses(n.a, env) && collection_async_loading_depth == 0 { error_node(store("async collection result reads must stay inside Loading content"), n); } return; } format(out, "    gx_collection::append_value(out, ", view(collection_expr(n.a, env)), ");\n"); return; }
    if collection_async_mode && eq(n.text, "Errored") {
        if row_root { error_node(store("Errored must be inside the row intrinsic root"), n); }
        if collection_error_handled || collection_async_local >= 0 { error_node(store("async collection rows support one Errored boundary per row template"), n); }
        if !row || n.attrs.count != 1 || n.list.count != 1 { error_node(store("async collection Errored requires fallback={Failure} and one content child"), n); }
        let fallback_attr = nodes[edges[n.attrs.head].value]; if !same(fallback_attr.text, store("fallback")) || nodes[fallback_attr.a].kind != NAME { error_node(store("async collection Errored requires fallback={Failure}"), fallback_attr); }
        let fallback_component = component_index(nodes[fallback_attr.a].text); if fallback_component < 0 { error_node(store("unknown Errored fallback component"), fallback_attr); }
        let fallback_def = components[fallback_component]; if fallback_def.props.count != 2 || fallback_def.declarations.count != 0 || fallback_def.callbacks.count != 0 || fallback_def.context.count != 0 { error_node(store("Errored fallback must be pure Failure(error: FailureInfo, reset: fn())"), fallback_attr); }
        let fp = edges[fallback_def.props.head].value; let rp = edges[edges[fallback_def.props.head].next].value;
        if nodes[fp].a != FAILURE_INFO_TYPE || nodes[rp].a != RESET_TYPE || !same(nodes[rp].text, store("reset")) { error_node(store("Errored fallback parameters must be (error: FailureInfo, reset: fn())"), fallback_attr); }
        let content = edges[n.list.head].value; if nodes[content].kind != ELEMENT { error_node(store("Errored content must be a named component"), n); }
        let content_component = component_index(nodes[content].text); if content_component < 0 { error_node(store("Errored content must be a named component"), nodes[content]); }
        let content_def = components[content_component]; let fallback_root = fallback_def.tree;
        if nodes[fallback_root].kind != ELEMENT || !allowed_tag(nodes[fallback_root].text) { error_node(store("Errored fallback must have one intrinsic root"), fallback_attr); }
        if nodes[content_def.tree].kind != ELEMENT || !allowed_tag(nodes[content_def.tree].text) { error_node(store("Errored content component must have one intrinsic root"), nodes[content]); }
        for which in 2 { let root = if which == 0 { fallback_root } else { content_def.tree }; var owned_attr = nodes[root].attrs.head; while owned_attr >= 0 { let attr = nodes[edges[owned_attr].value]; if same(attr.text, store("hidden")) || same(attr.text, store("data-gx-error-generation")) { error_node(store("Errored owns hidden and data-gx-error-generation attributes"), attr); } owned_attr = edges[owned_attr].next; } }
        var fallback_env = Env {}; bind(fallback_env, Binding { name: nodes[fp].text, kind: PROP, value: Value { typ: FAILURE_INFO_TYPE } }); bind(fallback_env, Binding { name: nodes[rp].text, kind: CONSTANT, value: Value { typ: RESET_TYPE } });
        let saved_name = collection_error_name; let saved_fallback = collection_error_fallback; let saved_reset = collection_error_reset; collection_error_name = nodes[fp].text; collection_error_reset = nodes[rp].text; collection_error_fallback = true; collection_error_handled = true;
        collection_validate_error_tree(fallback_root, fallback_env);
        collection_markup(out, fallback_root, fallback_env, row, depth + 1, false, path, store("!__gsx_async_rows[slot].error_visible"));
        if collection_error_depth > 0 { error_node(store("nested Errored boundaries are not supported in async collection rows"), n); }
        collection_error_fallback = false; collection_error_name = Text {}; collection_error_reset = Text {};
        collection_error_depth++; collection_markup(out, content, env, row, depth + 1, false, collection_async_next_path(path), store("__gsx_async_rows[slot].error_visible")); collection_error_depth--;
        if collection_async_local < 0 { error_node(store("Errored content must own the row async result"), nodes[content]); }
        collection_error_name = saved_name; collection_error_reset = saved_reset; collection_error_fallback = saved_fallback; return;
    }
    if collection_async_mode && eq(n.text, "Loading") {
        if row_root { error_node(store("Loading must be inside the row intrinsic root"), n); }
        if !row || n.attrs.count != 1 || n.list.count != 1 { error_node(store("async collection Loading requires one fallback attribute and one content child"), n); }
        let fallback_attr = nodes[edges[n.attrs.head].value]; if !same(fallback_attr.text, store("fallback")) { error_node(store("async collection Loading requires a fallback attribute"), fallback_attr); }
        let fallback = fallback_attr.a; let content = edges[n.list.head].value;
        if nodes[fallback].kind != ELEMENT || nodes[content].kind != ELEMENT || !allowed_tag(nodes[fallback].text) || !allowed_tag(nodes[content].text) { error_node(store("async collection Loading fallback and content must be intrinsic elements"), n); }
        var hidden_attr = nodes[fallback].attrs.head; while hidden_attr >= 0 { let attr = nodes[edges[hidden_attr].value]; if same(attr.text, store("hidden")) { error_node(store("async collection Loading owns the hidden attribute"), attr); } hidden_attr = edges[hidden_attr].next; }
        hidden_attr = nodes[content].attrs.head; while hidden_attr >= 0 { let attr = nodes[edges[hidden_attr].value]; if same(attr.text, store("hidden")) { error_node(store("async collection Loading owns the hidden attribute"), attr); } hidden_attr = edges[hidden_attr].next; }
        collection_markup(out, fallback, env, row, depth + 1, false, path, store("__gsx_async_rows[slot].ready"));
        collection_async_loading_depth++; collection_markup(out, content, env, row, depth + 1, false, collection_async_next_path(path), store("!__gsx_async_rows[slot].ready")); collection_async_loading_depth--;
        return;
    }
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
        if collection_async_mode && (eq(nodes[child.tree].text, "Errored") || eq(nodes[child.tree].text, "Loading")) { error_node(store("async collection boundary components require an intrinsic root"), n); }
        if n.list.count > 0 { error_node(store("collection child components require explicit item props without Children"), n); }
        var child_env = Env {}; var p = n.attrs.head;
        if n.attrs.count != child.props.count { fail("component prop count mismatch"); }
        while p >= 0 {
            let attr = nodes[edges[p].value]; let value = nodes[attr.a];
            if value.kind != NAME || lookup(env, value.text) < 0 { fail("collection component props currently forward the item binding"); }
            let original = env.entries[lookup(env, value.text)];
            if original.kind != PROP && !(original.kind == MEMO && original.field >= 0) && !collection_is_local(original) { error_node(store("collection component props forward the item or a read-only root scalar/record projection"), value); }
            var found = false; var q = child.props.head;
            while q >= 0 { let prop = nodes[edges[q].value]; if same(prop.text, attr.text) { if prop.a != original.value.typ { fail("collection component prop type mismatch"); } found = true; } q = edges[q].next; }
            if !found || lookup(child_env, attr.text) >= 0 { fail("unknown or shadowed component prop"); }
            bind(child_env, Binding { name: attr.text, kind: if original.kind == MEMO && original.field >= 0 { MEMO } else { PROP }, field: if original.kind == MEMO && original.field >= 0 { collection_decl } else if collection_is_local(original) { original.field } else { -1 }, value: original.value }); p = edges[p].next;
        }
        collection_bind_locals(child, child_env, row, n);
        collection_markup(out, child.tree, child_env, row, depth + 1, row_root, path, hidden); return;
    }
    if eq(n.text, "form") || eq(n.text, "select") || eq(n.text, "option") || radio_element(n) { fail("forms currently require the static default profile"); }
    if !allowed_tag(n.text) { error(cat(store("unsupported collection intrinsic "), n.text)); }
    let node_id = collection_node; collection_node++;
    if row { collection_literal(out, cat(store("<"), n.text)); }
    else { collection_literal(out, cat(store("<"), n.text, store(" data-gx-node=\""), number(node_id), store("\""))); }
    if row && hidden.len > 0 {
        collection_literal(out, store(" hidden=\"\""));
        let is_error = find(view(hidden), "error_visible") >= 0;
        collection_bindings.push(CollectionBinding { expression: -1, env: env, row: true, node: node_id, attribute: store("hidden"), path: path, tag: n.text, async_kind: if is_error { if starts_with(view(hidden), "!") { 4 } else { 5 } } else if starts_with(view(hidden), "!") { 2 } else { 1 } });
    }
    // A direct text binding keeps the required DOM (no wrapper spans in tables).
    var child = n.list.head; var dynamic: i64 = -1;
    while child >= 0 { let value = nodes[edges[child].value]; if value.kind == INTERPOLATION { dynamic = value.a; } child = edges[child].next; }
    if dynamic >= 0 {
        if n.list.count != 1 { fail("client collection text bindings currently require one expression as their element's content"); }
        if collection_async_mode && collection_async_uses(dynamic, env) && collection_async_loading_depth == 0 { error_node(store("async collection result reads must stay inside Loading content"), nodes[dynamic]); }
        let error_kind = collection_error_binding_kind(dynamic, env);
        collection_bindings.push(CollectionBinding { expression: dynamic, env: env, row: row, node: node_id, attribute: Text {}, path: path, tag: n.text, async_kind: if error_kind > 0 { error_kind } else if collection_async_mode && collection_async_uses(dynamic, env) { 3 } else { 0 } });
    }
    var p = n.attrs.head;
    while p >= 0 {
        let attr = nodes[edges[p].value]; let value = nodes[attr.a];
        if eq(attr.text, "onClick") || eq(attr.text, "onInput") {
            var reset_handler = false;
            if collection_error_fallback && eq(attr.text, "onClick") && value.kind == HANDLER && value.list.count == 1 {
                let reset_edge = value.list.head; let reset_action = nodes[edges[reset_edge].value];
                reset_handler = reset_action.kind == RESET_ACTION && same(reset_action.text, collection_error_reset);
            }
            if reset_handler {
                let event = collection_events.len; collection_events.push(CollectionEvent { handler: attr.a, env: env, row: row, node: node_id, error_reset: true });
                collection_bindings.push(CollectionBinding { expression: -1, env: env, row: true, node: node_id, attribute: store("data-gx-error-generation"), path: path, tag: n.text, async_kind: 9 });
                collection_literal(out, cat(store(" data-gx-click=\""), number(event), store("\" data-gx-error-generation=\"\""))); p = edges[p].next; continue;
            }
            if collection_async_mode && row && value.kind != HANDLER { error_node(store("async collection row handlers require an event handler"), attr); }
            if collection_error_fallback && eq(attr.text, "onClick") { error_node(store("Errored fallback onClick may only call reset()"), attr); }
            let event = collection_events.len; collection_events.push(CollectionEvent { handler: attr.a, env: env, row: row, node: node_id });
            collection_literal(out, cat(store(if eq(attr.text, "onInput") { " data-gx-input=\"" } else { " data-gx-click=\"" }), number(event), store("\"")));
        } else {
            if collection_async_mode && row && collection_async_uses(attr.a, env) { error_node(store("async collection results support Loading text content, not attributes"), value); }
            if !allowed_attr(attr.text) { error(cat(store("unsupported attribute "), attr.text)); }
            if collection_error_fallback && value.kind != STRING { error_node(store("Errored fallback attributes must be static"), attr); }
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
        if nodes[child_id].kind == ELEMENT { element_index += if collection_async_mode && (eq(nodes[child_id].text, "Loading") || eq(nodes[child_id].text, "Errored")) { 2 } else { 1 }; }
        p = edges[p].next;
    }
    if !eq(n.text, "input") { collection_literal(out, cat(store("</"), n.text, store(">"))); }
}

fn emit_collections(root: Text, support: Text) -> Text {
    collection_async_function = -1; collection_async_local = -1; collection_async_name = Text {}; collection_async_argument = Text {}; collection_async_loading_depth = 0;
    collection_error_depth = 0; collection_error_fallback = false; collection_error_name = Text {}; collection_error_reset = Text {}; collection_error_handled = false;
    collection_root_memos.clear();
    let index = component_index(root);
    if index < 0 || components[index].props.count > 0 { fail("client collection root must be a parameterless component"); }
    let component = components[index];
    var env = Env {}; var globals = Text {}; var p = component.declarations.head;
    while p >= 0 {
        let id = edges[p].value; let decl = declarations[id];
        if decl.kind == EFFECT { if collection_effect_has_cleanup(decl) { fail("whole-collection effects do not support cleanup; place cleanup on a row-local effect"); } p = edges[p].next; continue; }
        if decl.kind != INFERRED { fail("client collection root currently supports source and read-only scalar projection declarations only"); }
        let expression = nodes[decl.expression];
        var scalar_typ: i32 = INT_TYPE;
        if expression.kind == TYPED && !eq(expression.text, "i64") && !eq(expression.text, "bool") && !eq(expression.text, "string") {
            if collection_decl >= 0 { fail("one client collection source is currently supported"); }
            if collection_async_mode && nodes[expression.a].kind == CALL { error_node(store("async collection rows require an empty literal initial collection"), expression); }
            let annotation = view(expression.text); collection_record = record_index(store(annotation[..annotation.len - 5]));
            if collection_record < 0 || (nodes[expression.a].kind != ARRAY && nodes[expression.a].kind != CALL) || (nodes[expression.a].kind == ARRAY && nodes[expression.a].list.count != 0) { fail("client collection source must start with an empty typed array or a synchronous loader call"); }
            collection_decl = id; scalar_typ = LIST_BASE + collection_record;
        } else {
            let value = if expression.kind == TYPED { nodes[expression.a] } else { expression };
            var projection = value;
            if collection_async_mode && (projection.kind == INDEX || (projection.kind == MEMBER && projection.a >= 0 && nodes[projection.a].kind == INDEX)) {
                error_node(store("selected projections require synchronous collections"), projection);
            }
            if projection.kind == INDEX {
                let indexed = projection;
                if collection_decl < 0 || nodes[indexed.a].kind != NAME || !same(nodes[indexed.a].text, declarations[collection_decl].name) || nodes[indexed.b].kind != NAME {
                    error_node(store("selected projections must index the declared collection with an i64 signal"), projection);
                }
                let index_name = nodes[indexed.b].text; let index_binding = lookup(env, index_name);
                if index_binding < 0 || env.entries[index_binding].kind != SIGNAL || env.entries[index_binding].value.typ != INT_TYPE || env.entries[index_binding].field == collection_decl {
                    error_node(store("selected projections require a writable i64 index signal"), nodes[indexed.b]);
                }
                if expression.kind == TYPED { error_node(store("record projections use inferred record types"), expression); }
                let seed_expression = nodes[declarations[collection_decl].expression];
                let seed_value = if seed_expression.kind == TYPED { nodes[seed_expression.a] } else { seed_expression };
                if seed_value.kind == ARRAY { error_node(store("selected projections require a nonempty initial collection helper"), nodes[indexed.a]); }
                collection_root_memos.push(CollectionRootMemo { name: decl.name, index: index_name, field: Text {}, typ: RECORD_BASE + collection_record });
                bind(env, Binding { name: decl.name, kind: MEMO, field: collection_decl, value: Value { code: decl.name, typ: RECORD_BASE + collection_record } });
                p = edges[p].next; continue;
            }
            if projection.kind == MEMBER && nodes[projection.a].kind == NAME {
                let base = lookup(env, nodes[projection.a].text);
                if base >= 0 && env.entries[base].kind == MEMO && env.entries[base].field == collection_decl {
                    if env.entries[base].value.typ != RECORD_BASE + collection_record { error_node(store("selected field projections require a selected record, not a scalar value"), nodes[projection.a]); }
                    let member = record_member(RECORD_BASE + collection_record, projection.text, projection.a);
                    let member_type = nodes[member].a as i32;
                    if member_type != INT_TYPE && member_type != BOOL_TYPE && member_type != STRING_TYPE { error_node(store("selected projections support only i64, bool or bounded string fields"), projection); }
                    if expression.kind == TYPED { let annotated = collection_scalar_annotation(expression); if annotated != member_type { expected_type_error("selected projection annotation does not match its field", decl.name, annotated, member_type, projection); } }
                    var projection_index = Text {};
                    for memo in collection_root_memos { if same(memo.name, nodes[projection.a].text) { projection_index = memo.index; } }
                    collection_root_memos.push(CollectionRootMemo { name: decl.name, index: projection_index, field: projection.text, typ: member_type });
                    bind(env, Binding { name: decl.name, kind: MEMO, field: collection_decl, value: Value { code: decl.name, typ: member_type } });
                    p = edges[p].next; continue;
                }
            }
            if projection.kind == MEMBER && projection.a >= 0 && nodes[projection.a].kind == INDEX {
                let indexed = nodes[projection.a];
                if collection_decl < 0 || nodes[indexed.a].kind != NAME || !same(nodes[indexed.a].text, declarations[collection_decl].name) || nodes[indexed.b].kind != NAME {
                    error_node(store("selected projections must index the declared collection with an i64 signal"), projection);
                }
                let index_name = nodes[indexed.b].text; let index_binding = lookup(env, index_name);
                if index_binding < 0 || env.entries[index_binding].kind != SIGNAL || env.entries[index_binding].value.typ != INT_TYPE || env.entries[index_binding].field == collection_decl {
                    error_node(store("selected projections require a writable i64 index signal"), nodes[indexed.b]);
                }
                let member = record_member(RECORD_BASE + collection_record, projection.text, projection.a);
                let member_type = nodes[member].a as i32;
                if member_type != INT_TYPE && member_type != BOOL_TYPE && member_type != STRING_TYPE { error_node(store("selected projections support only i64, bool or bounded string fields"), projection); }
                if expression.kind == TYPED {
                    let annotated = collection_scalar_annotation(expression);
                    if annotated != member_type { expected_type_error("selected projection annotation does not match its field", decl.name, annotated, member_type, projection); }
                }
                let seed_node = nodes[declarations[collection_decl].expression]; let seed_value = if seed_node.kind == TYPED { nodes[seed_node.a] } else { seed_node };
                if seed_value.kind == ARRAY { error_node(store("selected projections require a nonempty initial collection helper"), nodes[indexed.a]); }
                collection_root_memos.push(CollectionRootMemo { name: decl.name, index: index_name, field: projection.text, typ: member_type });
                scalar_typ = member_type;
                bind(env, Binding { name: decl.name, kind: MEMO, field: collection_decl, value: Value { code: decl.name, typ: member_type } });
                p = edges[p].next; continue;
            }
            if value.kind != NUM && value.kind != BOOL { error_node(store("client collection scalar sources require literal integer/bool seeds or a selected projection"), value); }
            scalar_typ = if value.kind == BOOL { BOOL_TYPE } else { INT_TYPE };
            if expression.kind == TYPED && collection_scalar_annotation(expression) != scalar_typ { expected_type_error("collection source annotation does not match its initializer", decl.name, collection_scalar_annotation(expression), scalar_typ, value); }
            append(collection_sources, id);
        }
        bind(env, Binding { name: decl.name, kind: SIGNAL, field: id, value: Value { code: decl.name, typ: scalar_typ } }); p = edges[p].next;
    }
    if collection_decl < 0 { fail("client collection profile requires signal items: Record[>..] = []"); }
    let items = declarations[collection_decl].name; let record = records[collection_record].name;
    var header: u8[>..] = [];
    header.append("// Generated by the Goose GSX compiler (experimental client collections).\nimport std;\nimport collections_runtime;\nextern fn host_input_value(slot:i64,node:i64,out:u8[:]) -> i64;\nextern fn host_input_value_id(id: const u8[:],out:u8[:]) -> i64;\nvar collection_input_slot:i64=-1; var collection_input_node:i64=-1;\nfn input_text(slot:i64,node:i64) -> gx_collection::String { var bytes:u8[256]=[0;256]; let len=host_input_value(slot,node,bytes); if len<0 || len>bytes.len { return gx_collection::String{}; } return gx_collection::text(bytes[..len]); }\nfn input_text_id(id: const u8[:]) -> gx_collection::String { var bytes:u8[256]=[0;256]; let len=host_input_value_id(id,bytes); if len<0 || len>bytes.len { return gx_collection::String{}; } return gx_collection::text(bytes[..len]); }\nfn inputValue() -> gx_collection::String { return input_text(collection_input_slot,collection_input_node); }\nfn inputValue(id: const u8[:]) -> gx_collection::String { return input_text_id(id); }\n");
    if collection_async_mode { var imports: u8[>..] = []; format(imports, "import ", view(async_program_namespace), ";\nimport ", view(async_compiler::support_namespace), ";\nimport async_tasks from ", view(quoted(async_compiler::runtime_path)), ";\nnamespace tasks=", view(async_program_namespace), "; namespace q=async_tasks;\n//__GSX_COLLECTION_ERROR_IMPORTS__\nextern fn host_input_value("); collection_replace(header, "extern fn host_input_value(", imports); }
    for r in records {
        format(header, "struct ", view(r.name), " {\n"); var q = r.fields.head;
        while q >= 0 { let f = nodes[edges[q].value]; format(header, "    ", view(f.text), ": ", if f.a == STRING_TYPE { "gx_collection::String = gx_collection::String {}" } else if f.a == BOOL_TYPE { "bool = false" } else { "i64 = 0" }, ",\n"); q = edges[q].next; }
        header.append("}\n");
    }
    format(header, "var collection_buffer_0: ", view(record), "[>..] = [];\nvar collection_buffer_1: ", view(record), "[>..] = [];\nvar collection_buffer_2: ", view(record), "[>..] = [];\nvar committed_buffer: i64 = 0;\nvar staged_buffer: i64 = 1;\nvar scratch_buffer: i64 = 2;\nfn collection_buffer(id: i64) -> ", view(record), "[>..]& {\n    if id==0 { return collection_buffer_0; } if id==1 { return collection_buffer_1; } return collection_buffer_2;\n}\nvar cells: ", view(record), "[>..] = [];\nvar plan = gx_collection::Plan {};\nvar pending_items = false;\nvar diagnostic_code: i32 = 0;\nvar disposed = false;\n");
    for memo in collection_root_memos {
        if memo.field.len == 0 { format(header, "var ", view(memo.name), ": ", view(record), " = ", view(record), " {}; var previous_", view(memo.name), ": ", view(record), " = ", view(record), " {};\n"); }
        else if memo.typ == BOOL_TYPE { format(header, "var ", view(memo.name), ": bool=false; var previous_", view(memo.name), ": bool=false;\n"); }
        else if memo.typ == STRING_TYPE { format(header, "var ", view(memo.name), ": gx_collection::String=gx_collection::String{}; var previous_", view(memo.name), ": gx_collection::String=gx_collection::String{};\n"); }
        else { format(header, "var ", view(memo.name), ": i64=0; var previous_", view(memo.name), ": i64=0;\n"); }
    }
    let seed = nodes[declarations[collection_decl].expression];
    let seed_expr = if seed.kind == TYPED { seed.a } else { declarations[collection_decl].expression };
    if nodes[seed_expr].kind == CALL {
        format(header, "fn load_initial_collection() {\n    var seed: ", view(record), "[>..] = ", view(collection_expr(seed_expr, env)), ";\n    if !valid_items(seed) || !valid_projection_items(seed) { diagnostic_code = 1; return; }\n    for &row in seed { collection_buffer(staged_buffer).push(row); }\n}\n");
    }
    p = collection_sources.head;
    while p >= 0 { let decl = declarations[edges[p].value]; let expr = if nodes[decl.expression].kind == TYPED { nodes[decl.expression].a } else { decl.expression };
        format(header, "var ", view(decl.name), " = ", view(collection_expr(expr, env)), ";\nvar next_", view(decl.name), " = ", view(decl.name), ";\nvar pending_", view(decl.name), " = false;\n"); p = edges[p].next;
    }
    header.append("fn valid_projection_items(items: const "); header.append(view(record)); header.append("[:]) -> bool {\n");
    for memo in collection_root_memos {
        format(header, "    let __gsx_projection_check_", view(memo.name), " = if pending_", view(memo.index), " { next_", view(memo.index), " } else { ", view(memo.index), " }; if __gsx_projection_check_", view(memo.name), " < 0 || __gsx_projection_check_", view(memo.name), " >= items.len { return false; }\n");
    }
    header.append("    return true;\n}\n");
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
            format(header, "fn run_collection_effect() { ", view(collection_helper(collection_effect)), "(collection_buffer(committed_buffer)); }\n");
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
    if collection_async_mode {
        let error_imports = if collection_error_handled { store("import async_tasks.failure_scopes;\nimport async_tasks.async_values;\nnamespace failures=failure_scopes;\nnamespace av=async_values;\n") } else { Text {} };
        collection_replace(header, "//__GSX_COLLECTION_ERROR_IMPORTS__\n", view(error_imports));
    }
    header.append(html);
    // Collect event lifecycle sites before local runtime emission: queue and
    // drain helpers are emitted only when this metadata is known.
    for event, event_index in collection_events {
        if event.error_reset { continue; }
        var expanded = nodes[event.handler].list;
        var event_env = event.env;
        if collection_actions_have_callback(expanded, event_env) { expanded = List {}; collection_callback_budget = 0; collection_callback_stack.clear(); collection_expand_actions(expanded, nodes[event.handler].list, collection_events[event_index].env, 0, true); event_env = collection_events[event_index].env; }
        collection_events[event_index].actions = expanded;
        if collection_async_mode && event.row {
            var validate_edge = expanded.head;
            while validate_edge >= 0 {
                let candidate = nodes[edges[validate_edge].value]; let target = lookup(event_env, candidate.text);
                if candidate.kind == COLLECTION_CALLBACK_CAPTURE { validate_edge = edges[validate_edge].next; continue; }
                let scalar_write = candidate.kind == ACTION && !candidate.flag && candidate.a >= 0 && target >= 0 && collection_is_local(event_env.entries[target]) && collection_is_writable_local(event_env.entries[target]) && !collection_async_uses(candidate.a, event_env);
                if candidate.kind == UPDATE || (candidate.kind == ACTION && candidate.a >= 0 && nodes[candidate.a].kind == FLUSH_SCOPE) { error_node(store("async row handlers reject collection updates and return-valued flush scopes"), candidate); }
                else if candidate.kind == REFRESH { if target < 0 || !collection_is_local(event_env.entries[target]) || event_env.entries[target].field != -collection_async_local - 1 { error_node(store("async row handlers require refresh(result) or an independent scalar assignment"), candidate); } }
                else if candidate.kind != FLUSH && !scalar_write && candidate.kind != ON_FLUSH && candidate.kind != ON_SETTLED { error_node(store("async row handlers require refresh(result), flush(), lifecycle hooks or an independent scalar assignment"), candidate); }
                validate_edge = edges[validate_edge].next;
            }
        }
        var edge = expanded.head;
        while edge >= 0 {
            let action = nodes[edges[edge].value];
            if action.kind == ON_FLUSH || action.kind == ON_SETTLED {
                let site = if action.pos >= 0 { action } else { nodes[event.handler] };
                if !event.row { error_node(store("collection lifecycle hooks are only supported inside a For row component"), site); }
                if collection_row_hooks.len >= 16 { error_node(store("at most 16 row lifecycle sites are supported per template"), site); }
                let hook = collection_row_hooks.len;
                collection_row_hooks.push(CollectionRowHook { body: Text {}, kind: action.kind, initial: false });
                let body = collection_hook_body(action.list, event_env, site, if action.kind == ON_SETTLED { store("flush() is not allowed inside row onSettled; its writes join the current flush continuation") } else { store("row onFlush callback bodies support only scalar local assignments without nested flush scopes") }, false, hook);
                collection_row_hooks[hook].body = body;
                if collection_async_mode && action.kind == ON_FLUSH && collection_row_hooks[hook].reads_async { error_node(store("async row onFlush bodies may not read the async result"), site); }
                collection_event_hooks.push(CollectionEventHook { event: event_index, edge: edge, hook: hook });
            }
            edge = edges[edge].next;
        }
    }
    collection_emit_local_runtime(header, record);
    var descriptors: u8[>..] = []; descriptors.push('['); var first_binding = true;
    format(header, "fn row_values(out: u8[>..]&, row: const ", view(record), "&, slot: i64, generation: i64) {\n    gx_collection::packet_number(out,slot,4); gx_collection::packet_number(out,generation,8);\n");
    for binding in collection_bindings {
        if !first_binding { descriptors.push(','); } first_binding = false;
        format(descriptors, "[", binding.node, ",", view(quoted(binding.path)), ",", view(quoted(binding.attribute)), ",", view(quoted(binding.tag)), ",", binding.row, "]");
        if !binding.row { continue; }
        if collection_async_mode && binding.async_kind == 1 { header.append("    gx_collection::packet_value(out,__gsx_async_rows[slot].ready);\n"); }
        else if collection_async_mode && binding.async_kind == 2 { header.append("    gx_collection::packet_value(out,!__gsx_async_rows[slot].ready);\n"); }
        else if collection_async_mode && binding.async_kind == 3 { format(header, "    { var __gsx_async_text:u8[>..]=[]; if __gsx_async_rows[slot].ready { format(__gsx_async_text,", view(collection_expr(binding.expression, binding.env)), "); } gx_collection::packet_value(out,__gsx_async_text); }\n"); }
        else if collection_async_mode && binding.async_kind == 4 { header.append("    gx_collection::packet_value(out,!__gsx_async_rows[slot].error_visible);\n"); }
        else if collection_async_mode && binding.async_kind == 5 { header.append("    gx_collection::packet_value(out,__gsx_async_rows[slot].error_visible);\n"); }
        else if collection_async_mode && binding.async_kind == 6 { header.append("    gx_collection::packet_value(out,__gsx_async_rows[slot].error_info.category as i64);\n"); }
        else if collection_async_mode && binding.async_kind == 7 { header.append("    gx_collection::packet_value(out,__gsx_async_rows[slot].error_info.code as i64);\n"); }
        else if collection_async_mode && binding.async_kind == 8 { header.append("    gx_collection::packet_value(out,av::view(__gsx_async_rows[slot].error_info.message));\n"); }
        else if collection_async_mode && binding.async_kind == 9 { header.append("    gx_collection::packet_value(out,__gsx_async_rows[slot].error_epoch);\n"); }
        else { format(header, "    gx_collection::packet_value(out,", view(collection_expr(binding.expression, binding.env)), ");\n"); }
    }
    descriptors.push(']'); header.append("}\n");
    if collection_async_mode { format(header, "fn valid_items(xs: const ", view(record), "[:]) -> bool { var keys: i64[>..] = []; for &item in xs { keys.push(item.", view(collection_key), "); } if keys.len > 32 { return false; } return gx_collection::valid_keys(plan,keys); }\n"); }
    else { format(header, "fn valid_items(xs: const ", view(record), "[:]) -> bool { var keys: i64[>..] = []; for &item in xs { keys.push(item.", view(collection_key), "); } return gx_collection::valid_keys(plan,keys); }\n"); }
    format(header, "export fn event(id: i32, slot: i32, generation: i64) {\n    if disposed { return; }\n    var row = ", view(record), " {};\n    if slot >= 0 { if slot >= plan.slots.len || !plan.slots[slot].active || plan.slots[slot].generation != generation { return; } row = cells[slot]; }\n");
    for event, i in collection_events { if event.error_reset { format(header, "    if id == ", i, " { return; }\n"); } }
    for event, i in collection_events {
        if event.error_reset { continue; }
        var event_env = collection_events[i].env;
        format(header, "    if id == ", i, " && ", if event.row { "slot >= 0" } else { "slot < 0" }, " {\n");
        var hook_count: i64 = 0;
        for eh in collection_event_hooks { if eh.event == i { hook_count++; } }
        if hook_count > 0 { format(header, "        if !__gsx_preflight_row_hooks(slot,generation,", hook_count, ") { return; }\n"); }
        if hook_count > 0 { header.append("        if diagnostic_code==2 { diagnostic_code=0; }\n"); }
        format(header, "        collection_input_slot = slot; collection_input_node = ", event.node, ";\n");
        var q = collection_events[i].actions.head;
        while q >= 0 {
            let action = nodes[edges[q].value];
            var hook_id: i64 = -1;
            for eh in collection_event_hooks { if eh.event == i && eh.edge == q { hook_id = eh.hook; } }
            if action.kind == COLLECTION_CALLBACK_CAPTURE {
                let capture_type = if action.b == BOOL_TYPE { "bool" } else { "i64" };
                format(header, "        let ", view(action.text), ": ", capture_type, " = ", view(collection_expr(action.a, collection_events[i].env)), ";\n");
            } else if hook_id >= 0 {
                let hook = collection_row_hooks[hook_id];
                format(header, "        if !__gsx_register_row_hook(", if hook.kind == ON_FLUSH { 1 } else { 2 }, ",", hook_id, ",slot,generation) { return; }\n");
            } else if collection_async_mode && event.row && action.kind == REFRESH {
                header.append("        if !__gsx_async_request_refresh(slot,generation) { return; }\n");
            } else if action.kind == UPDATE {
                if !same(action.text, items) { fail("update target must be the owner collection"); }
                format(header, "        {\n            var ", view(action.aux), " .= collection_buffer(scratch_buffer);\n            ", view(action.aux), ".clear();\n            if pending_items { ", view(action.aux), ".append(collection_buffer(staged_buffer)); } else { ", view(action.aux), ".append(collection_buffer(committed_buffer)); }\n");
                // Capture a read-only committed view after scratch reset. The
                // view ends with this block, before a later draft can reset it.
                if !same(action.aux, items) { format(header, "            let ", view(items), ": const ", view(record), "[:] = collection_buffer(committed_buffer)[..];\n"); }
                // Bind the source-level row parameter in the synchronous draft block.
                for binding in event_env.entries[..event_env.count] { if binding.kind == PROP && !collection_is_local(binding) { format(header, "            let ", view(binding.name), " = row;\n"); } }
                for b in event_env.entries[..event_env.count] {
                    if collection_is_local(b) && !same(b.name, action.aux) { format(header, "            let ", view(b.name), "=__gsx_row_local_states[slot].v", -b.field - 1, ";\n"); }
                }
                format(header, view(nodes[action.a].text), "\n            if valid_items(", view(action.aux), ") && valid_projection_items(", view(action.aux), ") { let prior_buffer = staged_buffer; staged_buffer = scratch_buffer; scratch_buffer = prior_buffer; pending_items = true; diagnostic_code = 0; } else { diagnostic_code = 1; gx_collection::host_schedule_flush(); return; }\n        }\n");
            } else if action.kind == FLUSH { header.append("        flush();\n        if disposed { return; }\n        if slot >= 0 { if !plan.slots[slot].active || plan.slots[slot].generation != generation { return; } row = cells[slot]; }\n"); }
            else if action.kind == ACTION && !action.flag && action.a >= 0 && nodes[action.a].kind == FLUSH_SCOPE {
                let scope = nodes[action.a]; let target = lookup(event_env, action.text);
                if target < 0 || event_env.entries[target].kind != SIGNAL || event_env.entries[target].field == collection_decl {
                    error_node(store("collection flush result target must be a writable scalar signal"), action);
                    q = edges[q].next; continue;
                }
                let typ = event_env.entries[target].value.typ;
                if typ != INT_TYPE && typ != BOOL_TYPE {
                    error_node(store("collection flush result targets require i64 or bool signals"), action);
                    q = edges[q].next; continue;
                }
                if scope.a < 0 { error_node(store("collection flush result requires a final expression"), scope); q = edges[q].next; continue; }
                // Collection declaration ids are not serialized field slots.
                // Type-check as values, without constructing signal dependency masks.
                let inferred_type = collection_type(scope.a, event_env);
                if inferred_type != typ {
                    error_node(store("collection flush result expression type does not match its target signal"), nodes[scope.a]);
                    q = edges[q].next; continue;
                }
                let result = collection_expr(scope.a, event.env);
                let result_type = if typ == BOOL_TYPE { "bool" } else { "i64" };
                format(header, "        { let __gsx_collection_flush_result_", q, ": ", result_type, " = ", view(result), ";\n            flush();\n            if disposed { return; }\n            if slot >= 0 { if !plan.slots[slot].active || plan.slots[slot].generation != generation { return; } row = cells[slot]; }\n");
                collection_assign(header, event_env.entries[target], action.text, cat(store("__gsx_collection_flush_result_"), number(q))); header.append("        }\n");
            }
            else {
                let entry = lookup(event_env, action.text);
                if entry >= 0 && event_env.entries[entry].kind == MEMO && event_env.entries[entry].field >= 0 { error_node(store("selected projections are read-only"), action); }
                if entry < 0 || event_env.entries[entry].kind != SIGNAL || event_env.entries[entry].field == collection_decl || action.flag { error_node(store("collection assignments require a writable source signal; props and derived signals are read-only"), action); }
                let b = event_env.entries[entry];
                if collection_is_local(b) {
                    collection_local_deps(action.a, event.env);
                    let typ = collection_type(action.a, event.env); if typ != b.value.typ { expected_type_error("row-local assignment type does not match its signal", action.text, b.value.typ, typ, action); }
                }
                collection_assign(header, b, action.text, collection_expr(action.a, event_env));
            }
            q = edges[q].next;
        }
        header.append("        gx_collection::host_schedule_flush(); return;\n    }\n");
    }
    header.append("}\nexport fn flush() {\n    if disposed { return; }\n    let previous_item_count = collection_buffer(committed_buffer).len;\n");
    for memo in collection_root_memos {
        format(header, "    let __gsx_projection_index_", view(memo.name), " = if pending_", view(memo.index), " { next_", view(memo.index), " } else { ", view(memo.index), " };\n");
        format(header, "    let __gsx_projection_len_", view(memo.name), " = if pending_items { collection_buffer(staged_buffer).len } else { collection_buffer(committed_buffer).len };\n");
        format(header, "    if __gsx_projection_index_", view(memo.name), " < 0 || __gsx_projection_index_", view(memo.name), " >= __gsx_projection_len_", view(memo.name), " { diagnostic_code = 1; return; }\n");
        format(header, "    previous_", view(memo.name), " = ", view(memo.name), ";\n");
    }
    if collection_root_memos.len > 0 {
        header.append("    if pending_items { diagnostic_code = 0; }\n");
        p = collection_sources.head;
        while p >= 0 { let source_name = declarations[edges[p].value].name; format(header, "    if pending_", view(source_name), " { diagnostic_code = 0; }\n"); p = edges[p].next; }
    }
    p = collection_sources.head;
    while p >= 0 { let name = declarations[edges[p].value].name;
        format(header, "    let previous_", view(name), " = ", view(name), "; if pending_", view(name), " { ", view(name), " = next_", view(name), "; pending_", view(name), " = false; }\n"); p = edges[p].next;
    }
    var scan = store("items_changed");
    var scalar_scan = store("false");
    for binding in collection_bindings {
        if binding.row {
            if collection_async_mode && binding.async_kind > 0 { scan = store("true"); continue; }
            let delta = collection_delta(binding.expression, binding.env, false);
            // Combined data/scalar commits must also refresh clean rows whose
            // scalar inputs changed. Opaque expressions conservatively scan.
            scalar_scan = collection_any(scalar_scan, delta);
            if collection_key_source(binding).len == 0 { scan = collection_any(scan, delta); }
        }
    }
    if collection_locals.len > 0 { scan = collection_any(scan, store("__gsx_local_updates")); }
    header.append("    let items_changed = pending_items;\n    var semantic_items_changed = items_changed;\n    var structure_changed = false; dirty_positions.clear();\n");
    if collection_effect.len > 0 {
        format(header, "    if pending_items {\n        let incoming: const ", view(record), "[:] = collection_buffer(staged_buffer)[..]; let prior: const ", view(record), "[:] = collection_buffer(committed_buffer)[..];\n        semantic_items_changed = incoming.len != prior.len;\n        if !semantic_items_changed { for i in incoming.len { if !same_row(incoming[i],prior[i]) { semantic_items_changed = true; break; } } }\n    }\n");
    }
    format(header, "    if pending_items {\n        let prior_buffer = committed_buffer; committed_buffer = staged_buffer; staged_buffer = prior_buffer;\n        collection_buffer(staged_buffer).clear(); pending_items = false;\n        var keys: i64[>..] = []; for &row in collection_buffer(committed_buffer) { keys.push(row.", view(collection_key), "); }\n        structure_changed = !gx_collection::same_keys(plan,keys); if structure_changed { gx_collection::reconcile(plan,keys); if disposed { return; } } cells.resize(plan.slots.len, ", view(record), " {});\n    }\n    var ", view(items), " .= collection_buffer(committed_buffer);\n    var out: u8[>..] = []; var before: i32 = -1;\n    let item_count = ", view(items), ".len;\n    var full_refresh = structure_changed || ", view(scalar_scan), ";\n    if items_changed && !full_refresh { for slot,position in plan.order { if !same_row(", view(items), "[position],cells[slot]) { dirty_positions.push(position); if dirty_positions.len>=32 && dirty_positions.len*8>=plan.order.len { full_refresh=true; dirty_positions.clear(); break; } } } }\n    if ", view(scan), " {\n    var index = if full_refresh { plan.order.len } else { dirty_positions.len };\n    while index > 0 {\n        index--; let position = if full_refresh { index } else { dirty_positions[index] }; let slot = plan.order[position];\n        if plan.slots[slot].fresh {\n            var first = index;\n            while first > 0 && index-first+1 < gx_collection::INSERT_BATCH_SIZE && plan.slots[plan.order[first-1]].fresh { first--; }\n            out.clear(); gx_collection::packet_number(out,index-first+1,4);\n            for offset in index-first+1 {\n                let position = first+offset; let fresh_slot = plan.order[position];\n                let fresh_row: const ", view(record), "& = ", view(items), "[position];\n                row_values(out,fresh_row,fresh_slot,plan.slots[fresh_slot].generation);\n                cells[fresh_slot] = fresh_row; plan.slots[fresh_slot].fresh = false; plan.slots[fresh_slot].keep = true;\n            }\n            gx_collection::host_collection_clone(before,out); if disposed { return; }\n            before = plan.order[first] as i32; index = first;\n        } else {\n            let row: const ", view(record), "& = ", view(items), "[position]; let old_row: const ", view(record), "& = cells[slot];\n");
    var projection_needle:      u8[>..] = []; format(projection_needle, "    var ", view(items), " .= collection_buffer(committed_buffer);\n");
    var projection_replacement: u8[>..] = [];
    for memo in collection_root_memos {
        if memo.field.len == 0 { format(projection_replacement, "    ", view(memo.name), " = collection_buffer(committed_buffer)[", view(memo.index), "];\n"); }
        else { format(projection_replacement, "    ", view(memo.name), " = collection_buffer(committed_buffer)[", view(memo.index), "].", view(memo.field), ";\n"); }
    }
    projection_replacement.append("    var "); projection_replacement.append(view(items)); projection_replacement.append(" .= collection_buffer(committed_buffer);\n");
    collection_replace(header, projection_needle, projection_replacement);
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
        format(header, "    if ", view(collection_unequal(binding.expression, binding.env, next, previous)), " { out.clear(); gx_collection::raw_value(out,", view(next), "); ");
        format(header, "gx_collection::host_collection_binding(-1,", i, " as i32,out); if disposed { return; } }\n");
    }
    if collection_row_effects.len > 0 { header.append("    __gsx_run_row_effects(); if disposed { return; }\n"); }
    if collection_effect.len > 0 { format(header, "    if semantic_items_changed || !collection_effect_initialized { run_collection_effect(); collection_effect_initialized = true; }\n"); }
    header.append("}\nexport fn diagnostic() -> i32 { return diagnostic_code; }\nexport fn row_count() -> i64 { return plan.order.len; }\nexport fn dispose() { disposed = true; }\nfn main() { ");
    if nodes[seed_expr].kind == CALL { header.append("load_initial_collection(); if diagnostic_code == 0 { pending_items = true; } "); }
    header.append("if diagnostic_code != 0 { return; } var html: u8[>..] = []; root_html(html); gx_collection::host_collection_mount(html); html.clear(); row_template(html);\n");
    format(header, "    gx_collection::host_collection_template(html,", view(quoted(store(descriptors))), ");\n");
    if nodes[seed_expr].kind == CALL || collection_effect.len > 0 { header.append("    flush();\n"); }
    header.append("}\n");
    collection_extend_locals(header, record, items);
    if collection_row_cleanups.len > 0 || collection_row_setup_cleanups.len > 0 {
        var reconcile_replacement: u8[>..] = []; reconcile_replacement.append("structure_changed = !gx_collection::same_keys(plan,keys); if structure_changed { ");
        if collection_row_setup_cleanups.len > 0 { reconcile_replacement.append("__gsx_cleanup_row_setup_removed(keys); "); }
        if collection_row_cleanups.len > 0 { reconcile_replacement.append("__gsx_cleanup_removed(keys); "); }
        reconcile_replacement.append("if disposed { return; } gx_collection::reconcile(plan,keys);");
        collection_replace(header, "structure_changed = !gx_collection::same_keys(plan,keys); if structure_changed { gx_collection::reconcile(plan,keys);", reconcile_replacement);
    }
    if collection_row_cleanups.len > 0 || collection_row_hooks.len > 0 || collection_async_mode {
        var disposal: u8[>..] = []; disposal.append("export fn dispose() { if disposed { return; } disposed = true; ");
        if collection_row_hooks.len > 0 { disposal.append("__gsx_clear_row_hook_queue(); "); }
        if collection_async_mode { disposal.append("__gsx_async_dispose(); "); }
        if collection_row_setup_cleanups.len > 0 { disposal.append("for slot in plan.order { __gsx_cleanup_row_setup(slot); } "); }
        if collection_row_cleanups.len > 0 { disposal.append("__gsx_dispose_row_effects(); "); }
        disposal.append("}"); collection_replace(header, "export fn dispose() { disposed = true; }", disposal);
    }
    if collection_row_hooks.len > 0 && !collection_async_mode {
        collection_replace(header, "export fn flush() {", "fn __gsx_publish_collection() {");
        header.append("var __gsx_collection_draining=false;\nexport fn flush() { if disposed || __gsx_collection_draining { return; } __gsx_collection_draining=true; loop { __gsx_publish_collection(); if disposed { break; } if __gsx_run_one_row_flush() { continue; } if __gsx_run_row_settled() { continue; } break; } __gsx_collection_draining=false; }\n");
    }
    if collection_async_mode {
        if collection_async_function < 0 || collection_async_local < 0 { fail("async collection row requires one async result signal"); }
        var reset_ids: i64[>..] = [];
        for event, i in collection_events { if event.error_reset { reset_ids.push(i); } }
        header.append(view(collection_async::runtime(collection_async_function, record, collection_async_argument, collection_error_handled, reset_ids)));
        var items_needle:  u8[>..] = []; format(items_needle, "    var ", view(items), " .= collection_buffer(committed_buffer);\n");
        var visible_items: u8[>..] = []; format(visible_items, "    var ", view(items), " .= __gsx_async_items;\n");
        if collection_locals.len > 0 {
            collection_replace(header, items_needle, visible_items, true);
            var async_publish: u8[>..] = []; async_publish.append("    let __gsx_async_updates=__gsx_async_prepare_and_publish(collection_buffer(committed_buffer)); if disposed { return; }\n    let __gsx_local_updates=__gsx_publish_row_local_state(__gsx_async_items);\n");
            collection_replace(header, "    let __gsx_local_updates=__gsx_publish_row_local_state(collection_buffer(committed_buffer));\n", async_publish, true);
        } else {
            var async_publish: u8[>..] = []; async_publish.append("    let __gsx_async_updates=__gsx_async_prepare_and_publish(collection_buffer(committed_buffer)); if disposed { return; }\n");
            async_publish.append(visible_items); collection_replace(header, items_needle, async_publish, true);
        }
        collection_replace(header, "var full_refresh = structure_changed || ", "var full_refresh = structure_changed || __gsx_async_updates || ", true);
        collection_replace(header, "if items_changed { cells[slot] = row; }", "if items_changed || __gsx_async_updates { cells[slot] = row; }", true);
        collection_replace(header, "gx_collection::reconcile(plan,keys);", "__gsx_async_retire(keys); gx_collection::reconcile(plan,keys);", true);
        collection_replace(header, "export fn flush() {", "fn __gsx_publish_collection() {", true);
        header.append("var __gsx_async_draining=false;\nexport fn flush(){if disposed||__gsx_async_draining{return;}__gsx_async_draining=true;loop{__gsx_publish_collection();if disposed{break;}");
        if collection_row_hooks.len > 0 { header.append("if __gsx_run_one_row_flush(){continue;}if __gsx_run_row_settled(){continue;}"); }
        header.append("break;}__gsx_async_draining=false;}\n");
    }
    return store(header);
}
