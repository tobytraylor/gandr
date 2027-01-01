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
struct Value { code: Text = Text {}, typ: i32 = INT_TYPE, deps: u64 = 0, leaf_deps: u64 = 0, leaf_sources: u64 = 0, unfiltered_deps: u64 = 0, leaf_complete: bool = false, leaf_root_type: i32 = -1, leaf_path: Text = Text {}, active_deps: Text = Text {}, root: i64 = -1, projection_bounds: i64 = -1, member_path: Text = Text {}, latest_field: i64 = -1, pending_field: i64 = -1, callback: i64 = -1, callback_type: i32 = INT_TYPE, callback_result_type: i32 = RESET_TYPE, literal_bytes: i64 = -1, children: i64 = -1, resource: i32 = -1, resource_contract: i32 = -1, resource_op: i32 = 0 }
struct Binding { name: Text = Text {}, kind: i32 = 0, field: i64 = -1, value: Value = Value {}, declaration: i64 = -1 }
struct Env { entries: Binding[128] = [Binding {}; 128], count: i64 = 0 }
// Compile-time composition handles capture lexical bindings, never runtime pointers.
struct ChildSlot { tree: List, env: Env, component: i64, lexical_instance: i64, depth: i64, attached: bool = false, optional: bool = false }
var child_slots:      ChildSlot[>..] = [];
var lexical_instance: i64            = -1;
var output_depth:     i64            = 0;
struct BoundCallback { name: Text, param: Text, param_type: i32 = INT_TYPE, result_type: i32 = RESET_TYPE, body: List, env: Env, owner: i64 = -1 }
struct SelectedProjection { source: i64, index: i64, guard_field: i64 = -1, guard_when: bool = true }
var selected_projections: SelectedProjection[>..] = [];
// Immutable compiler-only expression metadata. Leaves name source/index pairs;
// union nodes share eager subexpressions without copying lists into every Value.
struct ProjectionBounds { source: i64 = -1, index: i64 = -1, left: i64 = -1, right: i64 = -1, origin: i64 = -1, guard_field: i64 = -1, guard_when: bool = true }
var projection_nodes:      ProjectionBounds[>..] = [];
var projection_registered: bool[>..]             = [];
fn default_projection_profile() -> bool { return !collection_mode && !async_view_mode && !actions_mode && !stream_output_mode; }
fn projection_context() -> bool {
    return default_projection_profile() && !in_event && !in_effect_apply && !in_draft && current_owner < 0 && current_branch < 0 && current_loading < 0 && current_error < 0;
}
fn projection_budget(origin: i64) {
    if projection_nodes.len >= 4096 { error_node(store("selected expression bounds exceed the 4096-node compiler budget"), nodes[origin]); }
}
fn projection_leaf(list: const Value&, index: const Value&, origin: i64) -> i64 {
    if !projection_context() || list.root < 0 || index.root < 0 || list.root >= fields.len || index.root >= fields.len { return -1; }
    if fields[list.root].kind != SIGNAL || fields[index.root].kind != SIGNAL || fields[list.root].owner >= 0 || fields[index.root].owner >= 0 { return -1; }
    for bounds, id in projection_nodes { if bounds.source == list.root && bounds.index == index.root && bounds.guard_field < 0 { return id; } }
    projection_budget(origin); let id = projection_nodes.len;
    projection_nodes.push(ProjectionBounds { source: list.root, index: index.root, origin: origin }); projection_registered.push(false); return id;
}
fn projection_union(a: i64, b: i64) -> i64 {
    if a < 0 { return b; } if b < 0 || a == b { return a; }
    let left = min(a, b); let right = max(a, b);
    for bounds, id in projection_nodes { if bounds.source < 0 && bounds.left == left && bounds.right == right { return id; } }
    let origin = projection_nodes[left].origin;
    projection_budget(origin); let id = projection_nodes.len;
    projection_nodes.push(ProjectionBounds { left: left, right: right, origin: origin }); projection_registered.push(false); return id;
}
recursive fn register_projection_bounds(id: i64, depth: i64 = 0) {
    if id < 0 { return; }
    if projection_registered[id] { return; }
    projection_registered[id] = true;
    let bounds = projection_nodes[id];
    if depth > 256 { error_node(store("selected expression bounds exceed depth 256"), nodes[bounds.origin]); }
    if bounds.source >= 0 {
        // Each leaf is interned by its sources and guard. Eager and guarded
        // reads of the same pair remain independently validated.
        selected_projections.push(SelectedProjection { source: bounds.source, index: bounds.index, guard_field: bounds.guard_field, guard_when: bounds.guard_when });
        return;
    }
    register_projection_bounds(bounds.left, depth + 1); register_projection_bounds(bounds.right, depth + 1);
}
fn projection_condition(id: i64, value: const Value&, env: const Env&) -> i64 {
    if !projection_context() || value.root < 0 || nodes[id].kind != NAME { return -1; }
    let binding = lookup(env, nodes[id].text);
    if binding < 0 || env.entries[binding].kind != SIGNAL || fields[value.root].owner >= 0 { return -1; }
    return value.root;
}
fn guarded_projection(arm_id: i64, value: const Value&, guard_field: i64, guard_when: bool) -> i64 {
    if guard_field < 0 || value.projection_bounds < 0 { return -1; }
    let arm = nodes[arm_id];
    if arm.kind != MEMBER || nodes[arm.a].kind != INDEX { return -1; }
    let leaf = projection_nodes[value.projection_bounds];
    if leaf.source < 0 || leaf.guard_field >= 0 { return -1; }
    for bounds, id in projection_nodes {
        if bounds.source == leaf.source && bounds.index == leaf.index && bounds.guard_field == guard_field && bounds.guard_when == guard_when { return id; }
    }
    projection_budget(arm_id); let id = projection_nodes.len;
    projection_nodes.push(ProjectionBounds { source: leaf.source, index: leaf.index, origin: arm_id, guard_field: guard_field, guard_when: guard_when });
    projection_registered.push(false);
    return id;
}
fn capture_projection_bounds(value: const Value&) {
    if projection_context() && value.deps != 0 { register_projection_bounds(value.projection_bounds); }
}
fn validate_initial_guarded_projections() {
    for projection in selected_projections {
        if projection.guard_field < 0 { continue; }
        let source = fields[projection.source].origin; let index = fields[projection.index].origin;
        let guard_origin = fields[projection.guard_field].origin;
        if source < 0 || index < 0 || guard_origin < 0 { continue; }
        let list = nodes[source]; let initial_index = nodes[index]; let initial_guard = nodes[guard_origin];
        if list.kind != ARRAY || initial_guard.kind != BOOL || (initial_guard.a != 0) != projection.guard_when { continue; }
        var index_literal = initial_index.text;
        if initial_index.kind == UNARY && eq(initial_index.text, "-") && nodes[initial_index.a].kind == NUM {
            index_literal = cat(store("-"), nodes[initial_index.a].text);
        } else if initial_index.kind != NUM { continue; }
        let value, exact = parse_int(view(index_literal));
        if exact && (value < 0 || value >= list.list.count) {
            var message: u8[>..] = [];
            format(message, "initial selection index ", value, " is outside the ", list.list.count, "-item list; initialize a valid index or keep the branch inactive");
            error_node(store(message), initial_index);
        }
    }
}
struct CallbackScope { declaration: i64, instance: i64, env: Env, owner: i64 = -1 }
fn lookup(env: const Env&, name: Text) -> i64 {
    for i in env.count { if same(env.entries[i].name, name) { return i; } }
    return -1;
}
fn expected_type_message(prefix: const u8[:], name: Text, expected: i32, actual: i32) -> Text {
    let expected_name = async_compiler::source_type_name(expected); let actual_name = async_compiler::source_type_name(actual); var message: u8[>..] = [];
    format(message, prefix, ": ", view(name), " expects ", view(expected_name), ", received ", view(actual_name)); return store(message);
}
fn expected_type_error(prefix: const u8[:], name: Text, expected: i32, actual: i32, source_node: const Node&) {
    error_node(expected_type_message(prefix, name, expected, actual), source_node);
}
fn missing_prop_message(component: Text, prop: Text) -> Text {
    return cat(component, store(" expects props matching its declaration; missing "), prop);
}
fn component_function_name_hint() {
    var message: u8[>..] = []; message.append("available function names: "); var count: i64 = 0;
    for function in async_compiler::functions {
        if function.external || function.mutation || (function.server_only && !function.server) { continue; }
        if count == 16 { message.append(", ..."); break; }
        if count > 0 { message.append(", "); } message.append(view(function.name)); count++;
    }
    if count == 0 { message.append("(none)"); }
    hint(message);
}
fn literal_zero_divisor(id: i64) -> bool {
    if id < 0 { return false; }
    let n = nodes[id];
    if n.kind == NUM { let value, ok = parse_int(view(n.text)); return ok && value == 0; }
    if n.kind == UNARY && eq(n.text, "-") && n.a >= 0 && nodes[n.a].kind == NUM {
        let value, ok = parse_int(view(nodes[n.a].text)); return ok && value == 0;
    }
    return false;
}
fn callback_arity_error(name: Text, expected: i64, actual: i64, call: const Node&) {
    error_node(cat(store("callback "), name, store(" expects "), number(expected), if expected == 1 { store(" argument, received ") } else { store(" arguments, received ") }, number(actual)), call);
}
fn callback_signature(parameter: i32, result: i32) -> Text {
    let input = if parameter == RESET_TYPE { Text {} } else { async_compiler::source_type_name(parameter) };
    let signature = cat(store("fn("), input, store(")"));
    return if result == RESET_TYPE { signature } else { cat(signature, store(" -> "), async_compiler::source_type_name(result)) };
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
fn binding_name_hint(env: const Env&, local_name: Text = Text {}) {
    var out: u8[>..] = []; out.append("available bindings: "); var count: i64 = 0;
    for i in env.count {
        if env.entries[i].kind == SETTER { continue; }
        if count > 0 { out.append(", "); } out.append(view(env.entries[i].name)); count++;
        if count >= 16 { if env.count > i + 1 { out.append(", ..."); } break; }
    }
    if local_name.len > 0 && count < 16 {
        var present = false; for i in env.count { if env.entries[i].kind != SETTER && same(env.entries[i].name, local_name) { present = true; } }
        if !present { if count > 0 { out.append(", "); } out.append(view(local_name)); }
    }
    if count == 0 && local_name.len == 0 { out.append("(none)"); }
    hint(out);
}
fn component_name_like(name: Text) -> bool {
    if name.len == 0 { return false; }
    let c = view(name)[0]; return c >= 'A' && c <= 'Z';
}
fn bind(env: Env&, binding: Binding) {
    if env.count >= 128 { fail("component binding limit exceeded"); }
    env.entries[env.count] = binding; env.count++;
}
struct Field { instance: i64, name: Text, kind: i32, value: Value, owner: i64 = -1, origin: i64 = -1 }
struct Instruction { field: i64, code: Text, kind: i32 = ACTION, inline_flush: bool = false }
struct Event { instance: i64, instructions: List, owner: i64 = -1, payload: i32 = 0, preview_start: i64 = 0, preview_count: i64 = 0, lifecycle_count: i64 = 0 }
struct LifecycleHook { kind: i32, body: Text = Text {}, writes: u64 = 0, owner: i64 = -1, pos: i64 = -1, initial: bool = false, origin: Node = Node {} }
struct ActionTarget { field: i64, pending: i64 = -1 }
struct ActionCall { target: i64, function: i64, argument_base: i64 = 0, arity: i32 = 0, event: i64 = -1, source: i64 = -1 }
struct ViewBinding { instance: i64 = -1, kind: i32, value: Value, node: i64 = -1, name: Text = Text {}, owner: i64 = -1 }
fn add_view_binding(binding: ViewBinding) { capture_projection_bounds(binding.value); bindings.push(binding); }
// Ref slots are browser-only logical handles. They have no State field.
struct RefSlot { name: Text, interface_name: Text, node: i64 = -1 }
var ref_slots: RefSlot[>..] = [];
struct Instance { name: Text, props: Env, parent: i64 = -1, branch: i64 = -1, loading: i64 = -1, errored: i64 = -1, error_fallback: bool = false }
struct Effect { instance: i64, trigger: Value, body: Text, owner: i64 = -1, apply: Text = Text {}, cleanup_start: i64 = 0, cleanup_count: i64 = 0, cleanup_arg_start: i64 = 0 }
struct KeyedGroup {
    source:   Value, key: Text, key_expr: Text = Text {}, typ: i32, key_type: i32 = INT_TYPE,
    capacity: i64                              = 8, parent_owner: i64 = -1,
    items:    i64[8]                           = [-1; 8], rows: Text[8] = [Text {}; 8],
}
var keyed_groups:  KeyedGroup[>..] = [];
var form_controls: bool            = false; var current_select: Value = Value {}; var in_select: bool = false;
fn forms_profile() -> bool { return form_controls; }
var current_owner:     i64 = -1;
var current_component: i64 = -1;
var current_instance:  i64 = -1;
struct ConditionalBranch { condition: Value, keyed: bool = false, key: Value = Value {}, parent: i64 = -1, first: i64 = -1, end: i64 = -1, html: Text = Text {}, keyed_origin: i64 = -1 }
fn keyed_conditions() -> bool { for b in conditional_branches { if b.keyed { return true; } } return false; }
fn nested_keyed() -> bool { for group in keyed_groups { if group.parent_owner >= 0 { return true; } } return false; }
var conditional_branches: ConditionalBranch[>..] = [];
var current_branch:       i64                    = -1;
fn resource_contract_index(name: Text, operation: i32) -> i32 {
    for resource, i in resource_contracts {
        let target = if operation == 0 { cat(resource.issuer.module, store("::"), resource.issuer.name) } else if operation == 1 { cat(resource.consume.module, store("::"), resource.consume.name) } else { cat(resource.cleanup.module, store("::"), resource.cleanup.name) };
        if same(name, target) { return i as i32; }
    }
    return -1;
}
struct LoadingBoundary { first: i64, end: i64 = -1, branch: i64 = -1, parent: i64 = -1, html: Text = Text {}, fallback: Text = Text {}, errored: i64 = -1, origin: Node = Node {} }
var loading_boundaries: LoadingBoundary[>..] = [];
var current_loading:    i64                  = -1;
// Reveal coordinates direct Loading slots; it never schedules their work.
const REVEAL_SEQUENTIAL: i32 = 1; const REVEAL_TOGETHER: i32 = 2; const REVEAL_NATURAL: i32 = 3;
struct RevealGroup { parent: i64 = -1, order: i32 = REVEAL_SEQUENTIAL, collapsed: bool = false, members: i64[8] = [-1; 8], count: i64 = 0, origin: Node = Node {} }
var reveal_groups: RevealGroup[>..] = []; var current_reveal: i64 = -1;
fn nested_reveal() -> bool { for group in reveal_groups { if group.parent >= 0 { return true; } } return false; }
fn reveal_member(boundary: i64) -> bool { for group in reveal_groups { for i in group.count { if group.members[i] == boundary { return true; } } } return false; }
struct ErrorBoundary { parent: i64 = -1, first: i64, end: i64 = -1, branch: i64 = -1, html: Text = Text {}, fallback: Text = Text {}, fallback_first: i64 = -1, fallback_end: i64 = -1, loading: i64 = -1, origin: Node = Node {} }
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
var fields:                    Field[>..]         = [];
var instructions:              Instruction[>..]   = [];
var events:                    Event[>..]         = [];
var lifecycle_hooks:           LifecycleHook[>..] = [];
var bindings:                  ViewBinding[>..]   = [];
var class_tokens:              Text[>..]          = [];
var instances:                 Instance[>..]      = [];
var effects:                   Effect[>..]        = [];
var effect_cleanup_calls:      Text[>..]          = [];
var effect_cleanup_types:      i32[>..]           = [];
var effect_cleanup_args:       Text[>..]          = [];
var effect_cleanup_arg_counts: i32[>..]           = [];
var effect_cleanup_arg_types:  i32[>..]           = [];
var action_targets:            ActionTarget[>..]  = [];
var action_calls:              ActionCall[>..]    = [];
var action_arguments:          Value[>..]         = [];
var imported_call_arguments:   Value[>..]         = [];
fn action_call_argument(call: const ActionCall&, index: i64) -> Value { return action_arguments[call.argument_base + index]; }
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
var event_preview_start: i64        = 0;
var in_event:            bool       = false;
var in_draft:            bool       = false;
// UI latest is deliberately narrower than event preview: it marks a direct
// scalar control binding for the async owner publisher.  The touch counter
// prevents the marker from being silently discarded by mixed expressions.
var ui_latest_allowed:   bool    = false;
var ui_latest_touches:   i64     = 0;
var ui_latest_seen:      bool    = false;
var ui_latest_site:      Node    = Node {};
var ui_pending_allowed:  bool    = false;
var ui_pending_touches:  i64     = 0;
var ui_pending_seen:     bool    = false;
var ui_pending_site:     Node    = Node {};
var update_index_active: bool    = false;
var update_draft_name:   Text    = Text {};
var update_index_node:   i64     = -1;
var html_code:           u8[>..] = [];
// Literal bytes accumulate until a dynamic statement or captured subtree boundary.
var html_static:     u8[>..]  = [];
var next_node_id:    i64      = 0;
var component_stack: Text[32] = [Text {}; 32];
// Loading fallback component expansion is compiler-only: expanded nodes are
// lowered as ordinary intrinsic markup and never become runtime instances.
var fallback_component_stack:         Text[32]           = [Text {}; 32];
var fallback_component_depth:         i64                = 0;
var fallback_expansion_nodes:         i64                = 0;
var fallback_expansion_literal_bytes: i64                = 0;
var bound_callbacks:                  BoundCallback[>..] = [];
var callback_scopes:                  CallbackScope[>..] = [];
const CALLBACK_ACTION:    i32 = 2;
const REFRESH_ACTION:     i32 = 3;
const LIFECYCLE_REGISTER: i32 = 73;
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
// Shared expression guard for callback projections and active dependency masks.
// Resource references and opaque calls are conservative in both contexts.
// mask_recheck additionally rejects reads whose values may have been produced
// by untrack or by a live prop/context: masks run later, outside the original
// expression evaluation, so reevaluating those reads can select a stale branch.
recursive fn expression_has_call_or_resource(id: i64, env: const Env&, mask_recheck: bool = false) -> bool {
    if id < 0 { return false; }
    let n = nodes[id];
    if n.kind == CALL { return true; }
    if n.kind == NAME || n.kind == READ {
        let binding = lookup(env, n.text);
        if binding >= 0 && env.entries[binding].value.resource >= 0 { return true; }
        if mask_recheck && binding >= 0 && (env.entries[binding].kind == PROP || env.entries[binding].kind == CONTEXT) { return true; }
        return false;
    }
    if mask_recheck && n.kind == UNTRACK { return true; }
    if n.kind == BINARY && ((n.a >= 0 && expression_has_call_or_resource(n.a, env, mask_recheck)) || (n.b >= 0 && expression_has_call_or_resource(n.b, env, mask_recheck))) { return true; }
    if n.kind == CONDITIONAL && ((n.a >= 0 && expression_has_call_or_resource(n.a, env, mask_recheck)) || (n.b >= 0 && expression_has_call_or_resource(n.b, env, mask_recheck)) || (n.c >= 0 && expression_has_call_or_resource(n.c, env, mask_recheck))) { return true; }
    if (n.kind == UNARY || n.kind == MEMBER || n.kind == UNTRACK || n.kind == LATEST || n.kind == TYPED) && n.a >= 0 && expression_has_call_or_resource(n.a, env, mask_recheck) { return true; }
    if n.kind == INDEX && ((n.a >= 0 && expression_has_call_or_resource(n.a, env, mask_recheck)) || (n.b >= 0 && expression_has_call_or_resource(n.b, env, mask_recheck))) { return true; }
    var p = n.list.head;
    while p >= 0 { if expression_has_call_or_resource(edges[p].value, env, mask_recheck) { return true; } p = edges[p].next; }
    return false;
}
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
    for call in action_calls {
        let event = events[call.event];
        var cursor = event.instructions.head;
        while cursor >= 0 {
            let instruction = instructions[edges[cursor].value];
            if instruction.kind == SERVER_ACTION_INSTRUCTION { break; }
            if instruction.kind == LIFECYCLE_REGISTER { cursor = edges[cursor].next; continue; }
            if instruction.kind != ACTION || instruction.field < 0 { error_node(store("server-action prefixes may contain only scalar signal assignments"), nodes[call.source]); }
            if fields[instruction.field].value.typ != INT_TYPE && fields[instruction.field].value.typ != BOOL_TYPE && fields[instruction.field].value.typ != OWNED_TEXT_TYPE { error_node(store("server-action prefixes may assign only i64, bool or bounded string signals"), nodes[call.source]); }
            for target in action_targets {
                if target.field == instruction.field || target.pending == instruction.field { error_node(store("server-action prefixes may not write an action result or pending signal"), nodes[call.source]); }
            }
            cursor = edges[cursor].next;
        }
    }
}
fn owned(value: Value) -> Value {
    if value.typ != STRING_TYPE || async_view_mode { return value; }
    if value.literal_bytes > 256 { fail("owned string literal exceeds 256 UTF-8 bytes"); }
    var result = value; result.typ = OWNED_TEXT_TYPE; result.code = cat(store("av::text("), value.code, store(")")); return result;
}
fn dependency_mask(value: Value) -> Text {
    // Active masks are emitted into `dirty: u64` expressions.  A plain
    // numeric literal (and an `if` expression made from such literals) is
    // inferred as i64 by Goose, so nested conditionals otherwise produce an
    // invalid `u64 & i64` at the generated settle site.  Keep the cast at the
    // mask boundary rather than changing Value.deps, which is also used by
    // async profiles as an ordinary compile-time dependency bitmap.
    if value.active_deps.len > 0 { return value.active_deps; }
    return cat(store("("), number(value.deps as i64), store(" as u64)"));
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
    var typ = expected; var deps: u64 = 0; var bounds: i64 = -1; var code = Text {}; var p = n.list.head;
    while p >= 0 {
        let value = lower_expression(edges[p].value, env);
        if value.typ < RECORD_BASE || value.typ >= LIST_BASE { fail("collections currently require scalar records"); }
        if typ < 0 { typ = value.typ; }
        if value.typ != typ { fail("collection items must have one record type"); }
        deps |= value.deps; bounds = projection_union(bounds, value.projection_bounds); code = cat(code, value.code, store(",")); p = edges[p].next;
    }
    if typ < 0 { fail("an empty collection needs an existing typed assignment target"); }
    for i in LIST_CAPACITY - n.list.count { code = cat(code, type_name(typ), store(" {},")); }
    var result: u8[>..] = [];
    format(result, view(type_name(LIST_BASE + typ - RECORD_BASE)), " { len: ", n.list.count, ", items: [", view(code), "] }");
    return Value { code: store(result), typ: LIST_BASE + typ - RECORD_BASE, deps: deps, unfiltered_deps: deps, projection_bounds: bounds };
}
recursive fn lower_expression(id: i64, env: const Env&, local_name: Text = Text {}, local: Value = Value {}) -> Value {
    let n = nodes[id];
    if n.kind == NAME {
        nodes[id].resolved_declaration = -1; nodes[id].resolved_context = -1;
        if !(local_name.len > 0 && same(n.text, local_name)) {
            let found = lookup(env, n.text);
            if found >= 0 {
                let binding = env.entries[found];
                if binding.kind == CONTEXT { nodes[id].resolved_context = binding.declaration; }
                else { nodes[id].resolved_declaration = binding.declaration; }
                if binding.value.typ == CHILDREN_TYPE { fail("Children may only be placed with {children} or forwarded as nested markup"); }
            }
        }
    }
    if n.kind == CALL && effects_mode && in_effect_apply && !eq(n.text, "isPending") {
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
            let deps = (1 as u64) << pending;
            return Value { code: field_read(pending, BOOL_TYPE), typ: BOOL_TYPE, deps: deps, unfiltered_deps: deps };
        }
        fail("server actions may only be invoked from an event handler assignment");
    }
    if n.kind == CALL && eq(n.text, "isPending") {
        if in_event { error_node(store("isPending(async) is not available in event expressions in this slice"), n); }
        if !ui_pending_allowed { error_node(store("this isPending slice requires a direct rendered or forwarded async status"), n); }
        if !async_view_mode || collection_mode || actions_mode || stream_output_mode { error_node(store("isPending(async) requires the async-view profile outside collections, actions and stream output"), n); }
        if n.list.count != 1 { error_node(store("isPending requires one direct async signal or memo"), n); }
        let arg_node = edges[n.list.head].value;
        if nodes[arg_node].kind != NAME && nodes[arg_node].kind != READ { error_node(store("isPending requires a direct async signal or memo"), nodes[arg_node]); }
        let source_binding = lookup(env, nodes[arg_node].text);
        if source_binding < 0 || (env.entries[source_binding].kind != SIGNAL && env.entries[source_binding].kind != MEMO && env.entries[source_binding].kind != ASYNC_SIGNAL && env.entries[source_binding].kind != PROP && env.entries[source_binding].kind != CONTEXT) {
            error_node(store("isPending requires a direct rendered or forwarded async signal, not a snapshot"), nodes[arg_node]);
        }
        let arg = lower_expression(arg_node, env, local_name, local);
        if arg.latest_field >= 0 || arg.pending_field >= 0 { error_node(store("isPending requires a reactive value, not another preview or status"), nodes[arg_node]); }
        let field = if arg.pending_field >= 0 { arg.pending_field } else { arg.root };
        if field < 0 || field >= fields.len || (fields[field].kind != SIGNAL && fields[field].kind != MEMO && fields[field].kind != ASYNC_SIGNAL) {
            error_node(store("isPending requires a field-backed async signal or memo"), nodes[arg_node]);
        }
        if arg.typ != INT_TYPE && arg.typ != BOOL_TYPE && arg.typ != STRING_TYPE && arg.typ != OWNED_TEXT_TYPE {
            error_node(store("isPending requires a scalar async signal or memo"), nodes[arg_node]);
        }
        let field_type = fields[field].value.typ;
        if !same(arg.code, field_read(field, arg.typ)) || !(field_type == arg.typ || (field_type == STRING_TYPE && arg.typ == OWNED_TEXT_TYPE)) {
            error_node(store("isPending requires a direct field-backed scalar"), nodes[arg_node]);
        }
        if !ui_pending_seen { ui_pending_seen = true; ui_pending_site = n; }
        ui_pending_touches++;
        return Value { code: store("false"), typ: BOOL_TYPE, pending_field: field };
    }
    if n.kind == CALL {
        // A returning component callback is an inline, non-escaping
        // projection.  Lower its one return expression in the original owner
        // environment so captured parent signals retain their dependencies.
        let callback_binding = lookup(env, n.text);
        if callback_binding >= 0 && env.entries[callback_binding].value.typ == CALLBACK_TYPE {
            let callback_value = env.entries[callback_binding].value;
            let target = bound_callbacks[callback_value.callback];
            if target.result_type == RESET_TYPE { fail("void callbacks may only be invoked from an event handler"); }
            if in_event { fail("returning callback projections currently require a render expression"); }
            let expected_count: i64 = if target.param_type == RESET_TYPE { 0 } else { 1 };
            if n.list.count != expected_count { callback_arity_error(n.text, expected_count, n.list.count, n); }
            if target.body.count != 1 { fail("returning callbacks must contain exactly one return expression"); }
            let return_node = nodes[edges[target.body.head].value];
            if return_node.kind != RETURN || return_node.a < 0 { fail("returning callback must contain exactly one return expression"); }
            var callback_env = target.env;
            var argument = Value {};
            if target.param_type != RESET_TYPE {
                argument = lower_expression(edges[n.list.head].value, env, local_name, local);
                if argument.typ != target.param_type && !(target.param_type == STRING_TYPE && argument.typ == OWNED_TEXT_TYPE) { expected_type_error("callback argument type does not match its fn signature", n.text, target.param_type, argument.typ, nodes[edges[n.list.head].value]); }
                if lookup(callback_env, target.param) >= 0 { fail("callback parameter shadows an owner binding"); }
                bind(callback_env, Binding { name: target.param, kind: PROP, value: argument });
            }
            if expression_has_call_or_resource(return_node.a, callback_env) { fail("returning callback bodies may not call helpers or resource operations"); }
            var value = if target.param_type == RESET_TYPE { lower_expression(return_node.a, callback_env) } else { lower_expression(return_node.a, callback_env, target.param, argument) };
            if value.resource >= 0 || value.resource_contract >= 0 { fail("returning callback bodies may not acquire or consume resources"); }
            if value.typ != target.result_type && !(target.result_type == STRING_TYPE && value.typ == OWNED_TEXT_TYPE) { fail("returning callback result does not match its fn signature"); }
            return value;
        }
        if local_name.len > 0 && same(n.text, local_name) { error(cat(store("updater parameter "), n.text, store(" is an integer, not a callable getter"))); }
        if callback_binding >= 0 {
            let entry = env.entries[callback_binding];
            if entry.kind == PROP || entry.kind == CONTEXT { error_node(cat(store("prop "), n.text, store(" is a value, not a signal getter")), n); }
            hint_code("GANDR-R001", "use the bare signal name; signals are first-class reads");
            error_node(cat(store("reactive binding "), n.text, store(" is not callable; use the bare name "), n.text), n);
        }
        var resource_operation_seen = false;
        var issuer_arity_mismatch = false;
        var consume_arity_mismatch = false;
        var resource_operation_arg = Value {};
        var resource_operation_arg_ready = false;
        for resource, resource_index in resource_contracts {
            let issuer_name = cat(resource.issuer.module, store("::"), resource.issuer.name);
            let inspect_name = if resource.inspect.module.len > 0 { cat(resource.inspect.module, store("::"), resource.inspect.name) } else { store("") };
            let consume_name = cat(resource.consume.module, store("::"), resource.consume.name);
            let cleanup_name = cat(resource.cleanup.module, store("::"), resource.cleanup.name);
            if same(n.text, issuer_name) {
                if n.list.count != 0 { issuer_arity_mismatch = true; }
                else {
                    for existing in resource_acquisitions { if existing == resource_index { fail("each resource contract may be acquired only once per page in this slice"); } }
                    if resource_acquisitions.len >= 8 { fail("resource pages support at most eight acquired contracts"); }
                    resource_acquisitions.push(resource_index as i32);
                    resource_acquisition_fields.push(fields.len as i32);
                    return Value { typ: RESOURCE_TYPE, resource: resource_index as i32 };
                }
            }
            if same(n.text, inspect_name) {
                if n.list.count != 1 { consume_arity_mismatch = true; continue; }
                if !resource_operation_arg_ready {
                    resource_operation_arg = lower_expression(edges[n.list.head].value, env, local_name, local);
                    resource_operation_arg_ready = true;
                }
                let arg = resource_operation_arg;
                resource_operation_seen = true;
                if arg.typ != RESOURCE_TYPE || arg.resource != resource_index { continue; }
                let result_type = if eq(resource.inspect.result, "bool") { BOOL_TYPE } else { INT_TYPE };
                return Value { typ: result_type, deps: arg.deps, unfiltered_deps: arg.deps, resource_contract: resource_index as i32, resource_op: 3 };
            }
            if same(n.text, consume_name) || same(n.text, cleanup_name) {
                if n.list.count != 1 { consume_arity_mismatch = true; continue; }
                if !resource_operation_arg_ready {
                    resource_operation_arg = lower_expression(edges[n.list.head].value, env, local_name, local);
                    resource_operation_arg_ready = true;
                }
                let arg = resource_operation_arg;
                resource_operation_seen = true;
                // Shared adapter operations are selected by the nominal
                // handle, not by the first declaration using this name.
                if arg.typ != RESOURCE_TYPE || arg.resource != resource_index { continue; }
                let result_type = if same(n.text, consume_name) { if eq(resource.consume.result, "bool") { BOOL_TYPE } else { INT_TYPE } } else { BOOL_TYPE };
                return Value { typ: result_type, deps: arg.deps, unfiltered_deps: arg.deps, resource_contract: resource_index as i32, resource_op: if same(n.text, consume_name) { 1 } else { 2 } };
            }
        }
        if resource_operation_seen { fail("resource operation does not match its nominal resource handle"); }
        else if issuer_arity_mismatch { fail("resource issuer takes no arguments"); }
        else if consume_arity_mismatch { fail("resource operation requires one typed handle argument"); }
    }
    if n.kind == CALL {
        let imported = imported_function_index(n.text);
        if imported >= 0 {
            if async_server_function_start >= 0 && imported >= async_server_function_start { fail("component expressions cannot reference private server helper imports"); }
            let imported_fn = imported_functions[imported];
            if n.list.count != imported_fn.arity {
                var message: u8[>..] = []; format(message, "imported helper argument count does not match its declaration: ", view(imported_fn.module), "::", view(imported_fn.name), " expects ", imported_fn.arity, ", received ", n.list.count);
                async_compiler::async_diagnostic_hint("GANDR-M024", "pass exactly the imported helper's declared arguments; do not rely on implicit or variadic parameters"); error_node(store(message), n);
            }
            var args = List {}; var deps: u64 = 0; var bounds: i64 = -1; var p = n.list.head; var index: i32 = 0;
            while p >= 0 {
                let arg_node = nodes[edges[p].value]; let arg = lower_expression(edges[p].value, env, local_name, local); let expected = imported_parameter_type(imported_fn, index);
                if arg.typ != expected && !(expected == STRING_TYPE && arg.typ == OWNED_TEXT_TYPE) {
                    let expected_name = async_compiler::source_type_name(expected); let actual_name = async_compiler::source_type_name(arg.typ); var message: u8[>..] = [];
                    format(message, "imported helper argument type does not match its declaration: ", view(imported_fn.module), "::", view(imported_fn.name), " argument ", index + 1, " expects ", view(expected_name), ", received ", view(actual_name));
                    async_compiler::async_diagnostic_hint("GANDR-M023", "make the argument type match the imported helper signature, or add a typed wrapper with the expected nominal type"); error_node(store(message), if arg_node.pos >= 0 { arg_node } else { n });
                }
                let argument_id = imported_call_arguments.len; imported_call_arguments.push(arg); append(args, argument_id); deps |= arg.deps; bounds = projection_union(bounds, arg.projection_bounds); index++; p = edges[p].next;
            }
            var uses_adapter = imported_fn.result >= RECORD_BASE && imported_fn.result < LIST_BASE;
            for i in imported_fn.arity { if imported_parameter_type(imported_fn, i) >= RECORD_BASE && imported_parameter_type(imported_fn, i) < LIST_BASE { uses_adapter = true; } }
            var code: u8[>..] = []; code.append(view(cat(if uses_adapter { imported_fn.adapter } else { cat(imported_fn.module, store("::"), imported_fn.name) }, store("(")))); var first = true; var argument_cursor = args.head;
            for i in index {
                let argument = imported_call_arguments[edges[argument_cursor].value]; argument_cursor = edges[argument_cursor].next;
                if !first { code.append(","); } first = false;
                if imported_parameter_type(imported_fn, i) == STRING_TYPE && argument.typ == OWNED_TEXT_TYPE { code.append(view(cat(store("av::view("), argument.code, store(")")))); }
                else { code.append(view(argument.code)); }
            }
            code.append(")");
            let imported_value = Value { code: store(code), typ: imported_fn.result, deps: deps, unfiltered_deps: deps, projection_bounds: bounds };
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
        if function < 0 { component_function_name_hint(); error_node(cat(store("unknown async-view function "), n.text), n); }
        if n.list.count != async_compiler::functions[function].arity {
            let message = async_compiler::arity_diagnostic_message(function, n.list.count);
            async_compiler::async_diagnostic_hint("GANDR-M024", "pass exactly the declared public arguments; RequestContext is implicit for server functions"); error_node(message, n);
        }
        if async_compiler::functions[function].server_only { fail("component expressions cannot reference private server helpers"); }
        if async_compiler::functions[function].async { fail("async calls must directly initialize a signal in the async-view profile"); }
        var code = cat(store("gsx_async_functions::sync_"), number(function), store("(")); var deps: u64 = 0; var p = n.list.head; var first = true; var argument_index: i64 = 0;
        while p >= 0 {
            let arg = lower_expression(edges[p].value, env, local_name, local);
            if arg.typ != async_compiler::parameter_type(async_compiler::functions[function], argument_index) {
                let message = async_compiler::argument_diagnostic_message(function, argument_index, arg.typ);
                async_compiler::async_diagnostic_hint("GANDR-M023", "make the argument type match the declared async parameter, or add a typed wrapper with the expected nominal type"); error_node(message, nodes[edges[p].value]);
            }
            if !first { code = cat(code, store(",")); } first = false; code = cat(code, arg.code); deps |= arg.deps; argument_index++; p = edges[p].next;
        }
        return Value { code: cat(code, store(")")), typ: async_compiler::functions[function].result_type, deps: deps, unfiltered_deps: deps };
    }
    if n.kind == ARRAY { if async_view_mode { fail("async record collections are not implemented"); } return lower_array(id, env); }
    if n.kind == RECORD {
        let typ = RECORD_BASE + record_index(n.text); let record = records[typ - RECORD_BASE];
        if imported_type_is_server_private(typ) {
            fail("component expressions cannot construct a private server record; declare or import the record in the shared functions input, or keep the constructor in server-only code", if n.member_name_pos >= 0 { n.member_name_pos } else { n.pos });
        }
        if n.list.count != record.fields.count { error_node(cat(store("record literal must initialize every declared field exactly once: "), async_compiler::source_type_name(typ), store(" expects "), number(record.fields.count), if record.fields.count == 1 { store(" field, received ") } else { store(" fields, received ") }, number(n.list.count)), n); }
        var code = cat(type_name(typ), store(" {")); var deps: u64 = 0; var bounds: i64 = -1;
        var p = n.list.head; var seen = List {};
        while p >= 0 {
            let attr = nodes[edges[p].value]; let member = record_member(typ, attr.text, edges[p].value);
            var q = seen.head;
            while q >= 0 {
                if edges[q].value == member {
                    var field_node = attr; if attr.member_name_pos >= 0 { field_node.pos = attr.member_name_pos; }
                    error_node(cat(store("duplicate field in record literal: "), async_compiler::source_type_name(typ), store("."), attr.text), field_node);
                }
                q = edges[q].next;
            }
            append(seen, member);
            var value = if nodes[attr.a].kind == ARRAY && nodes[member].a >= LIST_BASE && nodes[member].a < ENUM_BASE { lower_array(attr.a, env, (nodes[member].a - LIST_BASE + RECORD_BASE) as i32) } else { lower_expression(attr.a, env, local_name, local) };
            if value.typ == STRING_TYPE && nodes[member].a == STRING_TYPE { value = owned(value); }
            if value.typ != nodes[member].a && !(nodes[member].a == STRING_TYPE && value.typ == OWNED_TEXT_TYPE) { expected_type_error("record field initializer type mismatch", cat(async_compiler::source_type_name(typ), store("."), attr.text), nodes[member].a as i32, value.typ, nodes[attr.a]); }
            code = cat(code, attr.text, store(": "), stored(value), store(",")); deps |= value.deps; bounds = projection_union(bounds, value.projection_bounds); p = edges[p].next;
        }
        code = cat(code, store(" }")); return Value { code: code, typ: typ, deps: deps, unfiltered_deps: deps, projection_bounds: bounds };
    }
    if n.kind == MEMBER {
        if nodes[n.a].kind == NAME { let qualified = cat(nodes[n.a].text, store("."), n.text); let member = imported_member_index(qualified); if member >= 0 { let m = imported_members[member]; if m.typ >= ENUM_BASE && imported_type_is_server_private(m.typ) { fail("component expressions cannot read a private server enum; declare or import the enum in the shared functions input, or keep the value in server-only code", n.pos); } return Value { code: qualified, typ: m.typ }; } }
        if nodes[n.a].kind == NAME {
            let enum_type = imported_enum_type(nodes[n.a].text);
            if enum_type >= ENUM_BASE {
                if imported_type_is_server_private(enum_type) { fail("component expressions cannot read a private server enum; declare or import the enum in the shared functions input, or keep the value in server-only code", n.pos); }
                unknown_enum_member(enum_type, n);
            }
        }
        let value = lower_expression(n.a, env, local_name, local);
        if value.typ == FAILURE_INFO_TYPE {
            if !current_error_fallback { fail("FailureInfo reads are restricted to an Errored fallback"); }
            if !eq(n.text, "category") && !eq(n.text, "code") && !eq(n.text, "message") { fail("FailureInfo exposes only category, code and message"); }
            return Value { code: cat(store("(public_error(s,"), number(current_error), store(")."), n.text, store(if eq(n.text, "message") { ")" } else { " as i64)" })), typ: if eq(n.text, "message") { STRING_TYPE } else { INT_TYPE } };
        }
        if value.typ == EVENT_TYPE {
            if event_payload == 3 {
                if !eq(n.text, "key") { error_node(store("keyboard event values only expose key"), n); }
                return Value { code: store("__gs_event_text"), typ: if async_view_mode { STRING_TYPE } else { OWNED_TEXT_TYPE } };
            }
            if !eq(n.text, "currentTarget") {
                if event_payload == 2 { error_node(store("text input event values only expose currentTarget.value"), n); }
                var origin = n; if n.member_name_pos >= 0 { origin.pos = n.member_name_pos; }
                error_node(store("event values only expose currentTarget.checked in checkbox handlers"), origin);
            }
            return Value { code: store("__gs_event_target"), typ: EVENT_TARGET_TYPE };
        }
        if value.typ == EVENT_TARGET_TYPE {
            if event_payload == 2 { if !eq(n.text, "value") { error_node(store("text input event targets only expose value"), n); } return Value { code: store("__gs_event_text"), typ: if async_view_mode { STRING_TYPE } else { OWNED_TEXT_TYPE } }; }
            if !eq(n.text, "checked") { var origin = n; if n.member_name_pos >= 0 { origin.pos = n.member_name_pos; } error_node(store("checkbox event targets only expose checked"), origin); }
            return Value { code: store("(checked != 0)"), typ: BOOL_TYPE };
        }
        if text_value(value) { if !eq(n.text, "len") { var origin = n; if n.member_name_pos >= 0 { origin.pos = n.member_name_pos; } error_node(store("bounded strings currently expose len (UTF-8 bytes) only"), origin); } return Value { code: cat(store("("), value.code, store(").len")), typ: INT_TYPE, deps: value.deps, leaf_deps: value.leaf_deps, leaf_sources: value.leaf_sources, unfiltered_deps: value.unfiltered_deps, projection_bounds: value.projection_bounds }; }
        if value.typ >= LIST_BASE {
            if !eq(n.text, "len") { var origin = n; if n.member_name_pos >= 0 { origin.pos = n.member_name_pos; } error_node(store("collection fields currently support len only"), origin); }
            let fallback = if value.leaf_deps == 0 { value.deps } else { 0 };
            return Value { code: cat(store("("), value.code, store(").len")), deps: value.deps, unfiltered_deps: value.unfiltered_deps | fallback, projection_bounds: value.projection_bounds };
        }
        let member = nodes[record_member(value.typ, n.text, id)];
        let code = cat(store("("), value.code, store(")."), member.text);
        let can_leaf = value.root >= 0 && fields[value.root].kind == SIGNAL && !async_view_mode;
        let root_typ = if value.leaf_root_type >= 0 { value.leaf_root_type } else { value.typ };
        let path = if value.leaf_path.len > 0 { cat(value.leaf_path, store("."), n.text) } else { n.text };
        // Composite prefixes carry the path for a later scalar member but do
        // not consume a token themselves. Only emitted scalar bindings get a
        // mask entry, keeping the registry deterministic and lazy.
        let scalar_leaf = member.a < RECORD_BASE || member.a >= ENUM_BASE;
        let leaf = if can_leaf && scalar_leaf { record_path_mask(root_typ, path) } else { 0 };
        let leaf_sources = if leaf != 0 { if value.leaf_sources != 0 { value.leaf_sources } else { value.deps } } else { 0 };
        let fallback = if leaf == 0 { value.deps } else { 0 };
        // A source signal is initially unfiltered until a scalar member path
        // proves it has a leaf token. Remove only the source bits represented
        // by this member; unrelated unfiltered operands remain conservative.
        let unfiltered = (value.unfiltered_deps & (~value.deps)) | fallback;
        return Value { code: if member.a == BOOL_TYPE { cat(store("("), code, store(" != 0)")) } else { code }, typ: if member.a == STRING_TYPE && !async_view_mode { OWNED_TEXT_TYPE } else { member.a as i32 }, deps: value.deps, leaf_deps: leaf, leaf_sources: leaf_sources, unfiltered_deps: unfiltered, leaf_complete: leaf != 0, leaf_root_type: if can_leaf { root_typ } else { -1 }, leaf_path: if can_leaf { path } else { Text {} }, root: value.root, projection_bounds: value.projection_bounds, member_path: if value.member_path.len > 0 { cat(value.member_path, store("."), n.text) } else { n.text } };
    }
    if n.kind == INDEX {
        let list = lower_expression(n.a, env, local_name, local); let index = if update_index_active && n.b == update_index_node && n.a >= 0 && nodes[n.a].kind == NAME && same(nodes[n.a].text, update_draft_name) { Value { code: store("__gsx_index"), typ: INT_TYPE } } else { lower_expression(n.b, env, local_name, local) };
        if list.typ < LIST_BASE || list.typ >= ENUM_BASE { error_node(cat(store("indexing requires a record collection; received "), async_compiler::source_type_name(list.typ)), nodes[n.a]); }
        if index.typ != INT_TYPE { error_node(cat(store("indexing requires an i64 index; received "), async_compiler::source_type_name(index.typ)), nodes[n.b]); }
        let deps = list.deps | index.deps;
        return Value { code: cat(store("av::item_"), records[list.typ - LIST_BASE].name, store("("), list.code, store(", "), index.code, store(")")),
            typ: RECORD_BASE + list.typ - LIST_BASE, deps: deps, unfiltered_deps: deps, projection_bounds: projection_leaf(list, index, id) };
    }
    if n.kind == LATEST {
        if in_draft { fail("latest(...) inside update is not supported; read the draft for queued target values"); }
        if !in_event {
            if !ui_latest_allowed { error_node(store("latest(...) is only supported as a direct value of an async control"), n); }
            if !async_view_mode || collection_mode || actions_mode || stream_output_mode { error_node(store("latest(...) controls require the async-view profile outside collections, actions and stream output"), n); }
            if n.a < 0 || (nodes[n.a].kind != NAME && nodes[n.a].kind != READ) { error_node(store("latest(...) controls require a direct scalar signal or memo"), n); }
            let value = lower_expression(n.a, env, local_name, local);
            let field = if value.latest_field >= 0 { value.latest_field } else { value.root };
            if field < 0 || field >= fields.len || (fields[field].kind != SIGNAL && fields[field].kind != MEMO && fields[field].kind != ASYNC_SIGNAL) {
                error_node(store("latest(...) controls require a field-backed signal or memo"), nodes[n.a]);
            }
            if value.typ != INT_TYPE && value.typ != BOOL_TYPE && value.typ != STRING_TYPE && value.typ != OWNED_TEXT_TYPE {
                error_node(store("latest(...) controls require an i64, bool or string value"), nodes[n.a]);
            }
            let field_type = fields[field].value.typ;
            if !same(value.code, field_read(field, value.typ)) || !(field_type == value.typ || (field_type == STRING_TYPE && value.typ == OWNED_TEXT_TYPE)) {
                error_node(store("latest(...) controls require a direct field-backed scalar"), nodes[n.a]);
            }
            if !ui_latest_seen { ui_latest_seen = true; ui_latest_site = n; }
            ui_latest_touches++;
            return Value { code: value.code, typ: value.typ, deps: value.deps, leaf_deps: value.leaf_deps, leaf_sources: value.leaf_sources, unfiltered_deps: value.unfiltered_deps, leaf_complete: value.leaf_complete, leaf_root_type: value.leaf_root_type, leaf_path: value.leaf_path, active_deps: value.active_deps, root: value.root, latest_field: field };
        }
        let previous_ui_latest = ui_latest_allowed; ui_latest_allowed = true;
        let value = lower_expression(n.a, env, local_name, local);
        ui_latest_allowed = previous_ui_latest;
        let index = previews.len; previews.push(value);
        return Value { code: cat(store("preview"), number(index), store("(s, q, latest)")), typ: value.typ, deps: value.deps, leaf_deps: value.leaf_deps, leaf_sources: value.leaf_sources, unfiltered_deps: value.unfiltered_deps };
    }
    if n.kind == STAGED {
        let index = lookup(env, n.text);
        if index < 0 || env.entries[index].kind != SIGNAL { fail("compound assignment requires a writable signal"); }
        let entry = env.entries[index]; return Value { code: staged_read(entry.field, entry.value.typ), typ: entry.value.typ };
    }
    if n.kind == UNTRACK {
        if async_view_mode && (raw_dependencies(n.a, env) & async_influence) != 0 { fail("untrack of a pending async value needs suspension-aware snapshot lowering"); }
        var value = lower_expression(n.a, env, local_name, local);
        // untrack is a hard dependency boundary. Clear not only the ordinary
        // source bitmap but also leaf publication metadata and root/path
        // provenance, so untrack(profile.age), untrack(profile).age and mixed
        // tracked/untracked expressions cannot resubscribe through a mask.
        value.deps = 0; value.leaf_deps = 0; value.leaf_sources = 0;
        value.unfiltered_deps = 0; value.leaf_complete = false;
        value.leaf_root_type = -1; value.leaf_path = Text {};
        value.active_deps = Text {}; value.root = -1;
        value.projection_bounds = -1; value.member_path = Text {};
        return value;
    }
    if n.kind == NUM {
        let value, ok = parse_int(view(n.text));
        if !ok || value < 0 { error_node(store("integer literal exceeds i64 range"), n); }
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
            let expected = if n.aux.len > 0 { n.aux } else { n.text }; let actual = async_compiler::source_type_name(value.typ);
            error_node(cat(if n.flag { store("let initializer requires ") } else { store("signal initializer requires ") }, expected, store(", received "), actual), nodes[n.a]);
        }
        return value;
    }
    if n.kind == NAME || n.kind == READ {
        if local_name.len > 0 && same(n.text, local_name) {
            if n.kind == READ { error(cat(store("updater parameter "), n.text, store(" is an integer, not a callable getter"))); }
            return local;
        }
        let index = lookup(env, n.text);
        if index < 0 || env.entries[index].kind == SETTER { binding_name_hint(env, local_name); error_node(cat(store("unknown binding "), n.text, store("; declarations must precede their uses")), n); }
        let entry = env.entries[index];
        if entry.value.typ == REF_TYPE { fail("DOM refs may only be used by ref attachments and focus/blur actions; they cannot escape into state, props or callbacks"); }
        if entry.kind == CONSTANT {
            if entry.value.resource >= 0 { return entry.value; }
            return Value { code: field_read(entry.field, entry.value.typ), typ: entry.value.typ, root: entry.field };
        }
        if entry.kind == PROP || entry.kind == CONTEXT {
            if entry.value.typ == CALLBACK_TYPE { fail("callback values may only be forwarded or invoked from an event"); }
            if entry.value.latest_field >= 0 {
                if !ui_latest_allowed { error_node(store("a latest(...) control value may only be used by a supported control or forwarded prop"), n); }
                ui_latest_touches++;
            }
            if entry.value.pending_field >= 0 {
                if !ui_pending_allowed { error_node(store("a pending status may only be used by a direct rendered or forwarded expression"), n); }
                ui_pending_touches++;
            }
            if n.kind == READ { error_node(cat(store("prop "), n.text, store(" is a value, not a signal getter")), n); }
            return entry.value;
        }
        if n.kind == READ { hint_code("GANDR-R001", "use the bare signal name; signals are first-class reads"); error_node(cat(store("reactive binding "), n.text, store(" is not callable; use the bare name "), n.text), n); }
        let deps = (1 as u64) << entry.field;
        return Value { code: field_read(entry.field, entry.value.typ), typ: entry.value.typ, deps: deps, unfiltered_deps: deps, root: entry.field };
    }
    if n.kind == UNARY {
        if eq(n.text, "-") && n.a >= 0 && nodes[n.a].kind == NUM {
            let signed_text = cat(store("-"), nodes[n.a].text);
            let signed, signed_ok = parse_int(view(signed_text));
            if !signed_ok { error_node(store("integer literal exceeds i64 range"), n); }
            if signed == (-9223372036854775807 - 1) { return Value { code: number(signed) }; }
        }
        let a = lower_expression(n.a, env, local_name, local);
        let expected = if eq(n.text, "!") { BOOL_TYPE } else { INT_TYPE };
        if a.typ != expected { error_node(cat(n.text, store(" requires "), type_name(expected), store(", received "), async_compiler::source_type_name(a.typ)), n); }
        return Value { code: cat(store("("), n.text, store("("), a.code, store("))")), typ: a.typ, deps: a.deps, leaf_deps: a.leaf_deps, leaf_sources: a.leaf_sources, unfiltered_deps: a.unfiltered_deps, leaf_complete: a.deps == 0 || a.leaf_complete, active_deps: a.active_deps, projection_bounds: a.projection_bounds };
    }
    if n.kind == BINARY {
        var a = lower_expression(n.a, env, local_name, local);
        var b = lower_expression(n.b, env, local_name, local);
        if a.typ == OWNED_TEXT_TYPE && b.typ == STRING_TYPE { b = owned(b); }
        if b.typ == OWNED_TEXT_TYPE && a.typ == STRING_TYPE { a = owned(a); }
        let logical = eq(n.text, "&&") || eq(n.text, "||");
        let equality = eq(n.text, "==") || eq(n.text, "!=");
        if (a.typ >= RECORD_BASE && a.typ < ENUM_BASE) || (b.typ >= RECORD_BASE && b.typ < ENUM_BASE) { error_node(store("record/collection operators are not supported; read a scalar field"), n); }
        let comparison = equality || eq(n.text, "<") || eq(n.text, ">") || eq(n.text, "<=") || eq(n.text, ">=");
        let expected = if logical { BOOL_TYPE } else { INT_TYPE };
        if a.typ != b.typ || (!equality && a.typ != expected) {
            let left_type = async_compiler::source_type_name(a.typ); let right_type = async_compiler::source_type_name(b.typ);
            error_node(cat(store("incompatible operands for "), n.text, store(": "), left_type, store(", "), right_type), n);
        }
        if !async_view_mode && !collection_mode && (eq(n.text, "/") || eq(n.text, "%")) && literal_zero_divisor(n.b) {
            error_node(store("division or remainder by literal zero is not supported"), nodes[n.b]);
        }
        let complete = (a.deps == 0 || a.leaf_complete) && (b.deps == 0 || b.leaf_complete);
        var active = Text {};
        if logical && !async_view_mode && !expression_has_call_or_resource(id, env, true) {
            var mask: u8[>..] = [];
            if eq(n.text, "&&") {
                format(mask, "((", view(dependency_mask(a)), ") | (if ", view(a.code), " { ", view(dependency_mask(b)), " } else { 0 }))");
            } else {
                format(mask, "((", view(dependency_mask(a)), ") | (if ", view(a.code), " { 0 } else { ", view(dependency_mask(b)), " }))");
            }
            active = store(mask);
        } else if !logical && (a.active_deps.len > 0 || b.active_deps.len > 0) {
            active = cat(store("(("), dependency_mask(a), store(") | ("), dependency_mask(b), store("))"));
        }
        let bounds = if logical { guarded_projection(n.b, b, projection_condition(n.a, a, env), eq(n.text, "&&")) }
            else { projection_union(a.projection_bounds, b.projection_bounds) };
        return Value { code: cat(store("(("), a.code, store(") "), n.text, store(" ("), b.code, store("))")),
            typ: if logical || comparison { BOOL_TYPE } else { INT_TYPE }, deps: a.deps | b.deps, leaf_deps: a.leaf_deps | b.leaf_deps, leaf_sources: a.leaf_sources | b.leaf_sources, unfiltered_deps: a.unfiltered_deps | b.unfiltered_deps, leaf_complete: complete, active_deps: active, projection_bounds: bounds };
    }
    if n.kind == CONDITIONAL {
        let condition = lower_expression(n.a, env, local_name, local);
        var yes = lower_expression(n.b, env, local_name, local);
        var no = lower_expression(n.c, env, local_name, local);
        if yes.typ == OWNED_TEXT_TYPE && no.typ == STRING_TYPE { no = owned(no); }
        if no.typ == OWNED_TEXT_TYPE && yes.typ == STRING_TYPE { yes = owned(yes); }
        if condition.typ != BOOL_TYPE { error_node(cat(store("conditional test requires bool, received "), async_compiler::source_type_name(condition.typ)), nodes[n.a]); }
        if yes.typ != no.typ { error_node(cat(store("conditional branches must match: true branch "), async_compiler::source_type_name(yes.typ), store(", false branch "), async_compiler::source_type_name(no.typ)), n); }
        var active = Text {};
        // Keep async-view and opaque expressions on the conservative path;
        // evaluating a helper/resource call again for a mask is not safe.
        if !async_view_mode && !expression_has_call_or_resource(id, env, true) {
            var mask: u8[>..] = [];
            format(mask, "((", condition.deps, " as u64) | (if ", view(condition.code), " { ", view(dependency_mask(yes)), " } else { ", view(dependency_mask(no)), " }))");
            active = store(mask);
        }
        let complete = (condition.deps == 0 || condition.leaf_complete) && (yes.deps == 0 || yes.leaf_complete) && (no.deps == 0 || no.leaf_complete);
        let deps = condition.deps | yes.deps | no.deps;
        let guard_field = projection_condition(n.a, condition, env);
        let bounds = projection_union(guarded_projection(n.b, yes, guard_field, true), guarded_projection(n.c, no, guard_field, false));
        return Value { code: cat(store("(if "), condition.code, store(" { "), yes.code, store(" } else { "), no.code, store(" })")),
            typ: yes.typ, deps: deps, leaf_deps: if complete { condition.leaf_deps | yes.leaf_deps | no.leaf_deps } else { 0 }, leaf_sources: if complete { condition.leaf_sources | yes.leaf_sources | no.leaf_sources } else { 0 }, unfiltered_deps: if complete { condition.unfiltered_deps | yes.unfiltered_deps | no.unfiltered_deps } else { deps }, leaf_complete: complete, active_deps: active, projection_bounds: bounds, literal_bytes: if yes.literal_bytes >= 0 && no.literal_bytes >= 0 { max(yes.literal_bytes, no.literal_bytes) } else { -1 } };
    }
    fail("unsupported expression"); return Value {};
}
fn lower_ui_value(id: i64, env: const Env&) -> Value {
    let previous = ui_latest_allowed; let before = ui_latest_touches;
    let previous_pending = ui_pending_allowed; let pending_before = ui_pending_touches;
    ui_latest_allowed = true;
    ui_pending_allowed = true;
    let value = lower_expression(id, env);
    ui_latest_allowed = previous;
    ui_pending_allowed = previous_pending;
    if ui_latest_touches != before && nodes[id].kind != LATEST && nodes[id].kind != NAME && nodes[id].kind != READ {
        error_node(store("latest(...) must be the direct value of a supported control or forwarded prop"), nodes[id]);
    }
    if ui_pending_touches != pending_before && !(nodes[id].kind == NAME || nodes[id].kind == READ || (nodes[id].kind == CALL && eq(nodes[id].text, "isPending"))) {
        error_node(store("isPending must be the direct value of a rendered or forwarded status"), nodes[id]);
    }
    return value;
}
fn lower_pending_value(id: i64, env: const Env&) -> Value {
    let previous = ui_pending_allowed; let before = ui_pending_touches;
    ui_pending_allowed = true;
    let value = lower_expression(id, env);
    ui_pending_allowed = previous;
    if ui_pending_touches != before && !(nodes[id].kind == NAME || nodes[id].kind == READ || (nodes[id].kind == CALL && eq(nodes[id].text, "isPending"))) {
        error_node(store("isPending must be the direct value of a rendered or forwarded status"), nodes[id]);
    }
    return value;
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
fn async_arguments(id: i64, env: const Env&, source_only: bool = false) -> Value {
    let init = nodes[id]; let target = async_target(id);
    if target < 0 { fail("both conditional async branches must call defined async functions"); }
    if init.list.count != async_compiler::functions[target].public_arity {
        let message = async_compiler::arity_diagnostic_message(target, init.list.count);
        async_compiler::async_diagnostic_hint("GANDR-M024", "pass exactly the declared public arguments; RequestContext is implicit for server functions"); error_node(message, init);
    }
    if async_compiler::functions[target].server_only && !async_compiler::functions[target].server { fail("component signals cannot reference private server helpers"); }
    if async_compiler::functions[target].external {
        hint_code("GANDR-R004", "call a defined async wrapper from the signal and invoke the external capability inside that wrapper");
        error_node(cat(store("async signals require a defined async function; "), init.text, store(" is an external capability")), init);
    }
    var args: u8[>..] = []; args.push('['); var deps: u64 = 0; var p = init.list.head; var first = true; var index: i64 = 0;
    while p >= 0 {
        let arg = lower_expression(edges[p].value, env);
        if arg.typ != async_compiler::parameter_type(async_compiler::functions[target], async_compiler::parameter_index(async_compiler::functions[target], index)) {
            let message = async_compiler::argument_diagnostic_message(target, index, arg.typ);
            async_compiler::async_diagnostic_hint("GANDR-M023", "make the argument type match the declared async parameter, or add a typed wrapper with the expected nominal type"); error_node(message, nodes[edges[p].value]);
        }
        if source_only { source_inputs(arg.deps, target, index, nodes[edges[p].value]); }
        if !first { args.push(','); } first = false;
        if arg.typ == STRING_TYPE { args.append("av::put_text(arguments_payloads,av::view("); args.append(view(arg.code)); args.append("))"); } else if arg.typ >= RECORD_BASE && arg.typ < LIST_BASE { args.append(view(async_record_argument(arg))); } else { args.append(view(stored(arg))); }
        deps |= arg.deps; index++; p = edges[p].next;
    }
    args.push(']');
    return Value { code: store(args), deps: deps };
}
fn source_inputs(deps: u64, function: i64, argument: i64, source_node: const Node&) {
    for f, i in fields {
        if (deps & ((1 as u64) << i)) == 0 || f.kind == SIGNAL { continue; }
        let kind = if f.kind == ASYNC_SIGNAL { store("an async signal") } else { store("a derived signal") };
        var message: u8[>..] = [];
        format(message, "conditional async argument for ", view(async_compiler::functions[function].name), ", argument ", argument + 1,
            " requires synchronous source signals or constants; dependency ", view(f.name), " is ", view(kind));
        error_node(store(message), source_node);
    }
}
recursive fn synchronous_selector_inputs(deps: u64, seen: u64 = 0) -> bool {
    for f, i in fields {
        let bit = (1 as u64) << i;
        if (deps & bit) == 0 { continue; }
        if f.kind == SIGNAL { continue; }
        if f.kind != MEMO || (seen & bit) != 0 { return false; }
        if !synchronous_selector_inputs(f.value.deps, seen | bit) { return false; }
    }
    return true;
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
    if clause.kind != CLASS_MAP { error_node(store("class arrays may contain strings and class objects"), clause); }
    var p = clause.list.head;
    while p >= 0 {
        let member = nodes[edges[p].value];
        remember_class_tokens(member.text);
        let value = lower_expression(member.a, env);
        if value.typ != BOOL_TYPE { expected_type_error("conditional class values must be boolean", member.text, BOOL_TYPE, value.typ, nodes[member.a]); }
        let initial = quoted(html_escape(cat(member.text, store(" ")), true));
        html_flush();
        format(html_code, "    if ", view(value.code), " { out.append(", view(initial), "); }\n");
        add_view_binding(ViewBinding { instance: current_instance, kind: 4, value: value, node: node_id, name: member.text, owner: current_owner });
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
    var p = n.attrs.head; while p >= 0 { let a = nodes[edges[p].value]; if eq(a.text, "type") { return nodes[a.a].kind == STRING && (eq(nodes[a.a].text, "text") || eq(nodes[a.a].text, "search") || eq(nodes[a.a].text, "email") || eq(nodes[a.a].text, "password") || eq(nodes[a.a].text, "number")); } p = edges[p].next; } return true;
}
fn number_element(n: const Node&) -> bool {
    if !eq(n.text, "input") { return false; }
    var p = n.attrs.head;
    while p >= 0 { let attr = nodes[edges[p].value]; if eq(attr.text, "type") { return nodes[attr.a].kind == STRING && eq(nodes[attr.a].text, "number"); } p = edges[p].next; }
    return false;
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
// Component form controls reuse existing event/property bridges without
// opting an async compilation into the synchronous forms serialization profile.
fn component_form_control() { if current_owner >= 0 || collection_mode { fail("form controls are not supported inside keyed rows or collections"); } if !async_view_mode { static_form_control(); } }
recursive fn lifecycle_expression(id: i64, env: const Env&, depth: i64 = 0) {
    let n = nodes[id];
    if depth > 256 { error_node(store("lifecycle expression depth exceeded"), n); }
    if n.kind == LATEST { error_node(store("latest() requires an event expression; lifecycle callbacks read their committed snapshot"), n); }
    if n.kind == NAME || n.kind == READ {
        let index = lookup(env, n.text);
        if index >= 0 && (env.entries[index].value.typ == EVENT_TYPE || env.entries[index].value.typ == EVENT_TARGET_TYPE) {
            error_node(store("lifecycle callbacks may not capture borrowed event values; copy the value into a signal first"), n);
        }
        return;
    }
    if n.kind == MEMBER || n.kind == UNARY || n.kind == UNTRACK || n.kind == TYPED { lifecycle_expression(n.a, env, depth + 1); }
    if n.kind == BINARY || n.kind == INDEX { lifecycle_expression(n.a, env, depth + 1); lifecycle_expression(n.b, env, depth + 1); }
    if n.kind == CONDITIONAL { lifecycle_expression(n.a, env, depth + 1); lifecycle_expression(n.b, env, depth + 1); lifecycle_expression(n.c, env, depth + 1); }
}
fn lower_lifecycle_body(body: List, env: const Env&, kind: i32) -> Text, u64 {
    var code: u8[>..] = []; var writes: u64 = 0; var cursor = body.head;
    while cursor >= 0 {
        let action = nodes[edges[cursor].value];
        if action.kind == FLUSH || action.kind == FLUSH_SCOPE || (action.a >= 0 && nodes[action.a].kind == FLUSH_SCOPE) {
            error_node(store(if kind == ON_SETTLED { "flush() is not allowed inside onSettled; its writes join the current flush continuation" } else { "onFlush callback bodies currently support assignments without nested flush scopes" }), action);
        }
        if action.kind != ACTION || action.flag || action.a < 0 { error_node(store("lifecycle callback bodies may contain only scalar signal assignments"), action); }
        let index = lookup(env, action.text);
        if index < 0 || env.entries[index].kind != SIGNAL { error_node(store("lifecycle callback may only update a writable signal"), action); }
        let entry = env.entries[index];
        if entry.value.typ >= RECORD_BASE { error_node(store("lifecycle callback assignments currently require scalar or bounded string signals"), action); }
        if expression_has_call_or_resource(action.a, env) { error_node(store("lifecycle callback bodies may not call helpers or resources"), action); }
        lifecycle_expression(action.a, env);
        let previous = in_event; in_event = false;
        var value = lower_expression(action.a, env); in_event = previous;
        if entry.value.typ == OWNED_TEXT_TYPE { value = owned(value); }
        if value.typ != entry.value.typ { expected_type_error("lifecycle callback assignment type does not match its signal", action.text, entry.value.typ, value.typ, action); }
        if entry.value.typ >= LIST_BASE { format(code, "    if !selected_bounds_source_field_", entry.field, "(s,q,", view(stored(value)), ") { return 0; }\n"); }
        else if entry.value.typ == INT_TYPE { format(code, "    if !selected_bounds_index_field_", entry.field, "(s,q,", view(stored(value)), ") { return 0; }\n"); }
        format(code, "    q.p", entry.field, " = ", view(stored(value)), "; if q.p", entry.field, " != s.v", entry.field, " { q.mask |= ", (1 as u64) << entry.field, "; } else { q.mask &= ~(", (1 as u64) << entry.field, " as u64); }\n");
        writes |= (1 as u64) << entry.field; cursor = edges[cursor].next;
    }
    return store(code), writes;
}
fn lower_event(handler: i64, env: const Env&, instance: i64, payload: i32 = 0) -> i64 {
    let prior_payload = event_payload; event_payload = payload;
    event_preview_start = previews.len;
    let action_start = action_calls.len;
    var event_env = env;
    if payload != 0 {
        if collection_mode { fail("checkbox onChange is not supported in the client collection profile"); }
        let parameter = nodes[handler].aux;
        if parameter.len == 0 { fail("checkbox onChange requires a named event parameter"); }
        if lookup(env, parameter) >= 0 { var origin = nodes[handler]; if origin.member_name_pos >= 0 { origin.pos = origin.member_name_pos; } error_node(cat(store("event parameter "), parameter, store(" shadows an existing binding; use a different parameter name")), origin); }
        bind(event_env, Binding { name: parameter, kind: PROP, value: Value { code: store("__gs_event"), typ: EVENT_TYPE } });
    }
    var list = List {}; var cursor = nodes[handler].list.head;
    var lifecycle_event_count: i64 = 0;
    var first_focus_node = Node {};
    var focus_source_seen = false;
    var blur_source_seen = false;
    var first_blur_node = Node {};
    while cursor >= 0 {
        let action = nodes[edges[cursor].value];
        if current_error_fallback {
            if action.kind != RESET_ACTION { fail("Errored fallback handlers may only call reset()"); }
            let instruction = instructions.len; instructions.push(Instruction { field: current_error, code: cat(store("error_epoch(s,"), number(current_error), store(")")), kind: RESET_ACTION }); append(list, instruction);
            cursor = edges[cursor].next; continue;
        }
        if action.kind == ACTION && action.flag && (eq(action.text, "__gs_ref_focus") || eq(action.text, "__gs_ref_blur")) {
            let blur = eq(action.text, "__gs_ref_blur");
            let operation = if blur { store("blur()") } else { store("focus()") };
            if payload != 0 { error_node(cat(store("ref "), operation, store(" handlers require a zero-payload event")), action); }
            if !focus_source_seen { first_focus_node = action; focus_source_seen = true; }
            if blur && !blur_source_seen { first_blur_node = action; blur_source_seen = true; }
            let ref_binding = lookup(event_env, action.aux);
            if ref_binding < 0 || event_env.entries[ref_binding].value.typ != REF_TYPE { error_node(cat(operation, store(" requires a declared HTMLElement ref slot")), action); }
            let ref_slot, ref_slot_ok = parse_int(view(event_env.entries[ref_binding].value.code));
            if !ref_slot_ok || ref_slot < 0 || ref_slot >= ref_slots.len { error_node(cat(operation, store(" references an unavailable ref slot")), action); }
            let instruction = instructions.len;
            instructions.push(Instruction { field: ref_slot, code: if blur { store("blur") } else { Text {} }, kind: REF_FOCUS_INSTRUCTION }); append(list, instruction);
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
        if action.kind == ON_FLUSH || action.kind == ON_SETTLED {
            if collection_mode || stream_output_mode { error_node(store("lifecycle callbacks are not supported in this profile"), action); }
            let callback_code, callback_writes = lower_lifecycle_body(action.list, event_env, action.kind);
            let hook = lifecycle_hooks.len; lifecycle_hooks.push(LifecycleHook { kind: action.kind, body: callback_code, writes: callback_writes, owner: current_owner, pos: action.pos, origin: action });
            var registration: u8[>..] = []; format(registration, "if !register_lifecycle(q, ", hook, ", ", if action.kind == ON_FLUSH { 1 } else { 2 }, ", generation) { q=before_event; return published; }\n");
            let instruction = instructions.len; instructions.push(Instruction { field: -1, code: store(registration), kind: LIFECYCLE_REGISTER }); append(list, instruction);
            lifecycle_event_count += 1;
            cursor = edges[cursor].next; continue;
        }
        if action.kind == FLUSH {
            if collection_mode { fail("event flush() is not supported in the client collection profile"); }
            let instruction = instructions.len;
            instructions.push(Instruction { field: -1, code: Text {}, kind: FLUSH }); append(list, instruction);
            cursor = edges[cursor].next; continue;
        }
        if action.kind == UPDATE {
            if async_view_mode { fail("update draft blocks are not implemented in the async-view profile"); }
            let target = lookup(env, action.text);
            if target < 0 { error_node(cat(store("unknown update source "), action.text), action); }
            let source = env.entries[target];
            if source.kind != SIGNAL || source.value.typ < RECORD_BASE || source.value.typ >= ENUM_BASE { error_node(store("update currently requires a writable record or bounded record-list signal"), action); }
            let is_list = source.value.typ >= LIST_BASE;
            if is_list && (async_mode || async_view_mode || actions_mode) { fail("indexed list drafts are supported only in the default synchronous profile"); }
            let record = if is_list { RECORD_BASE + source.value.typ - LIST_BASE } else { source.value.typ };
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
                if edit.kind == UPDATE_OP {
                    if !is_list { fail("draft structural operations require a bounded record-list draft"); }
                    if eq(edit.text, "push") {
                        in_draft = true; let pushed = lower_expression(edit.a, draft_env); in_draft = false;
                        if pushed.typ != record { fail("draft.push requires a record matching the list item type"); }
                        format(code, "            assert(", view(draft_name), ".len < ", LIST_CAPACITY, "); ", view(draft_name), ".items[", view(draft_name), ".len] = ", view(stored(pushed)), "; ", view(draft_name), ".len += 1;\n");
                    } else if eq(edit.text, "clear") {
                        format(code, "            ", view(draft_name), ".len = 0;\n");
                    } else if eq(edit.text, "insert_at") {
                        if edit.list.count != 2 { fail("insert_at requires an index and record value"); }
                        let index_node = edges[edit.list.head].value; let value_node = edges[edges[edit.list.head].next].value;
                        in_draft = true; let inserted_index = lower_expression(index_node, draft_env); let inserted = lower_expression(value_node, draft_env); in_draft = false;
                        if inserted_index.typ != INT_TYPE { fail("insert_at requires an i64 index"); }
                        if inserted.typ != record { fail("insert_at requires a record matching the list item type"); }
                        format(code, "            { let __gsx_insert: i64 = ", view(inserted_index.code), "; let __gsx_insert_value: ", view(type_name(record)), " = ", view(stored(inserted)), "; assert(__gsx_insert >= 0 && __gsx_insert <= ", view(draft_name), ".len && ", view(draft_name), ".len < ", LIST_CAPACITY, "); var __gsx_shift = ", view(draft_name), ".len; while __gsx_shift > __gsx_insert { ", view(draft_name), ".items[__gsx_shift] .= ", view(draft_name), ".items[__gsx_shift - 1]; __gsx_shift -= 1; } ", view(draft_name), ".items[__gsx_insert] = __gsx_insert_value; ", view(draft_name), ".len += 1; }\n");
                    } else {
                        in_draft = true; let removed = lower_expression(edit.a, draft_env); in_draft = false;
                        if removed.typ != INT_TYPE { fail("remove_at requires an i64 index"); }
                        format(code, "            { let __gsx_remove: i64 = ", view(removed.code), "; assert(__gsx_remove >= 0 && __gsx_remove < ", view(draft_name), ".len); var __gsx_shift = __gsx_remove; while __gsx_shift + 1 < ", view(draft_name), ".len { ", view(draft_name), ".items[__gsx_shift] .= ", view(draft_name), ".items[__gsx_shift + 1]; __gsx_shift += 1; } ", view(draft_name), ".len -= 1; }\n");
                    }
                    body = edges[body].next; continue;
                }
                if !same(edit.text, action.aux) { fail("update blocks may only assign fields of their draft parameter"); }
                if is_list && edit.b < 0 { fail("list draft fields require an index, such as draft[index].active"); }
                if !is_list && edit.b >= 0 { fail("record drafts do not accept an index"); }
                var member = if edit.list.count > 0 { -1 } else { record_member(record, edit.aux, edges[body].value) };
                if edit.list.count > 0 {
                    var path_cursor = if is_list { edit.list.head } else { edges[edit.list.head].next };
                    var path_type = record;
                    while path_cursor >= 0 {
                        let path_member = nodes[edges[path_cursor].value];
                        member = record_member(path_type, path_member.text, edges[path_cursor].value);
                        path_type = nodes[member].a as i32;
                        path_cursor = edges[path_cursor].next;
                    }
                }
                if nodes[member].a != INT_TYPE && nodes[member].a != BOOL_TYPE && nodes[member].a != STRING_TYPE && nodes[member].a < RECORD_BASE { fail("update leaves must be scalar, enum, record or record-list fields"); }
                if is_list { format(code, "            { let __gsx_index: i64 = "); let index_value = lower_expression(edit.b, draft_env); if index_value.typ != INT_TYPE { error_node(cat(store("list draft indexes require i64; received "), async_compiler::source_type_name(index_value.typ)), nodes[edit.b]); } code.append(view(index_value.code)); code.append("; assert(__gsx_index >= 0 && __gsx_index < "); format(code, view(draft_name), ".len);\n"); }
                in_draft = true;
                if is_list { update_index_active = true; update_draft_name = action.aux; update_index_node = edit.b; }
                let rhs = if nodes[edit.a].kind == ARRAY && nodes[member].a >= LIST_BASE && nodes[member].a < ENUM_BASE { lower_array(edit.a, draft_env, (nodes[member].a - LIST_BASE + RECORD_BASE) as i32) } else { lower_expression(edit.a, draft_env) };
                update_index_active = false; update_index_node = -1;
                in_draft = false;
                var draft_rhs = rhs;
                if nodes[member].a == STRING_TYPE && rhs.typ == STRING_TYPE { draft_rhs = owned(rhs); }
                if draft_rhs.typ != nodes[member].a as i32 && !(nodes[member].a == STRING_TYPE && draft_rhs.typ == OWNED_TEXT_TYPE) { error_node(cat(store("update field "), edit.aux, store(" requires "), async_compiler::source_type_name(nodes[member].a as i32), store("; received "), async_compiler::source_type_name(draft_rhs.typ)), nodes[edit.a]); }
                var target_code: u8[>..] = [];
                if is_list { format(target_code, view(draft_name), ".items[__gsx_index]"); }
                else { target_code.append(view(draft_name)); }
                if edit.list.count > 0 {
                    var target_cursor = if is_list { edit.list.head } else { edges[edit.list.head].next };
                    while target_cursor >= 0 { let path_member = nodes[edges[target_cursor].value]; target_code.push('.'); target_code.append(view(path_member.text)); target_cursor = edges[target_cursor].next; }
                } else { target_code.push('.'); target_code.append(view(edit.aux)); }
                if is_list { format(code, "            "); code.append(target_code); format(code, " = ", view(stored(draft_rhs)), ";\n            }\n"); }
                else { format(code, "            "); code.append(target_code); format(code, " = ", view(stored(draft_rhs)), ";\n"); }
                body = edges[body].next;
            }
            format(code, "            if !valid_draft_", source.field, "(", view(draft_name), ") { q=before_event; selected_bounds_reject(s); return published; }\n");
            format(code, "            let next: ", view(type_name(if is_list { source.value.typ } else { record })), " = ", view(draft_name), ";\n");
            if is_list { format(code, "            if !selected_bounds_source_field_", source.field, "(s,q,next) { selected_bounds_reject(s); return published; }\n"); }
            format(code,
                "            q.p", source.field, " = next;\n",
                "            if next != s.v", source.field, " { q.mask |= ", (1 as u64) << source.field, "; }\n",
                "            else { q.mask &= ~(", (1 as u64) << source.field, " as u64); }\n        }\n");
            let instruction = instructions.len;
            instructions.push(Instruction { field: source.field, code: store(code), kind: UPDATE }); append(list, instruction);
            cursor = edges[cursor].next; continue;
        }
        let index = lookup(event_env, action.text);
        // Return-valued synchronous flush: the scope body has already been
        // expanded into preceding event instructions by append_action.  The
        // marker captures its final expression while the queue is projected,
        // drains the queue, then stages the caller assignment.  This keeps
        // ordinary reads after the scope committed and avoids a new State ABI.
        if !action.flag && action.a >= 0 && nodes[action.a].kind == FLUSH_SCOPE {
            if collection_mode { fail("return-valued flush is supported only in the synchronous profile"); }
            if index < 0 || event_env.entries[index].kind != SIGNAL { fail("return-valued flush target must be a writable signal"); }
            let entry = event_env.entries[index]; let scope = nodes[action.a];
            if entry.value.typ >= RECORD_BASE { fail("return-valued flush targets must be scalar or owned UTF-8 signals"); }
            if scope.a < 0 { fail("return-valued flush requires a final expression"); }
            in_event = true; var result = lower_expression(scope.a, event_env); in_event = false;
            var assignment = result; if entry.value.typ == OWNED_TEXT_TYPE && result.typ == STRING_TYPE { assignment = owned(result); }
            if assignment.typ != entry.value.typ { expected_type_error("flush result type does not match its target signal", action.text, entry.value.typ, assignment.typ, nodes[scope.a]); }
            var code: u8[>..] = [];
            format(code, "        { let __gsx_flush_result: ", view(storage_type(entry.value.typ)), " = ", view(stored(assignment)), "; if preview_invalid { q = before_event; preview_invalid=false; return published; } published |= Flush(s, q); if s.active==0 { return published; }");
            if current_owner >= 0 { format(code, " if !(", view(owner_active(current_owner)), ") || generation != s.g", current_owner / 8, ".generation[", current_owner % 8, "] { return published; }"); }
            if entry.value.typ >= LIST_BASE { format(code, " if !selected_bounds_source_field_", entry.field, "(s,q,__gsx_flush_result) { selected_bounds_reject(s); return published; }"); }
            else if entry.value.typ == INT_TYPE || (entry.value.typ == BOOL_TYPE && default_projection_profile()) { format(code, " if !selected_bounds_index_field_", entry.field, "(s,q,__gsx_flush_result) { selected_bounds_reject(s); return published; }"); }
            format(code, " q.p", entry.field, " = __gsx_flush_result; if __gsx_flush_result != s.v", entry.field, " { q.mask |= ", (1 as u64) << entry.field, "; } else { q.mask &= ~(", (1 as u64) << entry.field, " as u64); } }\n");
            let instruction = instructions.len; instructions.push(Instruction { field: entry.field, code: store(code), kind: RETURN_FLUSH_INSTRUCTION }); append(list, instruction);
            cursor = edges[cursor].next; continue;
        }
        if index >= 0 && env.entries[index].value.typ == CALLBACK_TYPE && action.flag {
            let callback = env.entries[index].value.callback; let target = bound_callbacks[callback];
            var callback_env = target.env; if lookup(callback_env, target.param) >= 0 { fail("callback parameter shadows an owner binding"); }
            var argument = Value {};
            if target.param_type == RESET_TYPE {
                if action.a >= 0 { callback_arity_error(action.text, 0, 1, action); }
            } else {
                if action.a < 0 { callback_arity_error(action.text, 1, 0, action); }
                argument = lower_expression(action.a, event_env); if argument.typ != target.param_type && !(target.param_type == STRING_TYPE && argument.typ == OWNED_TEXT_TYPE) { expected_type_error("callback argument type does not match its fn signature", action.text, target.param_type, argument.typ, nodes[action.a]); }
                bind(callback_env, Binding { name: target.param, kind: PROP, value: argument });
            }
            var callback_code: u8[>..] = []; var body = target.body.head; var callback_step: i64 = 0; var callback_has_flush = false;
            var callback_argument_name = Text {};
            var callback_argument = argument;
            var callback_argument_storage = argument;
            if target.param_type != RESET_TYPE {
                callback_argument_name = store("__gsx_callback_arg");
                callback_argument.code = if argument.typ == BOOL_TYPE {
                    cat(store("("), callback_argument_name, store(" != 0)"))
                } else { callback_argument_name };
                if target.param_type == STRING_TYPE && argument.typ == STRING_TYPE { callback_argument_storage = owned(argument); callback_argument.typ = OWNED_TEXT_TYPE; }
                let parameter_binding = lookup(callback_env, target.param);
                callback_env.entries[parameter_binding].value = callback_argument;
            }
            if target.owner >= 0 && current_owner >= 0 && target.owner != current_owner { error_node(store("callbacks cannot cross nested keyed owners in this slice"), action); }
            let callback_owner = if target.owner >= 0 { target.owner } else { current_owner };
            callback_code.append("        {\n");
            if callback_owner >= 0 { format(callback_code, "        if ", view(owner_active(callback_owner)), " && generation == s.g", callback_owner / 8, ".generation[", callback_owner % 8, "] {\n"); }
            if target.param_type != RESET_TYPE {
                format(callback_code, "            let ", view(callback_argument_name), ": ", view(storage_type(callback_argument_storage.typ)), " = ", view(stored(callback_argument_storage)), "; if preview_invalid { q = before_event; preview_invalid=false; return published; }\n");
            }
            while body >= 0 {
                let callback_action = nodes[edges[body].value];
                if callback_action.kind == FLUSH {
                    if target.owner >= 0 && current_owner >= 0 && target.owner != current_owner { error_node(store("cross-keyed-owner callbacks may not flush"), callback_action); }
                    callback_has_flush = true;
                    callback_code.append("            published |= Flush(s, q); if s.active==0 { return published; }\n");
                    if callback_owner >= 0 { format(callback_code, "            if !(", view(owner_active(callback_owner)), ") || generation != s.g", callback_owner / 8, ".generation[", callback_owner % 8, "] { return published; }\n"); }
                    body = edges[body].next; continue;
                }
                if callback_action.kind == FLUSH_SCOPE {
                    if target.owner >= 0 && current_owner >= 0 && target.owner != current_owner { error_node(store("cross-keyed-owner callbacks may not flush"), callback_action); }
                    callback_has_flush = true;
                    callback_code.append("            published |= Flush(s, q); if s.active==0 { return published; }\n");
                    if callback_owner >= 0 { format(callback_code, "            if !(", view(owner_active(callback_owner)), ") || generation != s.g", callback_owner / 8, ".generation[", callback_owner % 8, "] { return published; }\n"); }
                    body = edges[body].next; continue;
                }
                if callback_action.kind == ON_FLUSH || callback_action.kind == ON_SETTLED {
                    if target.param_type != RESET_TYPE { error_node(store("lifecycle callbacks may not capture borrowed callback arguments"), callback_action); }
                    let hook_code, hook_writes = lower_lifecycle_body(callback_action.list, callback_env, callback_action.kind);
                    let hook = lifecycle_hooks.len; lifecycle_hooks.push(LifecycleHook { kind: callback_action.kind, body: hook_code, writes: hook_writes, owner: callback_owner, pos: callback_action.pos, origin: callback_action }); format(callback_code, "            if !register_lifecycle(q,", hook, ",", if callback_action.kind == ON_FLUSH { 1 } else { 2 }, ",generation){ q=before_event; return published; }\n"); lifecycle_event_count += 1; body = edges[body].next; continue;
                }
                if callback_action.kind != ACTION || callback_action.flag || callback_action.a < 0 { fail("component callbacks currently support synchronous signal assignments only"); }
                let destination = lookup(callback_env, callback_action.text);
                if destination < 0 || callback_env.entries[destination].kind != SIGNAL { fail("callback may only update its owning writable signal"); }
                nodes[edges[body].value].resolved_declaration = callback_env.entries[destination].declaration;
                let entry = callback_env.entries[destination]; let local = Value { code: staged_read(entry.field, entry.value.typ), typ: entry.value.typ };
                if nodes[callback_action.a].kind == FLUSH_SCOPE {
                    if target.owner >= 0 && current_owner >= 0 && target.owner != current_owner { error_node(store("cross-keyed-owner callbacks may not flush"), callback_action); }
                    callback_has_flush = true;
                    let scope = nodes[callback_action.a]; if scope.a < 0 { fail("return-valued flush requires a final expression"); }
                    in_event = true; var callback_result = lower_expression(scope.a, callback_env); in_event = false;
                    if entry.value.typ >= RECORD_BASE { fail("flush result targets must be scalar or owned UTF-8 signals"); }
                    if entry.value.typ == OWNED_TEXT_TYPE { callback_result = owned(callback_result); }
                    if callback_result.typ != entry.value.typ { expected_type_error("flush result type does not match its callback signal", callback_action.text, entry.value.typ, callback_result.typ, nodes[scope.a]); }
                    format(callback_code, "            { let __gsx_callback_flush_result", callback_step, ": ", view(storage_type(entry.value.typ)), " = ", view(stored(callback_result)), "; published |= Flush(s, q); if s.active==0 { return published; }");
                    if callback_owner >= 0 { format(callback_code, " if !(", view(owner_active(callback_owner)), ") || generation != s.g", callback_owner / 8, ".generation[", callback_owner % 8, "] { return published; }"); }
                    if entry.value.typ >= RECORD_BASE && entry.value.typ < ENUM_BASE { format(callback_code, " if !selected_bounds_source_field_", entry.field, "(s,q,__gsx_callback_flush_result", callback_step, ") { selected_bounds_reject(s); return published; }"); }
                    else if entry.value.typ == INT_TYPE || (entry.value.typ == BOOL_TYPE && default_projection_profile()) { format(callback_code, " if !selected_bounds_index_field_", entry.field, "(s,q,__gsx_callback_flush_result", callback_step, ") { selected_bounds_reject(s); return published; }"); }
                    format(callback_code, " q.p", entry.field, " = __gsx_callback_flush_result", callback_step, "; if __gsx_callback_flush_result", callback_step, " != s.v", entry.field, " { q.mask |= ", (1 as u64) << entry.field, "; } else { q.mask &= ~(", (1 as u64) << entry.field, " as u64); } }\n");
                    callback_step++; body = edges[body].next; continue;
                }
                in_event = true; var value = if target.param_type == RESET_TYPE { lower_expression(callback_action.a, callback_env) } else { lower_expression(callback_action.a, callback_env, target.param, callback_argument) }; in_event = false;
                if value.typ == STRING_TYPE && entry.value.typ == OWNED_TEXT_TYPE { value = owned(value); }
                if value.typ != entry.value.typ { expected_type_error("callback assignment type does not match its signal", callback_action.text, entry.value.typ, value.typ, callback_action); }
                format(callback_code, "            let callback_next", entry.field, "_", callback_step, ": ", view(storage_type(entry.value.typ)), " = ", view(stored(value)), ";");
                if entry.value.typ >= RECORD_BASE && entry.value.typ < ENUM_BASE { format(callback_code, " if !selected_bounds_source_field_", entry.field, "(s,q,callback_next", entry.field, "_", callback_step, ") { selected_bounds_reject(s); return published; }"); }
                else if entry.value.typ == INT_TYPE || (entry.value.typ == BOOL_TYPE && default_projection_profile()) { format(callback_code, " if !selected_bounds_index_field_", entry.field, "(s,q,callback_next", entry.field, "_", callback_step, ") { selected_bounds_reject(s); return published; }"); }
                format(callback_code, " q.p", entry.field, " = callback_next", entry.field, "_", callback_step, "; if callback_next", entry.field, "_", callback_step, " != s.v", entry.field, " { q.mask |= ", (1 as u64) << entry.field, "; } else { q.mask &= ~(", (1 as u64) << entry.field, " as u64); }\n");
                callback_step++; body = edges[body].next;
            }
            if callback_owner >= 0 { callback_code.append("        }\n"); }
            callback_code.append("        }\n");
            let instruction = instructions.len; instructions.push(Instruction { field: -1, code: store(callback_code), kind: CALLBACK_ACTION, inline_flush: callback_has_flush }); append(list, instruction);
            cursor = edges[cursor].next; continue;
        }
        if !action.flag && (index < 0 || event_env.entries[index].kind != SIGNAL) {
            hint_code("GANDR-R003", "assign only to a writable signal declared in this owner; props and derived signals are read-only"); error_node(cat(action.text, store(" is not a writable signal; props and memos are read-only")), action);
        }
        if action.flag && (index < 0 || event_env.entries[index].kind != SETTER) {
            error_node(cat(action.text, store(" is not a signal setter in this component")), action);
        }
        let entry = event_env.entries[index];
        if entry.declaration >= 0 && (entry.kind == SIGNAL || entry.kind == SETTER) { nodes[edges[cursor].value].resolved_declaration = entry.declaration; }
        let local = Value { code: staged_read(entry.field, entry.value.typ), typ: entry.value.typ };
        if actions_mode && !action.flag && action.a >= 0 && nodes[action.a].kind == CALL {
            if payload != 0 { fail("server actions currently require a form submit handler without an event payload"); }
            if edges[cursor].next >= 0 { fail("a server-action submit handler may contain only one final action assignment"); }
            let call = nodes[action.a]; let function = async_compiler::find(call.text);
            if function < 0 || !async_compiler::functions[function].mutation { fail("event calls must name a declared server action fn"); }
            if call.list.count != async_compiler::functions[function].public_arity {
                error_node(async_compiler::arity_diagnostic_message(function, call.list.count), call);
            }
            if !async_compiler::functions[function].server_only { fail("server action declarations must be server-only"); }
            let result_type = async_compiler::functions[function].result_type;
            if result_type != INT_TYPE && result_type != BOOL_TYPE { fail("the first server-action slice supports only i64 or bool results"); }
            if entry.value.typ != result_type {
                expected_type_error("server action result type must match its signal target", action.text, entry.value.typ, result_type, call);
            }
            let target_slot = ensure_action_target(entry.field, entry.value.typ);
            var prefix_raw = nodes[handler].list.head;
            while prefix_raw >= 0 && prefix_raw != cursor {
                let prior = nodes[edges[prefix_raw].value];
                if prior.kind == ON_FLUSH || prior.kind == ON_SETTLED { prefix_raw = edges[prefix_raw].next; continue; }
                if prior.kind != ACTION || prior.flag { error_node(store("server-action prefixes may contain only scalar signal assignments"), call); }
                if prior.a < 0 || expression_has_call_or_resource(prior.a, event_env) { error_node(store("server-action prefixes may not call helpers or resources"), call); }
                prefix_raw = edges[prefix_raw].next;
            }
            if previews.len > event_preview_start { error_node(store("server-action prefixes may not use latest()"), call); }
            var prefix_cursor = list.head;
            while prefix_cursor >= 0 {
                let prior_instruction = instructions[edges[prefix_cursor].value];
                if prior_instruction.kind == LIFECYCLE_REGISTER { prefix_cursor = edges[prefix_cursor].next; continue; }
                if prior_instruction.kind != ACTION || prior_instruction.field < 0 { error_node(store("server-action prefixes may contain only scalar signal assignments"), call); }
                if fields[prior_instruction.field].value.typ != INT_TYPE && fields[prior_instruction.field].value.typ != BOOL_TYPE && fields[prior_instruction.field].value.typ != OWNED_TEXT_TYPE { error_node(store("server-action prefixes may assign only i64, bool or bounded string signals"), call); }
                prefix_cursor = edges[prefix_cursor].next;
            }
            let call_index = action_calls.len; var call_meta = ActionCall { target: target_slot, function: function, argument_base: action_arguments.len, arity: call.list.count as i32, event: -1, source: action.a };
            var p = call.list.head; var ai: i64 = 0;
            while p >= 0 {
                let arg_node = edges[p].value;
                let arg = lower_expression(arg_node, event_env); let expected = async_compiler::parameter_type(async_compiler::functions[function], async_compiler::parameter_index(async_compiler::functions[function], ai));
                if arg.typ != expected && !(text_value(arg) && expected == STRING_TYPE) {
                    expected_type_error("server action argument type does not match its declaration", cat(async_compiler::functions[function].name, store(" argument "), number(ai + 1)), expected, arg.typ, nodes[arg_node]);
                }
                action_arguments.push(arg); ai++; p = edges[p].next;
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
            error_node(cat(action.text, store(if entry.value.typ == INT_TYPE { " requires an " } else { " requires a " }), type_name(entry.value.typ), store(" value")), action);
        }
        let instruction = instructions.len;
        instructions.push(Instruction { field: entry.field, code: stored(assignment) }); append(list, instruction);
        cursor = edges[cursor].next;
    }
    // The browser export preflights one leading focus before pure model staging.
    // Native model::stage remains a projection and never performs DOM work.
    var ref_count: i64 = 0; var ref_cursor = list.head;
    while ref_cursor >= 0 { if instructions[edges[ref_cursor].value].kind == REF_FOCUS_INSTRUCTION { ref_count++; } ref_cursor = edges[ref_cursor].next; }
    // Blur may lead the same bounded scalar-write sequence as focus.  Keep
    // the operation count/profile/order guards below shared so focusout
    // reentry and failed DOM calls retain the existing transaction semantics.
    if ref_count > 0 && list.count > 1 {
        if async_view_mode || collection_mode || current_owner >= 0 || actions_mode || stream_output_mode {
            error_node(store("mixed ref focus handlers require the static default profile"), first_focus_node);
        }
        if ref_count != 1 {
            error_node(if blur_source_seen { store("mixed ref blur handlers require exactly one blur() operation") } else { store("mixed ref focus handlers require exactly one focus() operation") }, first_focus_node);
        }
        if instructions[edges[list.head].value].kind != REF_FOCUS_INSTRUCTION {
            error_node(if blur_source_seen { store("ref blur handlers require blur() to be the first event operation") } else { store("ref focus handlers require focus() to be the first event operation") }, first_focus_node);
        }
        if previews.len > event_preview_start { error_node(store("mixed ref focus handlers may not use latest()"), first_focus_node); }
        var raw_cursor = edges[nodes[handler].list.head].next;
        while raw_cursor >= 0 {
            let raw = nodes[edges[raw_cursor].value];
            if raw.kind != ACTION || raw.flag { error_node(store("mixed ref focus handlers may contain only scalar signal assignments after focus()"), first_focus_node); }
            if raw.a >= 0 && (nodes[raw.a].kind == FLUSH_SCOPE || expression_has_call_or_resource(raw.a, event_env)) { error_node(store("mixed ref focus handlers may not call helpers, resources or flush scopes"), first_focus_node); }
            raw_cursor = edges[raw_cursor].next;
        }
        var mixed_cursor = edges[list.head].next;
        while mixed_cursor >= 0 {
            let mixed = instructions[edges[mixed_cursor].value];
            if mixed.kind != ACTION || mixed.field < 0 || (fields[mixed.field].value.typ != INT_TYPE && fields[mixed.field].value.typ != BOOL_TYPE) { error_node(store("ref focus handlers may only be followed by scalar i64 or bool assignments"), first_focus_node); }
            mixed_cursor = edges[mixed_cursor].next;
        }
    }
    event_payload = prior_payload; let id = events.len; events.push(Event { instance: instance, instructions: list, owner: current_owner, payload: payload, preview_start: event_preview_start, preview_count: previews.len - event_preview_start, lifecycle_count: lifecycle_event_count });
    var action_cursor = action_start; while action_cursor < action_calls.len { action_calls[action_cursor].event = id; action_cursor++; }
    return id;
}
recursive fn lower_component(name: Text, props: const Env&, depth: i64 = 0, source_pos: i64 = -1) {
    // Resident compiler requests may reuse the global token registry.  Reset
    // at each top-level component request so route order and cache hits cannot
    // change the masks assigned to the next compilation.
    if depth == 0 { leaf_path_keys.clear(); selected_projections.clear(); projection_nodes.clear(); projection_registered.clear(); }
    let index = component_index(name);
    if index < 0 { component_name_hint(); error(cat(store("unknown component "), name), source_pos); }
    if depth >= 32 || output_depth >= 32 { fail("recursive component expansion: maximum component depth exceeded"); }
    output_depth++;
    let ref_start = ref_slots.len;
    for i in depth { if same(component_stack[i], name) { error(cat(store("recursive component expansion: "), name)); } }
    component_stack[depth] = name;
    let component = components[index];
    var matches = component.props.count == props.count;
    var p = component.props.head;
    while p >= 0 {
        let prop = nodes[edges[p].value]; let found = lookup(props, prop.text);
        if found < 0 { error(missing_prop_message(name, prop.text), source_pos); }
        else if props.entries[found].value.typ != prop.a && !(prop.a == STRING_TYPE && props.entries[found].value.typ == OWNED_TEXT_TYPE) { fail("component prop type does not match its declaration"); }
        p = edges[p].next;
    }
    if !matches { error(cat(name, store(" expects props matching its declaration"))); }
    var resolved_props = props;
    var context_cursor = component.context.head;
    while context_cursor >= 0 {
        let context_node = edges[context_cursor].value;
        let context_decl = nodes[context_node];
        var ancestor = current_instance; var found = false; var inherited = Value {};
        while ancestor >= 0 {
            let ancestor_props = instances[ancestor].props; let candidate = lookup(ancestor_props, context_decl.text);
            if candidate >= 0 && ancestor_props.entries[candidate].kind == PROP {
                inherited = ancestor_props.entries[candidate].value;
                if inherited.typ != context_decl.a && !(context_decl.a == STRING_TYPE && inherited.typ == OWNED_TEXT_TYPE) {
                    let expected = if context_decl.a == CALLBACK_TYPE { callback_signature(context_decl.b as i32, context_decl.c as i32) } else { async_compiler::source_type_name(context_decl.a as i32) };
                    let actual = if inherited.typ == CALLBACK_TYPE { callback_signature(inherited.callback_type, inherited.callback_result_type) } else { async_compiler::source_type_name(inherited.typ) };
                    error_node(cat(store("context value type does not match its declaration: "), cat(name, store("."), context_decl.text), store(" expects "), expected, store(", received "), actual), context_decl);
                }
                if context_decl.a == CALLBACK_TYPE && (inherited.callback_type != context_decl.b || inherited.callback_result_type != context_decl.c) {
                    let expected = callback_signature(context_decl.b as i32, context_decl.c as i32); let actual = callback_signature(inherited.callback_type, inherited.callback_result_type);
                    error_node(cat(store("context callback signature does not match its declaration: "), cat(name, store("."), context_decl.text), store(" expects "), expected, store(", received "), actual), context_decl);
                }
                if context_decl.a == CALLBACK_TYPE && context_decl.c != RESET_TYPE && current_owner >= 0 { error_node(store("returning callback context inside keyed rows is not implemented"), context_decl); }
                found = true; break;
            }
            ancestor = instances[ancestor].parent;
        }
        if !found {
            hint_code("GANDR-R005", "render the component under an ancestor that supplies the required name and type as a prop");
            error_node(cat(store("missing context value "), context_decl.text, store(" required by "), name), context_decl);
        }
        // Context bindings point at a parameter node rather than a local Decl.
        bind(resolved_props, Binding { name: context_decl.text, kind: CONTEXT, value: inherited, declaration: context_node });
        context_cursor = edges[context_cursor].next;
    }
    let instance = instances.len; instances.push(Instance { name: name, props: resolved_props, parent: current_instance, branch: current_branch, loading: current_loading, errored: current_error, error_fallback: current_error_fallback });
    var env = resolved_props;
    var cursor = component.declarations.head;
    while cursor >= 0 {
        let decl = declarations[edges[cursor].value];
        if decl.kind == ON_SETTLED {
            let origin = nodes[decl.expression];
            if collection_mode || stream_output_mode || current_owner >= 0 || current_branch >= 0 || current_loading >= 0 || current_error >= 0 { error_node(store("onSettled currently requires a static owner without dynamic boundaries"), origin); }
            let hook_code, hook_writes = lower_lifecycle_body(decl.body, env, ON_SETTLED);
            lifecycle_hooks.push(LifecycleHook { kind: ON_SETTLED, body: hook_code, writes: hook_writes, owner: current_owner, pos: decl.name_pos, initial: true, origin: origin }); cursor = edges[cursor].next; continue;
        }
        if decl.kind == CALLBACK {
            var callback_node = -1; var known = components[index].callbacks.head;
            while known >= 0 { let candidate = edges[known].value; if same(nodes[candidate].text, decl.name) { callback_node = candidate; break; } known = edges[known].next; }
            if callback_node < 0 { fail("component callback declaration is missing its callback metadata"); }
            if lookup(env, decl.setter) >= 0 { fail("callback parameter shadows an owner binding"); }
            var callback_env = env;
            if decl.param_type != RESET_TYPE { bind(callback_env, Binding { name: decl.setter, kind: PROP, value: Value { code: store("__callback_arg"), typ: decl.param_type } }); }
            if nodes[callback_node].c as i32 != RESET_TYPE {
                if decl.body.count != 1 { fail("returning callbacks must contain exactly one return expression"); }
                let returning = nodes[edges[decl.body.head].value];
                if returning.kind != RETURN || returning.a < 0 { fail("returning callback must contain exactly one return expression"); }
                if expression_has_call_or_resource(returning.a, callback_env) { fail("returning callback bodies may not call helpers or resource operations"); }
                var result = if decl.param_type == RESET_TYPE { lower_expression(returning.a, callback_env) } else { lower_expression(returning.a, callback_env, decl.setter, Value { code: store("__callback_arg"), typ: decl.param_type }) };
                if result.resource >= 0 || result.resource_contract >= 0 { fail("returning callback bodies may not acquire or consume resources"); }
                if result.typ != nodes[callback_node].c as i32 && !(nodes[callback_node].c as i32 == STRING_TYPE && result.typ == OWNED_TEXT_TYPE) { expected_type_error("returning callback result does not match its fn signature", decl.name, nodes[callback_node].c as i32, result.typ, nodes[returning.a]); }
                callback_scopes.push(CallbackScope { declaration: callback_node, instance: instance, env: env, owner: current_owner });
                cursor = edges[cursor].next; continue;
            }
            var action = decl.body.head;
            while action >= 0 {
                let statement = nodes[edges[action].value];
                if statement.kind == FLUSH || statement.kind == FLUSH_SCOPE {
                    action = edges[action].next; continue;
                }
                if statement.kind == ON_FLUSH || statement.kind == ON_SETTLED {
                    if decl.param_type != RESET_TYPE { error_node(store("lifecycle callbacks may not capture borrowed callback arguments"), statement); }
                    action = edges[action].next; continue;
                }
                if statement.kind != ACTION || statement.flag || statement.a < 0 { fail("component callbacks currently support synchronous signal assignments only"); }
                let target = lookup(env, statement.text);
                if target < 0 || env.entries[target].kind != SIGNAL { fail("callback may only update its owning writable signal"); }
                nodes[edges[action].value].resolved_declaration = env.entries[target].declaration;
                if nodes[statement.a].kind == FLUSH_SCOPE { action = edges[action].next; continue; }
                in_event = true; var checked = if decl.param_type == RESET_TYPE { lower_expression(statement.a, callback_env) } else { lower_expression(statement.a, callback_env, decl.setter, Value { code: store("__callback_arg"), typ: decl.param_type }) }; in_event = false;
                if checked.typ == STRING_TYPE && env.entries[target].value.typ == OWNED_TEXT_TYPE { checked = owned(checked); }
                if checked.typ != env.entries[target].value.typ { expected_type_error("callback assignment type does not match its signal", statement.text, env.entries[target].value.typ, checked.typ, statement); }
                action = edges[action].next;
            }
            callback_scopes.push(CallbackScope { declaration: callback_node, instance: instance, env: env, owner: current_owner });
            let local_bound = bound_callbacks.len; bound_callbacks.push(BoundCallback { name: decl.name, param: decl.setter, param_type: decl.param_type, result_type: nodes[callback_node].c as i32, body: nodes[callback_node].list, env: env, owner: current_owner });
            bind(env, Binding { name: decl.name, kind: CONSTANT, value: Value { typ: CALLBACK_TYPE, callback: local_bound, callback_type: decl.param_type, callback_result_type: nodes[callback_node].c as i32 } });
            cursor = edges[cursor].next; continue;
        }
        if decl.kind == EFFECT {
            let trigger = lower_expression(decl.expression, env);
            if async_view_mode && effects_mode && trigger.typ != INT_TYPE && trigger.typ != BOOL_TYPE && trigger.typ != STRING_TYPE { error_node(store("async-view effect helper triggers support only i64, bool or bounded string"), nodes[decl.expression]); }
            if trigger.typ != INT_TYPE && trigger.typ != BOOL_TYPE && !(async_view_mode && effects_mode && trigger.typ == STRING_TYPE) && trigger.typ != OWNED_TEXT_TYPE && !(trigger.typ >= RECORD_BASE && trigger.typ < LIST_BASE) && trigger.typ < ENUM_BASE { fail("effect triggers require i64, bool, string, imported fieldless enum or a declared record"); }
            in_effect_apply = true;
            var effect_env = env;
            var body: u8[>..] = []; let cleanup_start = effect_cleanup_calls.len; let cleanup_arg_start = effect_cleanup_arg_types.len; var cleanup_count: i64 = 0; var capture = Text {}; var capture_index: i64 = -1; var capture_type: i32 = INT_TYPE; var statement = decl.body.head;
            while statement >= 0 {
                let statement_node = nodes[edges[statement].value];
                if statement_node.kind == EFFECT_LET {
                    if capture.len > 0 { fail("effect cleanup local must be followed by cleanup"); }
                    if same(statement_node.text, decl.name) || lookup(effect_env, statement_node.text) >= 0 { fail("effect helper locals must not shadow component bindings or the effect parameter"); }
                    let value = lower_expression(statement_node.a, effect_env, decl.name, Value { code: store("effect_value"), typ: trigger.typ });
                    if statement_node.b >= 0 { value.typ = statement_node.b as i32; }
                    if value.typ != INT_TYPE && value.typ != BOOL_TYPE { fail("effect cleanup handles support only i64 or bool; owned UTF-8 is available only as an additional cleanup argument"); }
                    capture = statement_node.text; capture_index = cleanup_count; capture_type = value.typ; format(body, "            let effect_capture", capture_index, "=", view(value.code), ";\n"); bind(effect_env, Binding { name: capture, kind: PROP, value: Value { code: cat(store("effect_capture"), number(capture_index)), typ: capture_type } });
                } else if statement_node.kind == EFFECT_CLEANUP {
                    if capture.len == 0 || !same(capture, statement_node.text) { fail("cleanup must register the preceding effect local"); }
                    var cleanup_args: u8[>..] = []; var arg = statement_node.list.head; var first = true; var arg_index: i64 = 0;
                    while arg >= 0 {
                        if first { first = false; arg = edges[arg].next; continue; }
                        let argument = lower_expression(edges[arg].value, effect_env, decl.name, Value { code: store("effect_value"), typ: trigger.typ });
                        if async_view_mode && effects_mode && argument.typ != INT_TYPE && argument.typ != BOOL_TYPE { error_node(store("async-view cleanup captures support only i64 or bool"), nodes[edges[arg].value]); }
                        if argument.typ != INT_TYPE && argument.typ != BOOL_TYPE && argument.typ != OWNED_TEXT_TYPE { fail("cleanup captured arguments support only i64, bool or bounded owned string"); }
                        if cleanup_args.len > 0 { cleanup_args.append(", "); }
                        let argument_slot = effect_cleanup_arg_types.len;
                        if argument.typ == OWNED_TEXT_TYPE { format(cleanup_args, "av::view(effect_cleanup_arg", argument_slot, ")"); }
                        else { format(cleanup_args, "effect_cleanup_arg", argument_slot); }
                        format(body, "            effect_cleanup_arg", argument_slot, " = ", view(argument.code), ";\n");
                        effect_cleanup_arg_types.push(argument.typ);
                        arg_index++; arg = edges[arg].next;
                    }
                    effect_cleanup_calls.push(statement_node.aux); effect_cleanup_types.push(capture_type); effect_cleanup_args.push(store(cleanup_args)); effect_cleanup_arg_counts.push(arg_index as i32); cleanup_count++; capture = Text {}; capture_index = -1;
                } else {
                    var arguments: u8[>..] = []; var arg = statement_node.list.head; var first = true;
                    while arg >= 0 {
                        if !first { arguments.append(", "); } first = false;
                        let value = lower_expression(edges[arg].value, effect_env, decl.name, Value { code: store("effect_value"), typ: trigger.typ });
                        if async_view_mode && effects_mode && statement_node.kind != PRINT && value.typ != INT_TYPE && value.typ != BOOL_TYPE && value.typ != STRING_TYPE { error_node(store("async-view effect helpers support only i64, bool or bounded string arguments"), nodes[edges[arg].value]); }
                        if async_view_mode && value.typ >= RECORD_BASE && value.typ < ENUM_BASE { fail("effect print requires a scalar or string record field"); }
                        if statement_node.kind == PRINT {
                            let temporary = cat(store("effect_argument"), number(edges[arg].value));
                            format(body, "            let ", view(temporary), " = ", view(value.code), ";\n");
                            if value.typ == OWNED_TEXT_TYPE || (async_view_mode && value.typ == STRING_TYPE) {
                                format(arguments, "av::view(", view(temporary), ")");
                            } else { arguments.append(view(temporary)); }
                        } else if async_view_mode && value.typ == STRING_TYPE {
                            let temporary = cat(store("effect_argument"), number(edges[arg].value));
                            format(body, "            let ", view(temporary), " = ", view(value.code), ";\n");
                            format(arguments, "av::view(", view(temporary), ")");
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
            if async_view_mode && effects_mode && trigger.typ == STRING_TYPE && cleanup_count > 0 { error_node(store("async-view string effects do not support cleanup captures"), nodes[decl.expression]); }
            effects.push(Effect { instance: instance, trigger: trigger, body: store(body), owner: current_owner, cleanup_start: cleanup_start, cleanup_count: cleanup_count, cleanup_arg_start: cleanup_arg_start });
            in_effect_apply = false;
            capture_projection_bounds(trigger);
            cursor = edges[cursor].next; continue;
        }
        if lookup(env, decl.name) >= 0 || (decl.setter.len > 0 && (lookup(env, decl.setter) >= 0 || same(decl.setter, decl.name))) {
            error(cat(store("duplicate binding in "), name, store(": "), decl.name), if decl.expression >= 0 { nodes[decl.expression].pos } else { -1 });
        }
        if decl.kind == REF_DECL {
            let slot = ref_slots.len;
            if slot >= 16 { fail("at most 16 logical DOM refs are supported per client"); }
            ref_slots.push(RefSlot { name: decl.name, interface_name: decl.setter, node: -1 });
            bind(env, Binding { name: decl.name, kind: CONSTANT, value: Value { code: number(slot), typ: REF_TYPE } });
            cursor = edges[cursor].next; continue;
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
            if !synchronous_selector_inputs(selector.deps) { error_node(store("conditional async signal selector must depend only on synchronous sources and memos"), nodes[init.a]); }
            if async_compiler::functions[async_function].result_type != async_compiler::functions[other_function].result_type { fail("conditional async branches must return the same type"); }
        }
        if async_function >= 0 {
            if decl.kind != INFERRED { fail("async signal argument count does not match its function declaration"); }
            let typ = async_compiler::functions[async_function].result_type;
            if nodes[decl.expression].kind == TYPED && !same(nodes[decl.expression].text, type_name(typ)) {
                let typed = nodes[decl.expression]; let expected = if typed.aux.len > 0 { typed.aux } else { typed.text }; let actual = async_compiler::source_type_name(typ);
                error_node(cat(store("async signal annotation does not match its function result type: expects "), expected, store(", received "), actual), nodes[initializer]);
            }
            value = Value { code: if typ == BOOL_TYPE { store("false") } else if typ == INT_TYPE { store("0") } else if typ == STRING_TYPE { store("av::Text{}") } else { cat(type_name(typ), store("{}")) }, typ: typ, deps: async_argument.deps | other_argument.deps | selector.deps };
        }
        if async_function < 0 { value = lower_expression(decl.expression, env); }
        if decl.kind == CONSTANT {
            if value.deps != 0 { hint_code("GANDR-R002", "use signal for a tracked value, or untrack(...) for an intentional snapshot"); error_node(store("reactive let initializer requires signal; use untrack(...) for a constant snapshot"), nodes[decl.expression]); }
            // Constants must be evaluated once, not inlined if they read state via untrack.
            // Scalar let snapshots use a read-only field; literal constants can be inlined.
        }
        if value.typ == STRING_TYPE && !async_view_mode { value = owned(value); }
        if value.resource >= 0 {
            if decl.kind != CONSTANT { fail("resource handles are only supported as synchronous let bindings"); }
            bind(env, Binding { name: decl.name, kind: CONSTANT, value: value });
            cursor = edges[cursor].next; continue;
        }
        if value.resource_contract >= 0 && value.resource_op == 2 { fail("resource cleanup must be generated at scope exit"); }
        if fields.len >= 63 { fail("prototype supports at most 63 reactive bindings per page"); }
        let kind = if async_function >= 0 { ASYNC_SIGNAL } else if decl.kind == INFERRED { if value.deps == 0 { SIGNAL } else { MEMO } }
            else { decl.kind };
        let declaration_index = edges[cursor].value; declarations[declaration_index].resolved_type = value.typ;
        let id = fields.len;
        fields.push(Field { instance: instance, name: decl.name, kind: kind, value: value, owner: current_owner, origin: decl.expression });
        if kind == MEMO { capture_projection_bounds(value); }
        if async_function >= 0 {
            if async_signals.len >= 16 { fail("async-view supports at most sixteen async signals"); }
            async_signals.push(AsyncSignal { field: id, function: async_function, argument: async_argument, otherwise: other_function, other_argument: other_argument, selector: selector });
        }
        if async_function >= 0 || (value.deps & async_influence) != 0 { async_influence |= (1 as u64) << id; }
        bind(env, Binding { name: decl.name, kind: kind, field: id, value: value, declaration: declaration_index });
        if decl.setter.len > 0 { bind(env, Binding { name: decl.setter, kind: SETTER, field: id, value: value, declaration: declaration_index }); }
        cursor = edges[cursor].next;
    }
    if depth == 0 { keyed_page_top_groups = keyed_count_top_level_for(components[index].tree); }
    let previous_component = current_component; current_component = index;
    let previous_instance = current_instance; current_instance = instance;
    let previous_lexical_instance = lexical_instance; lexical_instance = instance;
    lower_element(component.tree, env, instance, depth + 1, 0);
    if depth == 0 { validate_initial_guarded_projections(); }
    // Composition checks run after discovery so source order cannot admit
    // mixed ref handlers before a later dynamic group is encountered.
    if depth == 0 && (keyed_groups.len > 0 || conditional_branches.len > 0) {
        for event in events {
            if event.instructions.count > 1 {
                var step = event.instructions.head;
                while step >= 0 {
                    if instructions[edges[step].value].kind == REF_FOCUS_INSTRUCTION { error_node(store("mixed ref focus handlers do not support Show or keyed groups"), nodes[component.tree]); }
                    step = edges[step].next;
                }
            }
        }
    }
    var ref_check = ref_start;
    while ref_check < ref_slots.len { if ref_slots[ref_check].node < 0 { fail("declared ref must be attached exactly once"); } ref_check++; }
    for i in props.count { let value = props.entries[i].value; if value.typ == CHILDREN_TYPE && !child_slots[value.children].attached && !child_slots[value.children].optional { fail("required Children must be placed exactly once; insert {children} or forward it through nested markup"); } }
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
        let value = lower_pending_value(n.a, env);
        if stream_output_mode { stream_add(StreamNode { kind: STREAM_VALUE, value: value.code, typ: value.typ, deps: value.deps, binding: bindings.len, pos: n.pos }); }
        if value.typ >= RECORD_BASE && value.typ < ENUM_BASE { fail("render a scalar record field, not an entire record/collection"); }
        let index = bindings.len; add_view_binding(ViewBinding { instance: instance, kind: 0, value: value, owner: current_owner });
        html_text(cat(store("<span data-gs-text=\""), number(index), store("\">")));
        formatted(value); html_text(store("</span>")); return;
    }
    if eq(n.text, "Show") { if stream_output_mode { fail("--stream-output does not support Show; lower a static component boundary"); } lower_show(n, env, instance, component_depth, markup_depth); return; }
    if eq(n.text, "Errored") { if stream_output_mode { fail("--stream-output does not support Errored boundaries"); } lower_errored(n, env, instance, component_depth, markup_depth); return; }
    if eq(n.text, "Reveal") { lower_reveal(n, env, instance, component_depth, markup_depth); return; }
    if eq(n.text, "Loading") { lower_loading(n, env, instance, component_depth, markup_depth); return; }
    if eq(n.text, "For") { if stream_output_mode { fail("--stream-output does not support keyed lists"); } if current_error >= 0 { fail("For inside Errored is not supported in the first slice"); } lower_keyed(n, env, instance, component_depth, markup_depth); return; }
    if stream_output_mode && (eq(n.text, "Title") || eq(n.text, "Meta")) { fail("--stream-output document head integration is not implemented"); }
    if lower_head(id) { if current_error_fallback { fail("document head components inside Errored fallback are not supported"); } if current_loading >= 0 { fail("document head components inside Loading need dynamic head ownership, which is not implemented"); } if current_branch >= 0 { fail("document head components inside Show require dynamic head ownership, which is not implemented"); } if current_owner >= 0 { fail("document head components inside keyed rows need dynamic head ownership, which is not implemented"); } return; }
    if component_index(n.text) >= 0 {
        if current_error_fallback { fail("Errored fallback may contain only intrinsic HTML and error/reset expressions"); }
        let definition = components[component_index(n.text)]; var children_parameter = -1; var parameter = definition.props.head;
        while parameter >= 0 { let candidate = edges[parameter].value; if nodes[candidate].a == CHILDREN_TYPE && eq(nodes[candidate].text, "children") { children_parameter = candidate; } parameter = edges[parameter].next; }
        if children_parameter < 0 && n.list.count > 0 { fail("nested component content requires a Children parameter named children"); }
        var props = Env {}; var cursor = n.attrs.head;
        while cursor >= 0 {
            let attr = nodes[edges[cursor].value]; var value = Value {};
            let child = components[component_index(n.text)]; var declaration = -1; var q = child.props.head;
            while q >= 0 { let expected = nodes[edges[q].value]; if same(expected.text, attr.text) { declaration = edges[q].value; break; } q = edges[q].next; }
            if declaration >= 0 && nodes[declaration].a == CHILDREN_TYPE {
                let supplied = nodes[attr.a]; let forwarded = if supplied.kind == NAME { lookup(env, supplied.text) } else { -1 };
                if forwarded >= 0 && env.entries[forwarded].value.typ == CHILDREN_TYPE { value = env.entries[forwarded].value; }
                else {
                    if supplied.kind != ELEMENT && supplied.kind != FRAGMENT { fail("Children props require GSX markup values or a Children binding"); }
                    var tree = List {};
                    if supplied.kind == FRAGMENT { tree = supplied.list; } else { append(tree, attr.a); }
                    if child_slots.len >= 128 { fail("page supports at most 128 Children attachments"); }
                    let slot = child_slots.len; child_slots.push(ChildSlot { tree: tree, env: env, component: current_component, lexical_instance: lexical_instance, depth: component_depth });
                    value = Value { typ: CHILDREN_TYPE, children: slot };
                }
            } else if declaration >= 0 && nodes[declaration].a >= LIST_BASE && nodes[declaration].a < ENUM_BASE {
                if collection_mode || async_view_mode || actions_mode || stream_output_mode {
                    error_node(store("record-list props require synchronous default components"), nodes[attr.a]);
                }
                if nodes[attr.a].kind != NAME && nodes[attr.a].kind != MEMBER { error_node(store("record-list props require a named source collection or a readonly record-list field"), nodes[attr.a]); }
                value = lower_expression(attr.a, env);
                if value.typ != nodes[declaration].a { expected_type_error("component prop type does not match its declaration", cat(n.text, store("."), attr.text), nodes[declaration].a as i32, value.typ, nodes[attr.a]); }
                if value.root < 0 || (fields[value.root].kind != SIGNAL && fields[value.root].kind != CONSTANT && !(current_owner >= 0 && fields[value.root].kind == ITEM && fields[value.root].owner == current_owner && value.member_path.len > 0)) { error_node(store("record-list props require a source collection with an existing owner"), nodes[attr.a]); }
            } else if declaration >= 0 && nodes[declaration].a == REF_TYPE {
                if nodes[attr.a].kind != NAME {
                    error_node(store("HTMLElement ref props require a direct named ref slot"), nodes[attr.a]);
                }
                let ref_binding = lookup(env, nodes[attr.a].text);
                if ref_binding < 0 || env.entries[ref_binding].value.typ != REF_TYPE {
                    error_node(store("HTMLElement ref props require a declared ref slot"), nodes[attr.a]);
                }
                if current_owner >= 0 || collection_mode || async_view_mode || actions_mode || stream_output_mode {
                    error_node(store("HTMLElement ref props are supported only in the static default profile"), nodes[attr.a]);
                }
                value = env.entries[ref_binding].value;
            } else if declaration >= 0 && nodes[declaration].a == CALLBACK_TYPE {
                if nodes[attr.a].kind != NAME { fail("callback props require a named local handler"); }
                let handler_name = nodes[attr.a].text; var callback = -1; var local = components[current_component].callbacks.head;
                let forwarded = lookup(env, handler_name);
                if forwarded >= 0 && env.entries[forwarded].value.typ == CALLBACK_TYPE { value = env.entries[forwarded].value; callback = value.callback; }
                while local >= 0 { let candidate = nodes[edges[local].value]; if same(candidate.text, handler_name) { callback = edges[local].value; break; } local = edges[local].next; }
                if callback < 0 { error_node(cat(store("unknown callback handler "), handler_name), nodes[attr.a]); }
                if value.typ != CALLBACK_TYPE {
                    let declaration_node = nodes[callback]; var scope = -1; var scope_cursor = callback_scopes.len;
                    while scope_cursor > 0 { scope_cursor--; let candidate = callback_scopes[scope_cursor]; if candidate.declaration == callback && candidate.instance == lexical_instance { scope = scope_cursor; break; } }
                    if scope < 0 { fail("callback handler is not available at this component declaration"); }
                    let bound = bound_callbacks.len;
                    bound_callbacks.push(BoundCallback { name: handler_name, param: declaration_node.aux, param_type: nodes[callback].b as i32, result_type: nodes[callback].c as i32, body: declaration_node.list, env: callback_scopes[scope].env, owner: callback_scopes[scope].owner });
                    value = Value { typ: CALLBACK_TYPE, callback: bound, callback_type: nodes[callback].b as i32, callback_result_type: nodes[callback].c as i32 };
                }
                if value.callback_type != nodes[declaration].b as i32 || value.callback_result_type != nodes[declaration].c as i32 {
                    let prefix = if value.callback_type != nodes[declaration].b as i32 { store("callback signature does not match the component declaration: ") } else { store("callback result signature does not match the component declaration: ") };
                    let expected = callback_signature(nodes[declaration].b as i32, nodes[declaration].c as i32);
                    let actual = callback_signature(value.callback_type, value.callback_result_type);
                    error_node(cat(prefix, cat(n.text, store("."), attr.text), store(" expects "), expected, store(", received "), actual), nodes[attr.a]);
                }
            } else {
                if declaration < 0 {
                    prop_name_hint(child);
                    error_node(cat(store("unknown prop "), attr.text, store(" on "), n.text), attr);
                }
                value = lower_ui_value(attr.a, env);
                if value.typ != INT_TYPE && value.typ != BOOL_TYPE && value.typ < ENUM_BASE && !text_value(value) && (value.typ < RECORD_BASE || value.typ >= LIST_BASE) { fail("component props currently require i64, bool, enum, text or scalar records"); }
                let expected = nodes[declaration].a as i32;
                if value.typ != expected && !(expected == STRING_TYPE && value.typ == OWNED_TEXT_TYPE) { expected_type_error("component prop type does not match its declaration", cat(n.text, store("."), attr.text), expected, value.typ, nodes[attr.a]); }
            }
            bind(props, Binding { name: attr.text, kind: PROP, value: value });
            cursor = edges[cursor].next;
        }
        if children_parameter >= 0 && n.list.count > 0 {
            if lookup(props, nodes[children_parameter].text) >= 0 { fail("Children content supplied both as nested markup and a prop"); }
            if child_slots.len >= 128 { fail("page supports at most 128 Children attachments"); }
            let slot = child_slots.len;
            child_slots.push(ChildSlot { tree: n.list, env: env, component: current_component, lexical_instance: lexical_instance, depth: component_depth });
            bind(props, Binding { name: nodes[children_parameter].text, kind: PROP, value: Value { typ: CHILDREN_TYPE, children: slot } });
        }
        parameter = definition.props.head;
        while parameter >= 0 {
            let declaration = edges[parameter].value;
            if nodes[declaration].a == CHILDREN_TYPE && lookup(props, nodes[declaration].text) < 0 {
                if nodes[declaration].b < 0 { fail("component requires nested Children content or a markup-valued Children prop"); }
                let supplied = nodes[nodes[declaration].b];
                if supplied.kind != FRAGMENT || supplied.list.count != 0 { fail("Children defaults must be an empty fragment <></>"); }
                if child_slots.len >= 128 { fail("page supports at most 128 Children attachments"); }
                let slot = child_slots.len; child_slots.push(ChildSlot { tree: supplied.list, env: env, component: current_component, lexical_instance: lexical_instance, depth: component_depth, optional: true });
                bind(props, Binding { name: nodes[declaration].text, kind: PROP, value: Value { typ: CHILDREN_TYPE, children: slot } });
            }
            parameter = edges[parameter].next;
        }
        if stream_output_mode { let marker = stream_add(StreamNode { kind: STREAM_COMPONENT_OPEN, text: n.text, instance: instance, pos: n.pos }); let previous = stream_parent; stream_enter(marker); lower_component(n.text, props, component_depth, n.pos); stream_leave(previous); stream_add(StreamNode { kind: STREAM_COMPONENT_CLOSE, text: n.text, instance: instance, pos: n.pos }); }
        else { lower_component(n.text, props, component_depth, n.pos); } return;
    }
    if !allowed_tag(n.text) {
        if component_name_like(n.text) { component_name_hint(); error_node(cat(store("unknown component "), n.text), n); }
        error_node(cat(store("unsupported intrinsic element or unknown component "), n.text), n);
    }
    if eq(n.text, "form") { component_form_control(); }
    if eq(n.text, "select") || eq(n.text, "option") || radio_element(n) { component_form_control(); }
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
    var child_language: i32 = 0; var textarea_value: i64 = -1; var select_value: i64 = -1; var typed_text_event = false;
    while cursor >= 0 {
        let attr = nodes[edges[cursor].value];
        let val = nodes[attr.a];
        if eq(attr.text, "ref") {
            if val.kind != NAME { fail("ref requires a named HTMLElement slot"); }
            let ref_binding = lookup(env, val.text);
            if ref_binding < 0 || env.entries[ref_binding].value.typ != REF_TYPE { fail("ref must name a declared HTMLElement slot"); }
            if actions_mode { error_node(store("refs are not supported in the actions profile"), val); }
            if current_owner >= 0 || collection_mode || async_view_mode { error_node(store("refs are supported only in the static default profile"), val); }
            let slot, slot_ok = parse_int(view(env.entries[ref_binding].value.code));
            if !slot_ok || slot < 0 || slot >= ref_slots.len { fail("ref must name a declared HTMLElement slot"); }
            if ref_slots[slot].node >= 0 { error_node(store("a ref declaration may be attached only once per component instance"), val); }
            ref_slots[slot].node = node_id;
            html_text(cat(store(" data-gs-ref=\""), number(slot), store("\"")));
            cursor = edges[cursor].next; continue;
        }
        if eq(attr.text, "required") {
            if async_view_mode {
                if !text_element(n) && !checkbox_element(n) && !eq(n.text, "select") && !radio_element(n) { fail("required in async components requires a supported input, textarea or select"); }
                component_form_control();
            }
            else { static_form_control(); }
        }
        if eq(n.text, "code") && eq(attr.text, "class") && val.kind == STRING { child_language = syntax::language_class(view(val.text)); }
        if eq(attr.text, "onClick") {
            if val.kind != HANDLER { fail("onClick requires an arrow function"); }
            let event = lower_event(attr.a, env, instance);
            html_text(cat(store(" data-gs-click=\""), number(event), store("\"")));
        } else if eq(attr.text, "onFocus") || eq(attr.text, "onBlur") {
            if !focusable_element(n) { fail("onFocus/onBlur require a focusable input, textarea, select or button"); }
            if collection_mode { fail("onFocus/onBlur require component elements outside collections"); }
            if current_owner >= 0 && (async_view_mode || actions_mode || stream_output_mode) { error_node(store("keyed focus handlers require the synchronous default profile"), attr); }
            if val.kind != HANDLER || nodes[attr.a].aux.len != 0 { fail("onFocus/onBlur require a no-argument arrow handler"); }
            let event = lower_event(attr.a, env, instance);
            html_text(cat(store(if eq(attr.text, "onFocus") { " data-gs-focus=\"" } else { " data-gs-blur=\"" }), number(event), store("\"")));
        } else if eq(attr.text, "onInput") {
            if !text_element(n) || current_owner >= 0 || collection_mode { error_node(store("onInput requires a static text/search/email/password/number input or textarea outside keyed rows and collections"), attr); }
            if val.kind != HANDLER { fail("onInput requires a typed event arrow function"); }
            let event = lower_event(attr.a, env, instance, 2); html_text(cat(store(" data-gs-input=\""), number(event), store("\"")));
            typed_text_event = true;
        } else if eq(attr.text, "onKeyDown") {
            if !text_element(n) { fail("onKeyDown requires a text/search/email/password/number input or textarea"); }
            if current_owner >= 0 || collection_mode { fail("onKeyDown requires text controls outside keyed rows and collections"); }
            if val.kind != HANDLER { fail("onKeyDown requires a typed event arrow function"); }
            let event = lower_event(attr.a, env, instance, 3);
            html_text(cat(store(" data-gs-keydown=\""), number(event), store("\"")));
            typed_text_event = true;
        } else if eq(attr.text, "onSubmit") {
            if !eq(n.text, "form") { fail("onSubmit requires a form"); } component_form_control();
            if val.kind != HANDLER { fail("onSubmit requires a no-argument arrow handler"); }
            let event = lower_event(attr.a, env, instance); html_text(cat(store(" data-gs-submit=\""), number(event), store("\"")));
        } else if eq(attr.text, "onChange") {
            if eq(n.text, "select") || radio_element(n) {
                component_form_control(); if val.kind != HANDLER { fail("value onChange requires a named event arrow handler"); }
                let event = lower_event(attr.a, env, instance, 2); html_text(cat(store(" data-gs-value-change=\""), number(event), store("\"")));
                typed_text_event = true;
                cursor = edges[cursor].next; continue;
            }
            if !checkbox_element(n) { fail("onChange requires a checkbox, radio or single select"); }
            if val.kind != HANDLER { fail("checkbox onChange requires an arrow function"); }
            let event = lower_event(attr.a, env, instance, 1);
            html_text(cat(store(" data-gs-change=\""), number(event), store("\"")));
        } else {
            let number_constraint = eq(attr.text, "min") || eq(attr.text, "max") || eq(attr.text, "step");
            if number_constraint && number_element(n) {
                if val.kind != STRING { error_node(store("number input min, max and step require static string literals"), val); }
            } else if !allowed_attr(attr.text) {
                if eq(attr.text, "className") { hint("use class for CSS class names"); }
                error_node(cat(store("unsupported attribute "), attr.text), attr);
            }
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
                add_view_binding(ViewBinding { instance: instance, kind: 1, value: numeric, node: node_id, name: attr.text, owner: current_owner });
                cursor = edges[cursor].next; continue;
            }
            if eq(attr.text, "value") && (text_element(n) || eq(n.text, "select")) {
                let value = if eq(n.text, "input") { lower_ui_value(attr.a, env) } else { lower_expression(attr.a, env) }; if !text_value(value) { error_node(store("text control value requires string"), val); }
                if eq(n.text, "textarea") { textarea_value = attr.a; }
                else if eq(n.text, "select") { select_value = attr.a; }
                else { html_text(store(" value=\"")); formatted(value); html_text(store("\"")); }
                add_view_binding(ViewBinding { instance: instance, kind: 3, value: value, node: node_id, name: attr.text, owner: current_owner }); cursor = edges[cursor].next; continue;
            }
            if val.kind == STRING {
                if eq(attr.text, "disabled") || eq(attr.text, "required") || eq(attr.text, "hidden") { expected_type_error("boolean attribute type mismatch", attr.text, BOOL_TYPE, STRING_TYPE, val); }
                if eq(attr.text, "checked") { fail("checked requires a boolean expression on input type=\"checkbox\""); }
                html_text(cat(store(" "), attr.text, store("=\""), html_escape(val.text, true), store("\"")));
            } else {
                let value = if eq(attr.text, "checked") || (eq(attr.text, "disabled") && focusable_element(n)) { lower_ui_value(attr.a, env) } else { lower_pending_value(attr.a, env) };
                if eq(attr.text, "checked") {
                    if (!checkbox_element(n) && !radio_element(n)) || value.typ != BOOL_TYPE { fail("checked requires a boolean on checkbox or radio input"); }
                    html_flush();
                    format(html_code, "    if ", view(value.code), " { out.append(\" checked\"); }\n");
                    add_view_binding(ViewBinding { instance: instance, kind: 2, value: value, node: node_id, name: attr.text, owner: current_owner });
                    cursor = edges[cursor].next; continue;
                } else if eq(attr.text, "disabled") || eq(attr.text, "required") {
                    if value.typ != BOOL_TYPE { expected_type_error("boolean attribute type mismatch", attr.text, BOOL_TYPE, value.typ, val); }
                    html_flush();
                    format(html_code, "    if ", view(value.code), " { out.append(\" ", view(attr.text), "\"); }\n");
                } else if eq(attr.text, "hidden") {
                    if value.typ != BOOL_TYPE { expected_type_error("boolean attribute type mismatch", attr.text, BOOL_TYPE, value.typ, val); }
                    html_flush();
                    format(html_code, "    if ", view(value.code), " { out.append(\" hidden\"); }\n");
                } else {
                    html_text(cat(store(" "), attr.text, store("=\""))); formatted(value); html_text(store("\""));
                }
                if value.typ >= RECORD_BASE && value.typ < ENUM_BASE { fail("attributes require scalar values"); }
                add_view_binding(ViewBinding { instance: instance, kind: 1, value: value, node: node_id, name: attr.text, owner: current_owner });
            }
        }
        cursor = edges[cursor].next;
    }
    // One identity per text-event element, even when input and keydown share
    // the control. Branch/error nodes already emitted their live generation.
    if typed_text_event && async_view_mode && current_branch < 0 && !current_error_fallback {
        html_text(cat(store(" data-gs-component=\""), number(instance), store("\" data-gs-component-generation=\"")));
        html_flush(); format(html_code, "    format(out, static_event_generation());\n"); html_text(store("\""));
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

fn keyed_member_type(typ: i32, name: Text) -> i32 {
    if typ < RECORD_BASE || typ >= LIST_BASE { return -1; }
    var p = records[typ - RECORD_BASE].fields.head;
    while p >= 0 { let member = nodes[edges[p].value]; if same(member.text, name) { return member.a as i32; } p = edges[p].next; }
    return -1;
}
recursive fn keyed_path_type(id: i64, parameter: Text, record: i32, depth: i64 = 0) -> i32 {
    if id < 0 || depth > 64 { return -1; }
    let n = nodes[id];
    if n.kind == NAME { return if same(n.text, parameter) { record } else { -1 }; }
    if n.kind != MEMBER { return -1; }
    return keyed_member_type(keyed_path_type(n.a, parameter, record, depth + 1), n.text);
}
recursive fn keyed_integer_expression(id: i64, parameter: Text, record: i32, depth: i64 = 0) -> bool {
    if depth > 64 { return false; }
    if id < 0 { return false; }
    let n = nodes[id];
    if n.kind == NUM { return true; }
    if n.kind == NAME { return false; }
    if n.kind == MEMBER { return keyed_path_type(id, parameter, record, depth) == INT_TYPE; }
    if n.kind == UNARY { return eq(n.text, "-") && keyed_integer_expression(n.a, parameter, record, depth + 1); }
    if n.kind == BINARY {
        if !eq(n.text, "+") && !eq(n.text, "-") && !eq(n.text, "*") { return false; }
        return keyed_integer_expression(n.a, parameter, record, depth + 1) && keyed_integer_expression(n.b, parameter, record, depth + 1);
    }
    return false;
}
recursive fn keyed_contains_for(id: i64, visited: i64&, depth: i64 = 0) -> bool {
    if id < 0 { return false; }
    if depth > 64 || visited >= 4096 { error_node(store("keyed component discovery exceeds its bounded markup walk"), nodes[id]); }
    visited++;
    let n = nodes[id]; if n.kind == ELEMENT && eq(n.text, "For") { return true; }
    // Only walk structural markup edges. Scalar expression fields on other
    // nodes are metadata, not child trees, and may contain unrelated ids.
    if n.kind != ELEMENT && n.kind != FRAGMENT && n.kind != ROW_BLOCK { return false; }
    if n.kind == ELEMENT {
        let component = component_index(n.text);
        if component >= 0 && keyed_contains_for(components[component].tree, visited, depth + 1) { return true; }
        var attribute = n.attrs.head;
        while attribute >= 0 {
            let value = nodes[edges[attribute].value].a;
            if value >= 0 && (nodes[value].kind == ELEMENT || nodes[value].kind == FRAGMENT) && keyed_contains_for(value, visited, depth + 1) { return true; }
            attribute = edges[attribute].next;
        }
    }
    var p = n.list.head; while p >= 0 { if keyed_contains_for(edges[p].value, visited, depth + 1) { return true; } p = edges[p].next; }
    if n.kind == ROW_BLOCK && n.a >= 0 && keyed_contains_for(n.a, visited, depth + 1) { return true; }
    return false;
}
var keyed_page_top_groups: i64 = 1;
struct KeyedCapacityEstimate { fields: i64 = 0, groups: i64 = 0, known: bool = true }
fn keyed_estimate_add(total: KeyedCapacityEstimate&, next: KeyedCapacityEstimate) {
    if total.fields > 63 || next.fields > 63 || total.fields + next.fields > 63 { total.fields = 64; total.known = false; } else { total.fields += next.fields; }
    if total.groups > 16 || next.groups > 16 || total.groups + next.groups > 16 { total.groups = 17; total.known = false; } else { total.groups += next.groups; }
    total.known = total.known && next.known;
}
recursive fn keyed_estimate_tree(id: i64, candidate: i64, depth: i64 = 0) -> KeyedCapacityEstimate {
    var result = KeyedCapacityEstimate {};
    if id < 0 || depth > 64 { result.known = false; return result; }
    let n = nodes[id];
    if n.kind == TEXT || n.kind == NUM || n.kind == BOOL { return result; }
    if n.kind == ROW_BLOCK { return keyed_estimate_tree(n.a, candidate, depth + 1); }
    if n.kind == ELEMENT && eq(n.text, "For") {
        if n.list.count != 1 { result.known = false; return result; }
        let row = nodes[edges[n.list.head].value];
        if row.kind != ROW_BLOCK { result.known = false; return result; }
        let body = keyed_estimate_tree(row.a, candidate, depth + 1);
        if !body.known { result.known = false; return result; }
        if body.fields > 63 || candidate > 0 && body.fields > (63 - candidate) / candidate { result.fields = 64; result.known = false; } else { result.fields = candidate * (1 + body.fields); }
        if body.groups > 16 || candidate > 0 && body.groups > 16 / candidate { result.groups = 17; result.known = false; } else { result.groups = 1 + candidate * body.groups; }
        return result;
    }
    if n.kind == ELEMENT {
        let component = component_index(n.text);
        if component >= 0 {
            let c = components[component]; var cursor = c.declarations.head;
            while cursor >= 0 {
                let declaration = declarations[edges[cursor].value];
                if declaration.kind == INFERRED || declaration.kind == CONSTANT { result.fields++; }
                else if declaration.kind != CALLBACK && declaration.kind != EFFECT && declaration.kind != REF_DECL && declaration.kind != ON_SETTLED && declaration.kind != ON_FLUSH { result.known = false; }
                cursor = edges[cursor].next;
            }
            keyed_estimate_add(result, keyed_estimate_tree(c.tree, candidate, depth + 1));
            // Markup-valued Children are lowered at the call site in addition
            // to the component tree's {children} slot. Count that attachment
            // explicitly so a nested For cannot under-estimate its layout.
            var attribute = n.attrs.head;
            while attribute >= 0 {
                let attr = nodes[edges[attribute].value];
                if eq(attr.text, "children") {
                    let child = nodes[attr.a];
                    if child.kind == ELEMENT || child.kind == FRAGMENT { keyed_estimate_add(result, keyed_estimate_tree(attr.a, candidate, depth + 1)); }
                    else { result.known = false; }
                }
                attribute = edges[attribute].next;
            }
        }
    }
    if n.kind != ELEMENT && n.kind != FRAGMENT && n.kind != ROW_BLOCK { return result; }
    var cursor = n.list.head; while cursor >= 0 { keyed_estimate_add(result, keyed_estimate_tree(edges[cursor].value, candidate, depth + 1)); cursor = edges[cursor].next; }
    return result;
}
recursive fn keyed_count_top_level_for(id: i64, depth: i64 = 0) -> i64 {
    if id < 0 || depth > 64 { return 0; }
    let n = nodes[id]; if n.kind == ELEMENT && eq(n.text, "For") { return 1; }
    if n.kind == ELEMENT {
        let component = component_index(n.text); if component >= 0 {
            var count = keyed_count_top_level_for(components[component].tree, depth + 1);
            var attribute = n.attrs.head;
            while attribute >= 0 { let attr = nodes[edges[attribute].value]; if eq(attr.text, "children") { count += keyed_count_top_level_for(attr.a, depth + 1); } attribute = edges[attribute].next; }
            var child = n.list.head; while child >= 0 { count += keyed_count_top_level_for(edges[child].value, depth + 1); child = edges[child].next; }
            return count;
        }
    }
    if n.kind != ELEMENT && n.kind != FRAGMENT && n.kind != ROW_BLOCK { return 0; }
    var total: i64 = 0; var cursor = n.list.head; while cursor >= 0 { total += keyed_count_top_level_for(edges[cursor].value, depth + 1); cursor = edges[cursor].next; } return total;
}
fn keyed_capacity_for(row_root: i64, nested: bool, parent: i64, origin: Node) -> i64 {
    if parent >= 0 { return keyed_groups[parent / LIST_CAPACITY].capacity; }
    if !nested { return LIST_CAPACITY; }
    // Preserve admitted mixed/sibling layouts. Greedily consuming the budget
    // here would reject a later sibling that fitted the two-row contract.
    if keyed_page_top_groups > 1 { return 2; }
    var candidate: i64 = LIST_CAPACITY;
    while candidate >= 2 {
        let estimate = keyed_estimate_tree(row_root, candidate);
        if estimate.known && fields.len + candidate * (1 + estimate.fields) <= 63 && keyed_groups.len + 1 + candidate * estimate.groups <= 16 { return candidate; }
        candidate--;
    }
    let minimum = keyed_estimate_tree(row_root, 2);
    if minimum.known && (fields.len + 2 * (1 + minimum.fields) > 63 || keyed_groups.len + 1 + 2 * minimum.groups > 16) { error_node(store("nested keyed layout exceeds the bounded field or group budget"), origin); }
    return 2;
}
recursive fn lower_keyed(n: Node, env: const Env&, instance: i64, component_depth: i64, markup_depth: i64) {
    if reveal_groups.len > 0 { fail("Reveal does not support keyed children in the first slice"); }
    if current_error >= 0 || error_boundaries.len > 0 { fail("For and Errored cannot share a page in this bounded profile"); }
    if current_loading >= 0 { fail("For inside Loading requires nested dynamic ownership, which is not implemented"); }
    if current_branch >= 0 { fail("For inside Show requires nested dynamic ownership, which is not implemented"); }
    if current_owner >= 0 && (async_view_mode || actions_mode || stream_output_mode) { error_node(store("nested For requires the synchronous default profile"), n); }
    if current_owner >= 0 {
        var owner_depth: i64 = 1; var parent = keyed_groups[current_owner / LIST_CAPACITY].parent_owner;
        while parent >= 0 { owner_depth++; parent = keyed_groups[parent / LIST_CAPACITY].parent_owner; }
        if owner_depth >= 4 { error_node(store("nested keyed lists support at most four levels"), n); }
    }
    if (n.attrs.count != 2 && n.attrs.count != 3) || n.list.count != 1 { error_node(store("For requires each, keyed, exactly one child block and an optional static fallback"), n); }
    var each: i64 = -1; var fallback: i64 = -1; var selector = Text {}; var p = n.attrs.head;
    while p >= 0 {
        let attr = nodes[edges[p].value];
        if eq(attr.text, "each") && each < 0 { each = attr.a; }
        else if eq(attr.text, "keyed") && nodes[attr.a].kind == NAME && selector.len == 0 { selector = nodes[attr.a].text; }
        else if eq(attr.text, "fallback") && fallback < 0 { fallback = attr.a; }
        else { fail("For requires each and an explicit named keyed function"); }
        p = edges[p].next;
    }
    if each < 0 || selector.len == 0 || (nodes[each].kind != NAME && nodes[each].kind != MEMBER) { fail("For each currently requires a named source collection or parent record list"); }
    var source = lower_expression(each, env);
    if source.typ < LIST_BASE || source.root < 0 { fail("For each requires a scalar-record source collection"); }
    let parent_list = current_owner >= 0 && fields[source.root].kind == ITEM && fields[source.root].owner == current_owner && source.member_path.len > 0;
    if fields[source.root].kind != SIGNAL && fields[source.root].kind != CONSTANT && !parent_list { fail("derived collections need reconciliation support beyond this first keyed slice"); }
    if current_owner >= 0 { source.deps |= keyed_groups[current_owner / LIST_CAPACITY].source.deps; }
    let record = RECORD_BASE + source.typ - LIST_BASE;
    var key = Text {}; var key_expr = Text {};
    for function in key_functions {
        if !same(function.name, selector) { continue; }
        if function.record != record { fail("key function parameter does not match collection item type"); }
        let expr = nodes[function.expression];
        if expr.kind == MEMBER && nodes[expr.a].kind == NAME && same(nodes[expr.a].text, function.param) {
            let member = nodes[record_member(record, expr.text, function.expression)];
            if function.result != member.a || (function.result != INT_TYPE && function.result != STRING_TYPE) { error_node(store("key functions must return an i64 or string field matching the selected record member"), expr); }
            key = expr.text;
        } else {
            if function.result != INT_TYPE || !keyed_integer_expression(function.expression, function.param, record) { error_node(store("key functions require a direct i64 or string field, or pure integer arithmetic"), expr); }
            var key_env = Env {}; bind(key_env, Binding { name: function.param, kind: PROP, value: Value { code: store("item"), typ: record } });
            let lowered_key = lower_expression(function.expression, key_env);
            if lowered_key.typ != INT_TYPE { error_node(store("computed key functions must return i64"), expr); }
            key_expr = lowered_key.code;
        }
    }
    if key.len == 0 && key_expr.len == 0 { fail("For keyed requires a declared synchronous record key function"); }
    let row_block = nodes[edges[n.list.head].value];
    if row_block.kind != ROW_BLOCK { fail("For requires a named child block: { item => <Child ... /> }"); }
    var key_type = INT_TYPE;
    for function in key_functions { if same(function.name, selector) { key_type = function.result; break; } }
    if keyed_groups.len >= 16 { error_node(store("keyed pages support at most sixteen specialized list groups"), n); }
    let group = keyed_groups.len;
    var discovered: i64 = 0;
    let has_nested = keyed_contains_for(row_block.a, discovered);
    let capacity = keyed_capacity_for(row_block.a, has_nested, current_owner, n);
    let parent_owner = current_owner; keyed_groups.push(KeyedGroup { source: source, key: key, key_expr: key_expr, typ: record, key_type: key_type, capacity: capacity, parent_owner: parent_owner });
    let prior_owner = current_owner;
    for slot in capacity {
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
    current_owner = prior_owner;
    html_text(cat(store("<template data-gs-list-start=\""), number(group), store("\"></template>")));
    html_flush();
    format(html_code, "    html_group", group, "(out, s, include_nested);\n");
    html_text(cat(store("<template data-gs-list-end=\""), number(group), store("\"></template>")));
    if fallback >= 0 {
        // A literal empty view has no independent lifetime or callback state.
        // Reuse normal boolean attribute publication, outside the row range.
        if nodes[fallback].kind != ELEMENT { error_node(store("For fallback requires one static intrinsic root element"), nodes[fallback]); }
        var visited: i64 = 0; var bytes: i64 = 0;
        validate_keyed_fallback(fallback, visited, bytes);
        var root = nodes[fallback]; var attrs = List {}; var cursor = root.attrs.head;
        while cursor >= 0 {
            let attr = nodes[edges[cursor].value];
            if eq(attr.text, "hidden") { error_node(store("For fallback visibility is compiler-owned; omit hidden"), attr); }
            append(attrs, edges[cursor].value); cursor = edges[cursor].next;
        }
        let length = node(Node { kind: MEMBER, text: store("len"), a: each, pos: n.pos });
        let zero = node(Node { kind: NUM, text: store("0"), pos: n.pos });
        let hidden = node(Node { kind: BINARY, text: store("!="), a: length, b: zero, pos: n.pos });
        append(attrs, node(Node { kind: ATTR, text: store("hidden"), a: hidden, pos: n.pos }));
        root.attrs = attrs;
        lower_element(node(root), env, instance, component_depth, markup_depth + 1);
    }
}

recursive fn validate_keyed_fallback(id: i64, visited: i64&, bytes: i64&, depth: i64 = 0) {
    let n = nodes[id]; visited++; bytes += n.text.len;
    if depth > 256 || visited > 4096 || bytes > 262144 { error_node(store("For static fallback exceeds its nesting, node or literal budget"), n); }
    if n.kind == TEXT { return; }
    if n.kind != ELEMENT || !allowed_tag(n.text) { error_node(store("For fallback requires static intrinsic HTML without components or expressions"), n); }
    var cursor = n.attrs.head;
    while cursor >= 0 {
        let attr = nodes[edges[cursor].value];
        if nodes[attr.a].kind != STRING { error_node(store("For fallback attributes require string literals without handlers or reactive values"), attr); }
        bytes += attr.text.len + nodes[attr.a].text.len;
        if bytes > 262144 { error_node(store("For static fallback exceeds its literal budget"), attr); }
        cursor = edges[cursor].next;
    }
    cursor = n.list.head;
    while cursor >= 0 { validate_keyed_fallback(edges[cursor].value, visited, bytes, depth + 1); cursor = edges[cursor].next; }
}

// First conditional slice: a boolean selector and exactly one static component template.
recursive fn lower_show(n: Node, env: const Env&, instance: i64, component_depth: i64, markup_depth: i64) {
    // A bounded Show may live inside a Loading scope.  The branch remains
    // statically allocated; Loading owns only the fields of the currently
    // mounted branch, while conditional_compiler::sync_branches handles
    // cancellation/remount and generation invalidation.
    if !async_view_mode { error_node(store("Show currently requires the async-view profile"), n); }
    if current_owner >= 0 { error_node(store("Show inside keyed rows is not supported in this conditional slice"), n); }
    if conditional_branches.len >= 8 { error_node(store("conditional async-view supports at most eight Show branches"), n); }
    if n.list.count != 1 || n.attrs.count < 1 || n.attrs.count > 2 { error_node(store("Show requires when and exactly one component child; optional keyed must be literal true"), n); }
    var when: i64 = -1; var keyed = false; var keyed_origin: i64 = -1; var p = n.attrs.head;
    while p >= 0 {
        let attr = nodes[edges[p].value];
        if eq(attr.text, "when") { when = attr.a; }
        else if eq(attr.text, "keyed") {
            let value = nodes[attr.a];
            if value.kind != BOOL || value.a != 1 { error_node(store("Show keyed requires literal true; omit it for preserved children"), value); }
            keyed = true; keyed_origin = edges[p].value;
        }
        else { error_node(store("Show requires when and exactly one component child; accepts only when and optional keyed"), attr); }
        p = edges[p].next;
    }
    if when < 0 { error_node(store("Show requires when"), n); }
    if current_branch >= 0 {
        var parent = current_branch;
        if keyed { error_node(store("nested Show currently requires unkeyed boolean branches"), nodes[keyed_origin]); }
        while parent >= 0 {
            if conditional_branches[parent].keyed { error_node(store("nested Show currently requires unkeyed boolean ancestors"), n); }
            parent = conditional_branches[parent].parent;
        }
    }
    var condition = lower_expression(when, env); let key = condition;
    if (condition.deps & async_influence) != 0 || (condition.typ != BOOL_TYPE && !(keyed && condition.typ == INT_TYPE)) { error_node(store("Show when requires a synchronous boolean expression, or an integer with keyed"), nodes[when]); }
    if condition.typ == INT_TYPE { condition.code = cat(store("("), condition.code, store(" != 0)")); condition.typ = BOOL_TYPE; }
    for f, i in fields { if (condition.deps & ((1 as u64) << i)) != 0 && instances[f.instance].branch >= 0 { error_node(store("Show selectors cannot depend on conditional child state"), nodes[when]); } }
    let child = edges[n.list.head].value;
    if nodes[child].kind != ELEMENT || component_index(nodes[child].text) < 0 { error_node(store("Show requires one component child, such as <Panel />"), nodes[child]); }
    let branch = conditional_branches.len; let parent_branch = current_branch;
    conditional_branches.push(ConditionalBranch { condition: condition, keyed: keyed, key: key, parent: parent_branch, first: instances.len, keyed_origin: keyed_origin });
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
    let n = nodes[id];
    if depth > 256 { error_node(store("Loading fallback nesting limit exceeded"), n); }
    if n.kind == TEXT { return; }
    if n.kind != ELEMENT || !allowed_tag(n.text) { error_node(store("Loading fallback currently requires static intrinsic HTML without components or expressions"), n); }
    var p = n.attrs.head;
    while p >= 0 { let attr = nodes[edges[p].value]; if nodes[attr.a].kind != STRING { error_node(store("Loading fallback attributes currently require string literals; reactive values and handlers are not supported"), attr); } p = edges[p].next; }
    p = n.list.head; while p >= 0 { static_fallback(edges[p].value, depth + 1); p = edges[p].next; }
}
fn fallback_expansion_node(n: const Node&) {
    if fallback_component_depth > 0 {
        fallback_expansion_nodes++;
        if fallback_expansion_nodes > 4096 { error_node(store("Loading fallback component expansion exceeds 4096 nodes"), n); }
    }
}
fn fallback_expansion_bytes(n: const Node&) {
    if fallback_component_depth > 0 {
        fallback_expansion_literal_bytes += n.text.len;
        if n.kind == ELEMENT {
            fallback_expansion_literal_bytes += 2;
            var p = n.attrs.head;
            while p >= 0 {
                let attr = nodes[edges[p].value];
                fallback_expansion_literal_bytes += attr.text.len + nodes[attr.a].text.len + 4;
                p = edges[p].next;
            }
        }
        if fallback_expansion_literal_bytes > 262144 { error_node(store("Loading fallback component expansion exceeds 256 KiB of literal markup"), n); }
    }
}
recursive fn fallback_projection_scan(id: i64, name: Text, visits: i64&, all_interpolations: bool, depth: i64 = 0) -> i64 {
    if depth > 256 { error_node(store("Loading fallback Children nesting limit exceeded"), nodes[id]); }
    visits++;
    if visits > 4096 { error_node(store("Loading fallback Children analysis exceeds 4096 nodes"), nodes[id]); }
    let n = nodes[id]; var total: i64 = 0;
    if n.kind == INTERPOLATION && (all_interpolations || (nodes[n.a].kind == NAME && same(nodes[n.a].text, name))) { total++; }
    if all_interpolations && n.kind == ATTR && n.a >= 0 && nodes[n.a].kind == NAME { total++; }
    var p = n.list.head; while p >= 0 { total += fallback_projection_scan(edges[p].value, name, visits, all_interpolations, depth + 1); p = edges[p].next; }
    p = n.attrs.head; while p >= 0 { total += fallback_projection_scan(edges[p].value, name, visits, all_interpolations, depth + 1); p = edges[p].next; }
    if n.kind == ATTR && n.a >= 0 { total += fallback_projection_scan(n.a, name, visits, all_interpolations, depth + 1); }
    return total;
}
fn fallback_children_uses(id: i64, name: Text) -> i64 { var visits: i64 = 0; return fallback_projection_scan(id, name, visits, false); }
fn fallback_caller_reference_count(id: i64) -> i64 { var visits: i64 = 0; return fallback_projection_scan(id, Text {}, visits, true); }
fn fallback_literal_integer(id: i64, source_node: const Node&) -> Text {
    let n = nodes[id];
    if n.kind == NUM {
        let value, ok = parse_int(view(n.text)); if !ok || value < 0 { error_node(store("Loading fallback integer prop exceeds the i64 range"), source_node); }
        return number(value);
    }
    if n.kind == UNARY && eq(n.text, "-") && nodes[n.a].kind == NUM {
        let signed_text = cat(store("-"), nodes[n.a].text);
        let value, ok = parse_int(view(signed_text)); if !ok { error_node(store("Loading fallback integer prop exceeds the i64 range"), source_node); }
        if value == 0 { return number(0); }
        return number(value);
    }
    error_node(store("Loading fallback props require literal i64, bool or string values"), source_node); return Text {};
}
fn fallback_literal_value(id: i64, env: const Env&, source_node: const Node&) -> Value {
    let n = nodes[id];
    if n.kind == NAME {
        let found = lookup(env, n.text);
        if found < 0 || env.entries[found].kind != PROP { error_node(store("Loading fallback props may only use literal values or declared parent props"), source_node); }
        let value = env.entries[found].value;
        if value.root < 0 { error_node(store("Loading fallback prop cannot capture an outer runtime value"), source_node); }
        return value;
    }
    if n.kind != NUM && n.kind != UNARY && n.kind != BOOL && n.kind != STRING { error_node(store("Loading fallback props require literal i64, bool or string values"), source_node); }
    if n.kind == UNARY && (!eq(n.text, "-") || nodes[n.a].kind != NUM) { error_node(store("Loading fallback props require literal i64, bool or string values"), source_node); }
    if n.kind == STRING && n.text.len > 256 { error_node(store("Loading fallback string props are limited to 256 UTF-8 bytes"), source_node); }
    var canonical = n.text;
    if n.kind == NUM || n.kind == UNARY { canonical = fallback_literal_integer(id, source_node); }
    return Value { typ: if n.kind == NUM || n.kind == UNARY { INT_TYPE } else if n.kind == BOOL { BOOL_TYPE } else { STRING_TYPE }, code: canonical, root: id, literal_bytes: canonical.len };
}
fn fallback_literal_text(value: const Value&, source_node: const Node&) -> Text {
    if value.root < 0 || value.root >= nodes.len { error_node(store("Loading fallback prop has no literal source"), source_node); }
    let n = nodes[value.root];
    if n.kind == BOOL { return store(if n.a == 1 { "true" } else { "false" }); }
    if n.kind == NUM || n.kind == UNARY { return value.code; }
    if n.kind == STRING { return n.text; }
    error_node(store("Loading fallback props require literal i64, bool or string values"), source_node); return Text {};
}
// Expand only pure declaration-free components with literal props used by a normal
// async-view Loading fallback.  This deliberately clones the source tree
// instead of rewriting it: the same component may still be lowered normally
// elsewhere in the page.  Component expansion starts the bounded budget;
// intrinsic-only fallbacks retain the historical depth-only contract above.
recursive fn expand_static_fallback(id: i64, env: const Env&, markup_depth: i64 = 0) -> i64 {
    let n = nodes[id];
    if markup_depth > 256 { error_node(store("Loading fallback nesting limit exceeded"), n); }
    if n.kind == ELEMENT && (eq(n.text, "Show") || eq(n.text, "For") || eq(n.text, "Loading") || eq(n.text, "Errored") || eq(n.text, "Reveal") || eq(n.text, "Title") || eq(n.text, "Meta")) {
        error_node(store("Loading fallback components may contain only static intrinsic markup"), n);
    }
    if n.kind == INTERPOLATION {
        if nodes[n.a].kind == NAME {
            let child_found = lookup(env, nodes[n.a].text);
            if child_found >= 0 && env.entries[child_found].value.typ == CHILDREN_TYPE {
                let child_root = env.entries[child_found].value.root;
                if child_root < 0 || child_root >= nodes.len { error_node(store("Loading fallback Children projection is invalid"), n); }
                var empty_env = Env {};
                return expand_static_fallback(child_root, empty_env, markup_depth + 1);
            }
        }
        if fallback_component_depth == 0 { error_node(store("Loading fallback currently requires static intrinsic HTML or pure components"), n); }
        if nodes[n.a].kind != NAME { error_node(store("Loading fallback interpolation must reference a declared literal prop"), n); }
        let expression_node = nodes[n.a]; let anchor = if expression_node.pos >= 0 { expression_node } else { n }; let value = fallback_literal_value(n.a, env, anchor);
        var copy = n; copy.kind = TEXT; copy.text = fallback_literal_text(value, anchor); copy.a = -1; copy.b = -1; copy.c = -1; copy.list = List {}; copy.attrs = List {};
        fallback_expansion_node(copy); fallback_expansion_bytes(copy); return node(copy);
    }
    if n.kind == ELEMENT && component_index(n.text) >= 0 {
        let index = component_index(n.text); let definition = components[index];
        if definition.declarations.count != 0 || definition.callbacks.count != 0 || definition.context.count != 0 { error_node(store("Loading fallback components must be pure static components with no declarations, callbacks or context"), nodes[definition.tree]); }
        var child_env = Env {};
        if definition.props.count > child_env.entries.len || n.attrs.count > child_env.entries.len { error_node(store("Loading fallback literal prop limit exceeded"), n); }
        var duplicate_check = n.attrs.head;
        while duplicate_check >= 0 { let first_attr = edges[duplicate_check].value; var later = edges[duplicate_check].next; while later >= 0 { let later_attr = edges[later].value; if same(nodes[first_attr].text, nodes[later_attr].text) { error_node(cat(store("duplicate Loading fallback prop "), nodes[later_attr].text), n); } later = edges[later].next; } duplicate_check = edges[duplicate_check].next; }
        var has_children_decl = false; var declaration_scan = definition.props.head;
        while declaration_scan >= 0 { if nodes[edges[declaration_scan].value].a == CHILDREN_TYPE { has_children_decl = true; } declaration_scan = edges[declaration_scan].next; }
        if n.list.count > 0 && !has_children_decl { error_node(store("Loading fallback nested markup requires a Children parameter named children"), n); }
        var prop_cursor = definition.props.head;
        while prop_cursor >= 0 {
            let prop = nodes[edges[prop_cursor].value]; var supplied = -1; var attr_cursor = n.attrs.head;
            if prop.a == CHILDREN_TYPE && !eq(prop.text, "children") { error_node(store("Loading fallback Children parameters must be named children"), n); }
            if prop.a != CHILDREN_TYPE && prop.b >= 0 { error_node(store("Loading fallback props do not support default values"), n); }
            if prop.a != CHILDREN_TYPE && prop.a != INT_TYPE && prop.a != BOOL_TYPE && prop.a != STRING_TYPE { error_node(store("Loading fallback props support only i64, bool, string or Children declarations"), n); }
            while attr_cursor >= 0 { let attr = nodes[edges[attr_cursor].value]; if same(attr.text, prop.text) { supplied = edges[attr_cursor].value; break; } attr_cursor = edges[attr_cursor].next; }
            if prop.a == CHILDREN_TYPE {
                if prop.b >= 0 { let default_node = nodes[prop.b]; if default_node.kind != FRAGMENT || default_node.list.count != 0 { error_node(store("Loading fallback Children defaults must be an empty fragment <></>"), n); } }
                if supplied >= 0 && n.list.count > 0 { error_node(store("Loading fallback Children content supplied both as nested markup and a prop"), n); }
                var child_root = -1;
                if supplied >= 0 {
                    let supplied_node = nodes[nodes[supplied].a];
                    if supplied_node.kind != ELEMENT && supplied_node.kind != FRAGMENT { error_node(store("Loading fallback Children props require static GSX markup"), supplied_node); }
                    if supplied_node.kind == FRAGMENT { child_root = nodes[supplied].a; }
                    else { var supplied_list = List {}; append(supplied_list, nodes[supplied].a); child_root = node(Node { kind: FRAGMENT, text: store("Fragment"), list: supplied_list, pos: supplied_node.pos }); }
                } else if n.list.count > 0 {
                    child_root = node(Node { kind: FRAGMENT, text: store("Fragment"), list: n.list, pos: n.pos });
                } else if prop.b >= 0 {
                    child_root = prop.b;
                } else { error_node(store("Loading fallback component requires nested Children content or a markup-valued Children prop"), n); }
                if fallback_caller_reference_count(child_root) > 0 {
                    if env.count == 0 { error_node(store("Loading fallback Children content must be static markup; caller runtime captures are not supported"), n); }
                    // Resolve in the pure caller's literal environment before
                    // introducing callee props. The projected tree then needs
                    // no closure or runtime slot and cannot capture a same-name
                    // prop in the receiving component.
                    child_root = expand_static_fallback(child_root, env, markup_depth + 1);
                }
                let children_uses = fallback_children_uses(definition.tree, prop.text);
                if children_uses > 1 || ((supplied >= 0 || n.list.count > 0 || prop.b < 0) && children_uses != 1) { error_node(store("Loading fallback Children must be placed exactly once"), n); }
                bind(child_env, Binding { name: prop.text, kind: PROP, value: Value { typ: CHILDREN_TYPE, root: child_root } });
                prop_cursor = edges[prop_cursor].next; continue;
            }
            if supplied < 0 { error_node(cat(store("Loading fallback component is missing literal prop "), prop.text), n); }
            let attr = nodes[supplied]; let value_node = nodes[attr.a]; let anchor = if value_node.pos >= 0 { value_node } else { n }; let value = fallback_literal_value(attr.a, env, anchor); if value.typ != prop.a { error_node(cat(store("Loading fallback prop type does not match "), prop.text), anchor); }
            bind(child_env, Binding { name: prop.text, kind: PROP, value: value }); prop_cursor = edges[prop_cursor].next;
        }
        var extra = n.attrs.head;
        while extra >= 0 { let attr = nodes[edges[extra].value]; if lookup(child_env, attr.text) < 0 { error_node(cat(store("unknown Loading fallback prop "), attr.text), n); } extra = edges[extra].next; }
        if fallback_component_depth >= 32 { error_node(store("Loading fallback component nesting limit exceeded"), n); }
        for i in fallback_component_depth { if same(fallback_component_stack[i], definition.name) { error_node(store("recursive Loading fallback component expansion"), n); } }
        fallback_component_stack[fallback_component_depth] = definition.name; fallback_component_depth++;
        let expanded = expand_static_fallback(definition.tree, child_env, markup_depth + 1);
        fallback_component_depth--;
        return expanded;
    }
    if n.kind == TEXT { fallback_expansion_node(n); fallback_expansion_bytes(n); return id; }
    if n.kind != FRAGMENT && (n.kind != ELEMENT || !allowed_tag(n.text)) { error_node(store("Loading fallback currently requires static intrinsic HTML or pure components"), n); }
    var copy = n; copy.list = List {}; copy.attrs = List {}; var children_changed = false; var attrs_changed = false;
    var attr_cursor = if n.kind == ELEMENT { n.attrs.head } else { -1 };
    while attr_cursor >= 0 {
        let attr_id = edges[attr_cursor].value; let attr = nodes[attr_id]; let value_node = nodes[attr.a]; var replacement = attr_id;
        if value_node.kind != STRING {
            if fallback_component_depth == 0 { error_node(store("Loading fallback attributes currently require string literals; reactive values and handlers are not supported"), n); }
            let anchor = if value_node.pos >= 0 { value_node } else { n }; let value = fallback_literal_value(attr.a, env, anchor);
            if value.typ != STRING_TYPE { error_node(store("Loading fallback attributes require string literals or string props"), anchor); }
            var literal = value_node; literal.kind = STRING; literal.text = fallback_literal_text(value, anchor); literal.a = -1; literal.b = -1; literal.c = -1; replacement = node(literal);
            var copied_attr = attr; copied_attr.a = replacement; replacement = node(copied_attr);
        }
        if replacement != attr_id && !attrs_changed { attrs_changed = true; var prior_attr = n.attrs.head; while prior_attr != attr_cursor { append(copy.attrs, edges[prior_attr].value); prior_attr = edges[prior_attr].next; } }
        if attrs_changed { append(copy.attrs, replacement); } attr_cursor = edges[attr_cursor].next;
    }
    if !attrs_changed { copy.attrs = n.attrs; }
    var p = n.list.head;
    while p >= 0 {
        let original = edges[p].value; let expanded = expand_static_fallback(original, env, markup_depth + 1);
        if expanded != original && !children_changed {
            children_changed = true; var prior = n.list.head;
            while prior != p { append(copy.list, edges[prior].value); prior = edges[prior].next; }
        }
        if children_changed { append(copy.list, expanded); }
        p = edges[p].next;
    }
    if !children_changed { copy.list = n.list; }
    fallback_expansion_node(n); if children_changed || attrs_changed { fallback_expansion_bytes(copy); } else { fallback_expansion_bytes(n); }
    return if children_changed || attrs_changed { node(copy) } else { id };
}
recursive fn stream_fallback(id: i64, out: u8[>..]&, depth: i64 = 0) {
    let n = nodes[id];
    if depth > 256 { error_node(store("stream Loading fallback nesting limit exceeded"), n); }
    if n.kind == TEXT { out.append(view(html_escape(n.text))); return; }
    out.append("<"); out.append(view(n.text));
    var a = n.attrs.head;
    while a >= 0 { let attr = nodes[edges[a].value]; out.append(" "); out.append(view(attr.text)); out.append("=\""); out.append(view(html_escape(nodes[attr.a].text, true))); out.append("\""); a = edges[a].next; }
    out.append(">"); var p = n.list.head; while p >= 0 { stream_fallback(edges[p].value, out, depth + 1); p = edges[p].next; }
    out.append("</"); out.append(view(n.text)); out.append(">");
}
recursive fn lower_errored(n: Node, env: const Env&, instance: i64, component_depth: i64, markup_depth: i64) {
    if keyed_groups.len > 0 { error_node(store("For and Errored cannot share a page in this bounded profile"), n); }
    if !async_view_mode { error_node(store("Errored currently requires the async-view profile"), n); }
    if error_boundaries.len >= 8 { error_node(store("async-view supports at most eight static Errored boundaries"), n); }
    if n.attrs.count != 1 || n.list.count != 1 { error_node(store("Errored requires fallback={Failure} and exactly one component child or direct Loading/Reveal boundary"), n); }
    let attr = nodes[edges[n.attrs.head].value]; let fallback = nodes[attr.a];
    if !eq(attr.text, "fallback") || fallback.kind != NAME { error_node(store("Errored fallback must name a typed Failure(error: FailureInfo, reset: fn()) component"), attr); }
    let fallback_component = component_index(fallback.text);
    if fallback_component < 0 { component_name_hint(); error_node(store("unknown Errored fallback component"), fallback); }
    let fallback_def = components[fallback_component];
    if fallback_def.props.count != 2 || fallback_def.declarations.count != 0 || fallback_def.callbacks.count != 0 {
        error_node(store("Errored fallback must have exactly FailureInfo and fn() parameters with no declarations, callbacks or async work"), fallback);
    }
    let fp = fallback_def.props.head;
    let first_prop = nodes[edges[fp].value]; let second_prop = nodes[edges[edges[fp].next].value];
    let wrong_failure = first_prop.a != FAILURE_INFO_TYPE;
    let wrong_reset = second_prop.a != RESET_TYPE;
    if wrong_failure || wrong_reset || !eq(second_prop.text, "reset") {
        var origin = if wrong_failure { first_prop } else { second_prop };
        if (wrong_failure || wrong_reset) && origin.type_name_pos >= 0 { origin.pos = origin.type_name_pos; }
        error_node(store("Errored fallback parameters must be (error: FailureInfo, reset: fn())"), origin);
    }
    let child = edges[n.list.head].value; if nodes[child].kind != ELEMENT || (component_index(nodes[child].text) < 0 && !eq(nodes[child].text, "Show") && !eq(nodes[child].text, "Loading") && !eq(nodes[child].text, "Reveal") && !eq(nodes[child].text, "Errored")) { error_node(store("Errored requires one normal component child or Show/Loading/Reveal/Errored"), nodes[child]); }
    let parent_error = current_error; let parent_fallback = current_error_fallback; let boundary = error_boundaries.len; error_boundaries.push(ErrorBoundary { parent: parent_error, first: instances.len, branch: current_branch, loading: current_loading, origin: n });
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
        if n.attrs.count > 1 || n.list.count < 1 || n.list.count > 8 { error_node(store("stream Reveal requires one to eight direct Loading children"), n); }
        var order: i32 = REVEAL_SEQUENTIAL; var seen = false; var a = n.attrs.head;
        while a >= 0 {
            let attr = nodes[edges[a].value]; let value = nodes[attr.a];
            if !eq(attr.text, "order") || value.kind != STRING || seen {
                error_node(store("stream Reveal accepts one static order prop"), attr);
            }
            seen = true;
            if eq(value.text, "sequential") { order = REVEAL_SEQUENTIAL; }
            else if eq(value.text, "together") { order = REVEAL_TOGETHER; }
            else if eq(value.text, "natural") { order = REVEAL_NATURAL; }
            else { error_node(store("stream Reveal order must be sequential, together or natural"), value); }
            a = edges[a].next;
        }
        let group = stream_reveal_next; stream_reveal_next++; var slot: i32 = 0; let old_group = stream_reveal_group; let old_order = stream_reveal_order; let old_slot = stream_reveal_slot; let old_count = stream_reveal_count;
        stream_reveal_group = group; stream_reveal_order = order; stream_reveal_count = n.list.count as i32; var p = n.list.head;
        while p >= 0 { let child = edges[p].value; if nodes[child].kind != ELEMENT || !eq(nodes[child].text, "Loading") { error_node(store("stream Reveal requires direct Loading children"), nodes[child]); } stream_reveal_slot = slot; lower_element(child, env, instance, component_depth, markup_depth + 1); slot++; p = edges[p].next; }
        stream_reveal_group = old_group; stream_reveal_order = old_order; stream_reveal_slot = old_slot; stream_reveal_count = old_count; return;
    }
    if !async_view_mode { error_node(store("Reveal currently requires the async-view profile"), n); }
    if current_owner >= 0 || keyed_groups.len > 0 { error_node(store("Reveal does not support keyed children in the first slice"), n); }
    if reveal_groups.len >= 8 { error_node(store("async-view supports at most eight Reveal groups"), n); }
    if n.list.count < 1 || n.list.count > 8 { error_node(store("Reveal requires one to eight direct Loading or Reveal children"), n); }
    var group = RevealGroup { parent: current_reveal, origin: n }; var p = n.attrs.head; var order_seen = false; var collapsed_seen = false;
    while p >= 0 {
        let attr = nodes[edges[p].value]; let value = nodes[attr.a];
        if eq(attr.text, "order") {
            if order_seen || value.kind != STRING { error_node(store("Reveal order must be a static sequential, together or natural string"), if value.pos >= 0 { value } else { attr }); }
            order_seen = true;
            if eq(value.text, "sequential") { group.order = REVEAL_SEQUENTIAL; }
            else if eq(value.text, "together") { group.order = REVEAL_TOGETHER; }
            else if eq(value.text, "natural") { group.order = REVEAL_NATURAL; }
            else { error_node(store("Reveal order must be sequential, together or natural"), value); }
        } else if eq(attr.text, "collapsed") {
            if collapsed_seen || value.kind != BOOL { error_node(store("Reveal collapsed must be a static boolean"), if value.pos >= 0 { value } else { attr }); }
            collapsed_seen = true; group.collapsed = value.a != 0;
        } else { error_node(store("Reveal accepts only order and collapsed"), attr); }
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
        if nodes[child].kind != ELEMENT { error_node(store("Reveal requires direct Loading or Reveal children"), nodes[child]); }
        if eq(nodes[child].text, "Loading") {
            let slot = reveal_groups[index].count;
            reveal_groups[index].members[slot] = loading_boundaries.len; reveal_groups[index].count++;
            lower_loading(nodes[child], env, instance, component_depth, markup_depth + 1);
        } else if eq(nodes[child].text, "Show") {
            // A direct Show is a fixed Reveal slot.  It gets the same
            // retained Loading boundary as a normal slot; enabled/readiness
            // masking keeps an inactive child settled and empty.
            let slot = reveal_groups[index].count;
            let boundary = loading_boundaries.len;
            reveal_groups[index].members[slot] = boundary; reveal_groups[index].count++;
            loading_boundaries.push(LoadingBoundary { first: instances.len, branch: current_branch, parent: current_loading, fallback: Text {}, errored: current_error });
            let start = html_mark(); let prior_loading = current_loading; current_loading = boundary;
            lower_element(child, env, instance, component_depth, markup_depth + 1);
            current_loading = prior_loading; loading_boundaries[boundary].end = instances.len;
            loading_boundaries[boundary].html = html_capture(start);
            if (loading_dependencies(boundary) & async_influence & ~loading_fields(boundary)) != 0 { error_node(store("Reveal Show requires async values owned by its child"), nodes[child]); }
        } else if eq(nodes[child].text, "Reveal") {
            lower_reveal(nodes[child], env, instance, component_depth, markup_depth + 1);
        } else { error_node(store("Reveal requires direct Loading, Show or Reveal children; arbitrary component discovery is not supported"), nodes[child]); }
        p = edges[p].next;
    }
    current_reveal = group.parent;
}
recursive fn lower_loading(n: Node, env: const Env&, instance: i64, component_depth: i64, markup_depth: i64) {
    if stream_output_mode {
        if n.attrs.count != 1 || n.list.count != 1 { error_node(store("stream Loading requires fallback={<p>Loading...</p>} and exactly one component child"), n); }
        let attr = nodes[edges[n.attrs.head].value]; if !eq(attr.text, "fallback") { error_node(store("stream Loading accepts only fallback={static HTML}"), attr); }
        static_fallback(attr.a);
        var marker: i64 = -1;
        {
            var fallback_bytes: u8[>..] = []; stream_fallback(attr.a, fallback_bytes); let fallback = store(fallback_bytes);
            if fallback.len > 128 { error_node(store("stream Loading fallback must fit 128 UTF-8 bytes"), nodes[attr.a]); }
            marker = stream_add(StreamNode { kind: STREAM_OPEN, tag: store("Loading"), fallback: fallback, instance: instance, pos: n.pos, reveal_group: stream_reveal_group, reveal_order: stream_reveal_order, reveal_slot: stream_reveal_slot, reveal_count: stream_reveal_count });
        }
        let child = edges[n.list.head].value;
        if nodes[child].kind != ELEMENT || component_index(nodes[child].text) < 0 { error_node(store("stream Loading requires one component child"), nodes[child]); }
        let previous = stream_parent; stream_enter(marker); lower_element(child, env, instance, component_depth, markup_depth + 1); stream_leave(previous);
        // Initial boundary release is driven by compiler-known async fields.
        // Nested Loading scopes have no independent stream lifetime yet.
        for node, i in stream_nodes { if i != marker && stream_descendant(i, marker) && eq(node.tag, "Loading") { error_node(store("nested Loading boundaries are not supported in stream-output"), n); } }
        stream_nodes[marker].deps = stream_boundary_deps(marker);
        stream_add(StreamNode { kind: STREAM_CLOSE, tag: store("Loading"), instance: instance, pos: n.pos }); return;
    }
    if !async_view_mode { error_node(store("Loading currently requires the async-view profile"), n); }
    if current_owner >= 0 { error_node(store("Loading inside keyed rows is not supported in the first Loading slice"), n); }
    if loading_boundaries.len >= 16 { error_node(store("async-view supports at most sixteen Loading boundaries"), n); }
    if n.attrs.count != 1 || n.list.count != 1 { error_node(store("Loading requires fallback={<p>Loading...</p>} and exactly one component child or direct Loading/Reveal/Errored boundary; on/reset props are not supported yet"), n); }
    let attr = nodes[edges[n.attrs.head].value]; if !eq(attr.text, "fallback") { error_node(store("Loading currently accepts only fallback={static HTML}"), attr); }
    fallback_component_depth = 0; fallback_expansion_nodes = 0; fallback_expansion_literal_bytes = 0;
    let fallback_props = Env {};
    let fallback_root = expand_static_fallback(attr.a, fallback_props);
    let child = edges[n.list.head].value;
    if nodes[child].kind != ELEMENT || (component_index(nodes[child].text) < 0 && !eq(nodes[child].text, "Show") && !eq(nodes[child].text, "Loading") && !eq(nodes[child].text, "Reveal") && !eq(nodes[child].text, "Errored")) { error_node(store("Loading requires one component child or a direct Show/Loading/Reveal/Errored boundary"), nodes[child]); }
    let fallback_start = html_mark(); lower_element(fallback_root, env, instance, component_depth, markup_depth + 1);
    let fallback = html_capture(fallback_start);
    let boundary = loading_boundaries.len;
    loading_boundaries.push(LoadingBoundary { first: instances.len, branch: current_branch, parent: current_loading, fallback: fallback, errored: current_error, origin: n });
    let start = html_mark(); current_loading = boundary;
    let enclosing_reveal = current_reveal; current_reveal = -1;
    lower_element(child, env, instance, component_depth, markup_depth + 1);
    current_reveal = enclosing_reveal;
    current_loading = loading_boundaries[boundary].parent; loading_boundaries[boundary].end = instances.len;
    loading_boundaries[boundary].html = html_capture(start);
    if (loading_dependencies(boundary) & async_influence & ~loading_fields(boundary)) != 0 { error_node(store("Loading currently requires async values owned by its child; move the async signal into that component"), nodes[child]); }
    // Reserve range IDs after Show discovery has completed; no DOM policy lives in JS.
    html_flush();
    format(html_code, "    loading_range(out,s,", boundary, ");\n");
}
