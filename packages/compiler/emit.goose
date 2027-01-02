namespace gs;
import std;
import json;
import common;
import lower;
import head;
import keyed_emit;
import conditional_emit;
import loading_emit;
import errored_emit;
import lifecycle_emit;

// All resumable clients use the same framed state boundary.  The host only
// copies bytes into the bounded destination; Goose owns framing, verification,
// cardinality, and model-validity checks before the image becomes live.
fn emit_frame_restore(out: u8[>..]&, model_name: Text) {
    format(out,
        "extern fn host_copy_frame_v1(destination:u8[:]) -> i64;\n",
        "fn restore_state_frame(image:", view(model_name), "::State[1]&) -> bool {\n",
        "    var state_frame:u8[>..]=[];\n",
        "    state_frame.resize(bytes_of(image).len + 10, 0);\n",
        "    let size=host_copy_frame_v1(state_frame);\n",
        "    if size<=0 || size>state_frame.len { return false; }\n",
        "    let loaded,ok=from_bytes<", view(model_name), "::State[>..]>(state_frame[..size]);\n",
        "    if !ok || loaded.len!=1 || !", view(model_name), "::valid(loaded[0]) { return false; }\n",
        "    image[0]=loaded[0]; return true;\n",
        "}\n");
}

recursive fn emit_effect_record_compare(out: u8[>..]&, typ: i32, left: Text, right: Text, depth: i64 = 0) {
    if depth > 4 { fail("nested effect record comparison exceeds the declared record depth"); }
    let record = records[typ - RECORD_BASE]; var field = record.fields.head; var needs_separator = false;
    while field >= 0 {
        let member = nodes[edges[field].value];
        if needs_separator { out.append(" && "); }
        needs_separator = true;
        let left_member = cat(store(view(left)), store("."), member.text); let right_member = cat(store(view(right)), store("."), member.text);
        if member.a >= RECORD_BASE && member.a < LIST_BASE {
            emit_effect_record_compare(out, member.a as i32, left_member, right_member, depth + 1);
        } else if member.a == STRING_TYPE {
            format(out, "av::same(", view(left_member), ",", view(right_member), ")");
        } else {
            format(out, view(left_member), "==", view(right_member));
        }
        field = edges[field].next;
    }
}

recursive fn emit_record_leaf_compare(out: u8[>..]&, root: i64, typ: i32, source_code: Text, pending_code: Text, path: Text, field_bit: u64) {
    if typ < RECORD_BASE || typ >= LIST_BASE { return; }
    var member = records[typ - RECORD_BASE].fields.head;
    while member >= 0 {
        let node = nodes[edges[member].value];
        let next_path = if path.len > 0 { cat(path, store("."), node.text) } else { node.text };
        let next_source = cat(source_code, store("."), node.text);
        let next_pending = cat(pending_code, store("."), node.text);
        if node.a >= RECORD_BASE && node.a < LIST_BASE { emit_record_leaf_compare(out, root, node.a as i32, next_source, next_pending, next_path, field_bit); }
        else {
            let token = record_path_lookup(root, next_path);
            if token != 0 {
                if node.a == STRING_TYPE { format(out, "    if (q.mask & ", field_bit, ") != 0 && !av::same(", view(next_source), ", ", view(next_pending), ") { q.leaf_dirty |= ", token, "; }\n"); }
                else { format(out, "    if (q.mask & ", field_bit, ") != 0 && ", view(next_source), " != ", view(next_pending), " { q.leaf_dirty |= ", token, "; }\n"); }
            }
        }
        member = edges[member].next;
    }
}

fn emit_leaf_dirty_condition(out: u8[>..]&, deps: u64, leaf_sources: u64, leaf_deps: u64, unfiltered_deps: u64) {
    // Opaque values may carry dependencies without leaf metadata.
    let unclassified = deps & (~(unfiltered_deps | leaf_sources));
    format(out, "(((dirty & ", (unfiltered_deps | unclassified), ") != 0) || ((dirty & ", leaf_sources, ") != 0 && (leaf_dirty & ", leaf_deps, ") != 0))");
}

fn emit_imported_foreign_name(typ: i32) -> Text {
    for imported in imported_records { if imported.typ == typ { return imported.foreign; } }
    return Text {};
}
recursive fn emit_nested_imported_argument_prepare(out: u8[>..]&, typ: i32, source: Text, prefix: Text) {
    let record = records[typ - RECORD_BASE]; var field = record.fields.head; var index: i64 = 0;
    while field >= 0 {
        let member = nodes[edges[field].value]; let child = cat(source, store("."), member.text); let name = cat(prefix, store("f"), number(index), store("_"));
        if member.a >= RECORD_BASE && member.a < LIST_BASE { emit_nested_imported_argument_prepare(out, member.a as i32, child, cat(name, store("_"))); }
        else if member.a == STRING_TYPE {
            let cap = imported_record_text_cap(typ, index);
            format(out, "var ", view(name), ":u8[..", cap, "] = []; let ", view(name), "_bytes=av::view(", view(child), "); assert(", view(name), "_bytes.len <= ", cap, "); ", view(name), ".append(", view(name), "_bytes); ");
        }
        index++; field = edges[field].next;
    }
}
recursive fn append_imported_argument_value(out: u8[>..]&, typ: i32, source: Text, prefix: Text) {
    let foreign = emit_imported_foreign_name(typ); if foreign.len == 0 { fail("nested imported record has no foreign nominal type"); } let record = records[typ - RECORD_BASE]; format(out, view(foreign), " {");
    var field = record.fields.head; var index: i64 = 0; var first = true;
    while field >= 0 {
        let member = nodes[edges[field].value]; let child = cat(source, store("."), member.text); let name = cat(prefix, store("f"), number(index), store("_"));
        if !first { out.append(","); } first = false; format(out, " ", view(member.text), ": ");
        if member.a >= RECORD_BASE && member.a < LIST_BASE { append_imported_argument_value(out, member.a as i32, child, cat(name, store("_"))); }
        else if member.a == STRING_TYPE { out.append(view(name)); }
        else if member.a == BOOL_TYPE { format(out, "if ", view(child), " != 0 { true } else { false }"); }
        else { out.append(view(child)); }
        index++; field = edges[field].next;
    }
    out.append(" }");
}
recursive fn emit_imported_result_prepare(out: u8[>..]&, typ: i32, source: Text, prefix: Text) {
    let record = records[typ - RECORD_BASE]; var field = record.fields.head; var index: i64 = 0;
    while field >= 0 {
        let member = nodes[edges[field].value]; let child = cat(source, store("."), member.text); let name = cat(prefix, store("f"), number(index), store("_"));
        if member.a >= RECORD_BASE && member.a < LIST_BASE { emit_imported_result_prepare(out, member.a as i32, child, cat(name, store("_"))); }
        else if member.a == STRING_TYPE {
            let cap = imported_record_text_cap(typ, index);
            format(out, "assert(", view(child), ".len <= ", cap, "); let ", view(name), "=av::text(", view(child), "[..", view(child), ".len]); ");
        }
        index++; field = edges[field].next;
    }
}
recursive fn append_imported_result_value(out: u8[>..]&, typ: i32, source: Text, prefix: Text) {
    format(out, view(type_name(typ)), " {");
    let record = records[typ - RECORD_BASE]; var field = record.fields.head; var index: i64 = 0; var first = true;
    while field >= 0 {
        let member = nodes[edges[field].value]; let child = cat(source, store("."), member.text); let name = cat(prefix, store("f"), number(index), store("_"));
        if !first { out.append(","); } first = false; format(out, " ", view(member.text), ": ");
        if member.a >= RECORD_BASE && member.a < LIST_BASE { append_imported_result_value(out, member.a as i32, child, cat(name, store("_"))); }
        else if member.a == STRING_TYPE { out.append(view(name)); }
        else if member.a == BOOL_TYPE { format(out, "if ", view(child), " { 1 } else { 0 }"); }
        else { out.append(view(child)); }
        index++; field = edges[field].next;
    }
    out.append(" }");
}

fn selected_guard_prefix(projection: const SelectedProjection&, queued: bool) -> Text {
    if projection.guard_field < 0 { return Text {}; }
    var out: u8[>..] = [];
    if queued {
        format(out, "(if (q.mask & ", (1 as u64) << projection.guard_field, ") != 0 { q.p", projection.guard_field, " } else { s.v", projection.guard_field, " })");
    } else { format(out, "s.v", projection.guard_field); }
    format(out, " == ", if projection.guard_when { 1 } else { 0 }, " && ");
    return store(out);
}

fn emit_model(module_name: Text, schema: Text) -> u8[>..] {
    var out: u8[>..] = [];
    if selected_projections.len > 0 {
        for hook in lifecycle_hooks {
            for projection in selected_projections {
                let guarded = ((1 as u64) << projection.source) | ((1 as u64) << projection.index);
                if (hook.writes & guarded) != 0 { error_node(store("lifecycle writes cannot mutate a selected-record source or index"), hook.origin); }
                if projection.guard_field >= 0 && (hook.writes & ((1 as u64) << projection.guard_field)) != 0 {
                    error_node(store("lifecycle writes cannot mutate a selected-record branch condition"), hook.origin);
                }
            }
        }
    }
    format(out, "// Generated by packages/compiler/gsxc.goose. Do not edit.\nnamespace ", view(module_name), ";\nimport std;\n");
    for imported, imported_index in imported_modules {
        if async_browser_emit && async_server_module_start >= 0 && imported_index >= async_server_module_start { continue; }
        var needed = !imported.native_only || resource_acquisitions.len > 0;
        for selected in resource_acquisitions {
            let contract = resource_contracts[selected];
            if same(imported.alias, contract.issuer.module) || same(imported.alias, contract.inspect.module) || same(imported.alias, contract.consume.module) || same(imported.alias, contract.cleanup.module) { needed = true; }
        }
        if needed { format(out, "import ", view(imported.alias), " from \"", view(module_import_path(imported.path)), "\";\n"); }
    }
    if !async_view_mode { format(out, "namespace av=", view(module_name), ";\n"); }
    if effects_mode { format(out, "import ", view(effects_support_namespace), ";\n"); }
    if (has_owned_text() || text_inputs()) && !async_view_mode {
        var runtime_path: u8[>..] = []; if !env("GANDR_REPO_ROOT", runtime_path) { fail("owned text requires the framework root"); } runtime_path.append("/packages/runtime/tasks/owned_text.goose"); var runtime: u8[>..] = []; if !read_file(runtime_path, runtime) { fail("cannot read canonical owned text runtime"); }
        var text_path:    u8[>..] = []; env("GANDR_REPO_ROOT", text_path); text_path.append("/packages/runtime/tasks/third_party/goose_text/text.goose");
        var upstream:     u8[>..] = []; if !read_file(text_path, upstream) { fail("cannot read pinned goose-text runtime"); }
        let prefix = "// SPDX-License-Identifier: Apache-2.0\nnamespace text;\nimport std;\n";
        if !starts_with(upstream, prefix) { fail("invalid pinned goose-text header"); }
        format(out, "// UTF-8 functions: goose-text (Apache-2.0); see third_party/dependencies.json.\nnamespace gandr_utf8=", view(module_name), ";\n"); out.append(upstream[prefix.len..]);
        let marker = "const TEXT_BYTES"; let start = find(runtime, marker); if start < 0 { fail("invalid owned text runtime"); } out.append(runtime[start..]);
    }
    if error_boundaries.len > 0 { out.append("import async_tasks.failure_scopes; namespace failures=failure_scopes;\n"); }
    if sync_owned_view_mode {
        format(out, "import async_tasks from ", view(quoted(async_compiler::runtime_path)), ";\nimport async_tasks.owned_text;\nnamespace av=owned_text;\n");
    }
    if async_view_mode && !sync_owned_view_mode { format(out, "import async_tasks.async_values;\nnamespace av=async_values;\nimport ", view(async_program_namespace), ";\nnamespace gsx_async_functions=", view(async_program_namespace), ";\n"); }
    if async_view_mode { format(out, "const READY:u64=", ((1 as u64) << fields.len) - 1, ";\n"); }
    if async_view_mode { out.append(if instances.len > 1 { "fn static_event_generation() -> i64 { return 1; }\n" } else { "fn static_event_generation() -> i64 { return 0; }\n" }); }
    out.append(if resource_acquisitions.len > 0 { "const CLIENT_SUPPORTED: bool = false;\n" } else { "const CLIENT_SUPPORTED: bool = true;\n" });
    format(out, "const SCHEMA: u64 = 0x", view(schema), ";\n");
    emit_record_types(out);
    for f, imported_index in imported_functions {
        if async_browser_emit && async_server_function_start >= 0 && imported_index >= async_server_function_start { continue; }
        var uses_adapter = f.result >= RECORD_BASE && f.result < LIST_BASE;
        for i in f.arity { if imported_parameter_type(f, i) >= RECORD_BASE && imported_parameter_type(f, i) < LIST_BASE { uses_adapter = true; } }
        if uses_adapter {
            format(out, "fn ", view(f.adapter), "(");
            for i in f.arity {
                if i > 0 { out.append(", "); }
                format(out, "p", i, ": ");
                if imported_parameter_type(f, i) >= RECORD_BASE && imported_parameter_type(f, i) < LIST_BASE { format(out, view(type_name(imported_parameter_type(f, i)))); }
                else if imported_parameter_type(f, i) >= ENUM_BASE { format(out, view(type_name(imported_parameter_type(f, i)))); }
                else if imported_parameter_type(f, i) == BOOL_TYPE { out.append("bool"); }
                else if imported_parameter_type(f, i) == STRING_TYPE { out.append("const u8[:]"); }
                else { out.append("i64"); }
            }
            format(out, ") -> ");
            if f.result >= RECORD_BASE && f.result < LIST_BASE { format(out, view(type_name(f.result))); }
            else if f.result >= ENUM_BASE { format(out, view(type_name(f.result))); }
            else if f.result == BOOL_TYPE { out.append("bool"); }
            else if f.result == STRING_TYPE { out.append("u8[>..]"); }
            else { out.append("i64"); }
            out.append(" { ");
            // Imported record arguments are copied into the adapter's nominal
            // Goose struct before the call expression is emitted. Keep the
            // bounded arrays transient: the GSX record owns an av::Text, while
            // the imported ABI owns a bounded live-length u8[..N] value.
            for i in f.arity {
                if imported_parameter_type(f, i) >= RECORD_BASE && imported_parameter_type(f, i) < LIST_BASE {
                    if imported_record_has_nested(imported_parameter_type(f, i)) { emit_nested_imported_argument_prepare(out, imported_parameter_type(f, i), cat(store("p"), number(i)), cat(store("__gs_arg_"), number(i), store("_"))); }
                    if !imported_record_has_nested(imported_parameter_type(f, i)) { let input_record = records[imported_parameter_type(f, i) - RECORD_BASE]; var prep_field = input_record.fields.head; var prep_index: i64 = 0;
                        while prep_field >= 0 {
                            let prep_member = nodes[edges[prep_field].value];
                            if prep_member.a == STRING_TYPE {
                                let cap = imported_record_text_cap(imported_parameter_type(f, i), prep_index);
                                format(out, "var __gs_arg_", i, "_", view(prep_member.text), ":u8[..", cap, "] = []; let __gs_arg_", i, "_", view(prep_member.text), "_bytes = av::view(p", i, ".", view(prep_member.text), "); assert(__gs_arg_", i, "_", view(prep_member.text), "_bytes.len <= ", cap, "); __gs_arg_", i, "_", view(prep_member.text), ".append(__gs_arg_", i, "_", view(prep_member.text), "_bytes); ");
                            }
                            prep_index++; prep_field = edges[prep_field].next;
                        } }
                }
            }
            if f.result >= RECORD_BASE && f.result < LIST_BASE { format(out, "let foreign: ", view(f.foreign_result), " = "); }
            else if f.result >= ENUM_BASE { format(out, "let foreign: ", view(type_name(f.result)), " = "); }
            else if f.result == BOOL_TYPE { out.append("let foreign: bool = "); }
            else if f.result == STRING_TYPE { out.append("let foreign: u8[>..] = "); }
            else { out.append("let foreign: i64 = "); }
            format(out, view(f.module), "::", view(f.name), "(");
            for i in f.arity {
                if i > 0 { out.append(", "); }
                if imported_parameter_type(f, i) >= RECORD_BASE && imported_parameter_type(f, i) < LIST_BASE {
                    if imported_record_has_nested(imported_parameter_type(f, i)) {
                        var arg_value: u8[>..] = []; append_imported_argument_value(arg_value, imported_parameter_type(f, i), cat(store("p"), number(i)), cat(store("__gs_arg_"), number(i), store("_"))); out.append(arg_value);
                        continue;
                    }
                    var foreign_type = Text {};
                    for imported in imported_records { if imported.typ == imported_parameter_type(f, i) { foreign_type = imported.foreign; } }
                    format(out, view(foreign_type), " {");
                    let input_record = records[imported_parameter_type(f, i) - RECORD_BASE]; var field = input_record.fields.head; var first = true;
                    while field >= 0 {
                        let member = nodes[edges[field].value]; if !first { out.append(","); } first = false;
                        format(out, " ", view(member.text), ": ");
                        if member.a == BOOL_TYPE { format(out, "if p", i, ".", view(member.text), " != 0 { true } else { false }"); }
                        else if member.a == STRING_TYPE { format(out, "__gs_arg_", i, "_", view(member.text)); }
                        else { format(out, "p", i, ".", view(member.text)); }
                        field = edges[field].next;
                    }
                    out.append(" }");
                } else { format(out, "p", i); }
            }
            out.append(");");
            if f.result >= RECORD_BASE && f.result < LIST_BASE {
                // Copy bounded foreign text into the owned runtime object before
                // the helper's return frame can be reused. The source array's
                // actual length is authoritative; no terminator or tail bytes
                // participate in the conversion. av::text performs the existing
                // UTF-8 and owned-tail validation exactly once.
                if imported_record_has_nested(f.result) {
                    emit_imported_result_prepare(out, f.result, store("foreign"), store("__gs_result_"));
                    out.append(" return "); append_imported_result_value(out, f.result, store("foreign"), store("__gs_result_"));
                } else {
                    var text_index: i64 = 0;
                    let result_record_for_text = records[f.result - RECORD_BASE]; var text_field = result_record_for_text.fields.head;
                    while text_field >= 0 { let text_member = nodes[edges[text_field].value]; if text_member.a == STRING_TYPE { let cap = imported_record_text_cap(f.result, text_index); format(out, " assert(foreign.", view(text_member.text), ".len <= ", cap, "); let __gs_text_", text_index, " = av::text(foreign.", view(text_member.text), "[..foreign.", view(text_member.text), ".len]); "); } text_index++; text_field = edges[text_field].next; }
                    out.append(" return "); format(out, view(type_name(f.result)), " {");
                    let result_record = records[f.result - RECORD_BASE]; var field = result_record.fields.head; var result_index: i64 = 0;
                    while field >= 0 { let member = nodes[edges[field].value]; format(out, " ", view(member.text), ": "); if member.a == BOOL_TYPE { format(out, "if foreign.", view(member.text), " { 1 } else { 0 }"); } else if member.a == STRING_TYPE { format(out, "__gs_text_", result_index); } else { format(out, "foreign.", view(member.text)); } out.append(","); result_index++; field = edges[field].next; }
                    out.append(" }");
                }
            } else { out.append(" return foreign;"); }
            out.append(" }\n");
        }
    }
    if resource_acquisitions.len > 0 {
        out.append("struct ResourceScope {\n");
        for selected, i in resource_acquisitions {
            format(out, "    handle_", i, ": i64 = 0, consumed_", i, ": bool = false,\n");
        }
        out.append("}\n");
    }
    out.append("struct State {\n");
    format(out,
        "    magic: u32 = 0x47535831, version: u32 = 1, schema: u64 = SCHEMA, active: i64 = 1,\n");
    if async_view_mode { out.append("    ready:u64=0,\n"); }
    conditional_compiler::state_fields(out);
    loading_compiler::state_fields(out);
    errored_compiler::state_fields(out);
    if conditional_branches.len > 0 { out.append("    // State.version stays at 1; conditional ABI is distinguished by SCHEMA and manifest format 6.\n"); }
    for f, i in fields { format(out, "    v", i, ": ", view(storage_type(f.value.typ)), " = ", view(zero_value(f.value.typ)), ",\n"); }
    for group, g in keyed_groups { format(out, "    g", g, ": KeyedMeta = KeyedMeta {},\n"); }
    if keyed_groups.len > 0 || selected_projections.len > 0 { out.append("    list_error: i64 = 0,\n"); }
    out.append("}\n");
    out.append("struct InitialResult { state: State, ok: bool = true }\n");
    if resource_acquisitions.len > 0 {
        // Generated consume wrappers are the only place where a resource is
        // marked transferred.  This keeps the marker tied to the actual
        // adapter operation and avoids treating an arbitrary read as a close.
        for selected, r in resource_acquisitions {
            let resource = resource_contracts[selected];
            for value, v in fields {
                if value.value.resource_contract == selected && value.value.resource_op == 1 {
                    let consume = cat(resource.consume.module, store("::"), resource.consume.name);
                    if eq(resource.consume.result, "bool") {
                        format(out, "fn resource_consume_", v, "(scope: ResourceScope&) -> ", view(storage_type(value.value.typ)), " { let value = ", view(consume), "(scope.handle_", r, "); scope.consumed_", r, " = true; return if value { 1 } else { 0 }; }\n");
                    } else {
                        format(out, "fn resource_consume_", v, "(scope: ResourceScope&) -> ", view(storage_type(value.value.typ)), " { let value = ", view(consume), "(scope.handle_", r, "); scope.consumed_", r, " = true; return value; }\n");
                    }
                }
            }
        }
    }
    out.append("struct Writes {\n    mask: u64 = 0,\n    leaf_dirty: u64 = 0,\n");
    if lifecycle_hooks.len > 0 { out.append("    // Lifecycle registrations are transient and are never part of State images.\n    lifecycle_count: i32 = 0, lifecycle_ids:i32[16]=[0;16], lifecycle_kinds:i32[16]=[0;16], lifecycle_generations:i64[16]=[0;16],\n"); }
    if async_view_mode { out.append("    refresh_mask: u64 = 0,\n"); }
    if multi_errors() { format(out, "    reset_error:i64[", error_boundaries.len, "]=[0;", error_boundaries.len, "],\n"); } else if error_boundaries.len > 0 { out.append("    reset_error:i64=0,\n"); }
    if async_view_mode && instances.len > 1 { out.append("    enabled:u64=READY,\n"); }
    for f, i in fields { if f.kind == SIGNAL { format(out, "    p", i, ": ", view(storage_type(f.value.typ)), " = ", view(zero_value(f.value.typ)), ",\n"); } }
    out.append("}\n");
    // Lowered callback/flush paths are produced before all memo declarations
    // have been visited. Keep per-signal admission helpers available in every
    // model; unguarded fields are deliberate no-ops.
    for f, i in fields {
        if f.kind == SIGNAL {
            var source_checks: u8[>..] = []; var index_checks: u8[>..] = [];
            if f.value.typ >= RECORD_BASE && f.value.typ < ENUM_BASE { format(source_checks, " if !valid_draft_", i, "(next) { return false; }"); }
            for projection, p in selected_projections {
                if projection.source == i { format(source_checks, " if !selected_bounds_source_", p, "(s,q,next) { return false; }"); }
                if projection.index == i { format(index_checks, " if !selected_bounds_index_", p, "(s,q,next) { return false; }"); }
                if projection.guard_field == i { format(index_checks, " if !selected_bounds_guard_", p, "(s,q,next) { return false; }"); }
            }
            format(out, "fn selected_bounds_source_field_", i, "(s: const State&, q: const Writes&, next: const ", view(storage_type(f.value.typ)), "&) -> bool {", source_checks, " return true; }\n");
            format(out, "fn selected_bounds_index_field_", i, "(s: const State&, q: const Writes&, next: i64) -> bool {", index_checks, " return true; }\n");
        }
    }
    if selected_projections.len > 0 {
        out.append("fn selected_bounds_state(s: const State&) -> bool {\n");
        for projection in selected_projections {
            format(out, "    if ", view(selected_guard_prefix(projection, false)), "(s.v", projection.index, " < 0 || s.v", projection.index, " >= s.v", projection.source, ".len) { return false; }\n");
        }
        out.append("    return true;\n}\nfn selected_bounds_candidate(s: const State&, q: const Writes&) -> bool {\n");
        for projection, p in selected_projections {
            format(out, "    let __sel_len_", p, " = if (q.mask & ", (1 as u64) << projection.source, ") != 0 { q.p", projection.source, ".len } else { s.v", projection.source, ".len };\n");
            format(out, "    let __sel_index_", p, " = if (q.mask & ", (1 as u64) << projection.index, ") != 0 { q.p", projection.index, " } else { s.v", projection.index, " };\n");
            format(out, "    if ", view(selected_guard_prefix(projection, true)), "(__sel_index_", p, " < 0 || __sel_index_", p, " >= __sel_len_", p, ") { return false; }\n");
        }
        out.append("    return true;\n}\n");
        for projection, p in selected_projections {
            let active = view(selected_guard_prefix(projection, true));
            let index = str("let index = if (q.mask & ", (1 as u64) << projection.index, ") != 0 { q.p", projection.index, " } else { s.v", projection.index, " }; ");
            let length = str("let len = if (q.mask & ", (1 as u64) << projection.source, ") != 0 { q.p", projection.source, ".len } else { s.v", projection.source, ".len }; ");
            format(out, "fn selected_bounds_source_", p, "(s: const State&, q: const Writes&, next: const ", view(storage_type(fields[projection.source].value.typ)), "&) -> bool { ",
                index, "return !(", active, "(index < 0 || index >= next.len)); }\n");
            format(out, "fn selected_bounds_index_", p, "(s: const State&, q: const Writes&, next: i64) -> bool { ",
                length, "return !(", active, "(next < 0 || next >= len)); }\n");
            if projection.guard_field >= 0 {
                format(out, "fn selected_bounds_guard_", p, "(s: const State&, q: const Writes&, next: i64) -> bool { ",
                    "if next != ", if projection.guard_when { 1 } else { 0 }, " { return true; } ",
                    index, length, "return index >= 0 && index < len; }\n");
            }
        }
    }
    out.append(if selected_projections.len > 0 || keyed_groups.len > 0 { "fn selected_bounds_reject(s:State&) { s.list_error=1; }\n" } else { "fn selected_bounds_reject(s:State&) {}\n" });
    if lifecycle_hooks.len > 0 {
        out.append("fn register_lifecycle(q: Writes&, id:i32, kind:i32, generation:i64) -> bool { if q.lifecycle_count < 0 || q.lifecycle_count >= 16 { return false; } q.lifecycle_ids[q.lifecycle_count]=id; q.lifecycle_kinds[q.lifecycle_count]=kind; q.lifecycle_generations[q.lifecycle_count]=generation; q.lifecycle_count+=1; return true; }\nfn run_lifecycle_hook(id:i32,s:const State&,q:Writes&) -> u64 {\n");
        for hook, h in lifecycle_hooks { format(out, "    if id == ", h, " {\n", view(hook.body), "        return q.mask;\n    }\n"); }
        out.append("    return 0;\n}\n");
        out.append("fn setup_lifecycle(q:Writes&,generation:i64) -> bool { if q.lifecycle_count < 0 || q.lifecycle_count > 16 || generation < 0 { return false; }\n");
        for hook, h in lifecycle_hooks { if hook.initial { format(out, "    if q.lifecycle_count >= 16 { return false; } q.lifecycle_ids[q.lifecycle_count]=", h, "; q.lifecycle_kinds[q.lifecycle_count]=", if hook.kind == ON_FLUSH { 1 } else { 2 }, "; q.lifecycle_generations[q.lifecycle_count]=generation; q.lifecycle_count+=1;\n"); } }
        out.append("    return true; }\nfn lifecycle_required(event:i32) -> i32 {\n");
        for event, i in events { if event.lifecycle_count > 0 { format(out, "    if event == ", i, " { return ", event.lifecycle_count, "; }\n"); } }
        out.append("    return 0;\n}\nfn lifecycle_hook_writes(id:i32) -> u64 {\n");
        for hook, h in lifecycle_hooks { format(out, "    if id == ", h, " { return ", hook.writes, "; }\n"); }
        out.append("    return 0;\n}\n");
    }
    if resource_acquisitions.len > 0 { out.append("fn initial_scope(scope: ResourceScope&) -> State {\n    var s = State {};\n"); }
    else { out.append("fn initial() -> State {\n    var s = State {};\n"); }
    conditional_compiler::initial(out);
    for f, i in fields {
        if f.owner < 0 && f.kind != ASYNC_SIGNAL && (conditional_branches.len == 0 || instances[f.instance].branch < 0) {
            if resource_acquisitions.len > 0 {
                for selected, r in resource_acquisitions {
                    if resource_acquisition_fields[r] == i { let resource = resource_contracts[selected]; format(out, "    scope.handle_", r, " = ", view(resource.issuer.module), "::", view(resource.issuer.name), "();\n"); }
                }
            }
            let value = stored(f.value);
            if async_view_mode { format(out, "    if (s.ready & ", f.value.deps, ")==", f.value.deps, " { s.v", i, "=", view(value), "; s.ready|=", (1 as u64) << i, "; }\n"); }
            else {
                var emitted_resource_consume = false;
                if resource_acquisitions.len > 0 {
                    for selected, r in resource_acquisitions {
                        if f.value.resource_contract == selected && f.value.resource_op == 1 { format(out, "    s.v", i, " = resource_consume_", i, "(scope);\n"); emitted_resource_consume = true; }
                        if f.value.resource_contract == selected && f.value.resource_op == 3 {
                            let resource = resource_contracts[selected]; let inspect = cat(resource.inspect.module, store("::"), resource.inspect.name);
                            if eq(resource.inspect.result, "bool") { format(out, "    s.v", i, " = if ", view(inspect), "(scope.handle_", r, ") { 1 } else { 0 };\n"); }
                            else { format(out, "    s.v", i, " = ", view(inspect), "(scope.handle_", r, ");\n"); }
                            emitted_resource_consume = true;
                        }
                        if f.value.resource_contract == selected && f.value.resource_op == 2 { fail("resource cleanup must not appear in a State initializer"); }
                    }
                }
                if !emitted_resource_consume { format(out, "    s.v", i, " = ", view(value), ";\n"); }
            }
        }
    }
    if resource_acquisitions.len > 0 {
        for selected, r in resource_acquisitions {
            if resource_acquisition_fields[r] >= fields.len { let resource = resource_contracts[selected]; format(out, "    scope.handle_", r, " = ", view(resource.issuer.module), "::", view(resource.issuer.name), "();\n"); }
        }
    }
    conditional_compiler::initialize(out);
    loading_compiler::initialize(out);
    for group, g in keyed_groups { format(out, "    reconcile_group", g, "(s);\n"); }
    if resource_acquisitions.len > 0 {
        out.append("    return s;\n}\nfn initial() -> State { var scope = ResourceScope {}; var state = initial_scope(scope); assert(cleanup_resources(scope)); return state; }\nfn try_initial() -> InitialResult { var scope = ResourceScope {}; var state = initial_scope(scope); let ok = cleanup_resources(scope); return InitialResult { state: state, ok: ok }; }\nfn valid(s: const State&) -> bool {\n    return s.magic == 0x47535831 && s.version == 1 && s.schema == SCHEMA && s.active == 1");
    } else {
        out.append(if loading_boundaries.len > 0 || error_boundaries.len > 0 { "    return s;\n}\nfn well_formed(s: const State&) -> bool {\n    return s.magic == 0x47535831 && s.version == 1 && s.schema == SCHEMA && s.active == 1" } else { "    return s;\n}\nfn valid(s: const State&) -> bool {\n    return s.magic == 0x47535831 && s.version == 1 && s.schema == SCHEMA && s.active == 1" });
    }
    for f, i in fields { if f.value.typ == BOOL_TYPE { format(out, " && (s.v", i, " == 0 || s.v", i, " == 1)"); } }
    if async_view_mode && conditional_branches.len == 0 { out.append(if loading_boundaries.len > 0 || error_boundaries.len > 0 { " && (s.ready & ~READY)==0" } else { " && s.ready==READY" }); }
    conditional_compiler::validation(out);
    loading_compiler::validation(out);
    errored_compiler::validation(out);
    for f, i in fields {
        if f.value.typ == OWNED_TEXT_TYPE || (async_view_mode && f.value.typ == STRING_TYPE) { format(out, " && av::valid(s.v", i, ")"); }
        if f.value.typ >= RECORD_BASE && f.value.typ < ENUM_BASE { format(out, " && valid_", view(type_name(f.value.typ)), "(s.v", i, ")"); }
        if f.value.typ >= ENUM_BASE { var enum_expr: u8[>..] = []; format(enum_expr, "s.v", i); format(out, " && ", view(imported_enum_valid(f.value.typ, store(enum_expr)))); }
    }
    for group, g in keyed_groups { format(out, " && valid_group", g, "(s)"); }
    if selected_projections.len > 0 { out.append(" && selected_bounds_state(s)"); }
    out.append(";\n}\n");
    if resource_acquisitions.len == 0 { out.append("fn try_initial() -> InitialResult { return InitialResult { state: initial(), ok: true }; }\n"); }
    if ref_slots.len > 0 { out.append("fn ref_focus(slot:i32)->bool { return false; }\n"); }
    out.append("var preview_invalid:bool=false;\nfn stage_projected<Flush>(s: State&, q: Writes&, event: i32, latest: const State&, generation: i64 = 0, checked: i32 = -1, input:const u8[:]=[], text_input:bool=false) -> u64 {\n    if s.active == 0 || checked < -1 || checked > 1 { return 0; }\n    preview_invalid=false;\n    var published: u64 = 0;\n");
    for event, i in events {
        format(out, "    if event == ", i, " {\n");
        if event.lifecycle_count > 0 { out.append("        if q.lifecycle_count < 0 || q.lifecycle_count + lifecycle_required(event) > 16 { return 0; }\n"); }
        if event.payload == 2 || event.payload == 3 { out.append("        if !text_input || checked!=-1 || input.len>256 || !av::utf8(input) { return 0; } let __gs_event_text=av::text(input);\n"); }
        else if event.payload == 1 { out.append("        if checked < 0 || text_input { return 0; }\n"); }
        else { out.append("        if checked >= 0 || text_input { return 0; }\n"); }
        if event.owner >= 0 { format(out, "        if !(", view(owner_active(event.owner)), ") || generation != s.g", event.owner / 8, ".generation[", event.owner % 8, "] { return 0; }\n"); }
        out.append("        let before_event = q;\n");
        if keyed_groups.len > 0 || selected_projections.len > 0 { out.append("        s.list_error = 0;\n"); }
        for preview_offset in event.preview_count {
            let preview_index = event.preview_start + preview_offset;
            format(out, "        if !preview_ready", preview_index, "(latest,q) { q=before_event; return published; }\n");
        }
        var cursor = event.instructions.head;
        while cursor >= 0 {
            let ins = instructions[edges[cursor].value];
            if ins.kind == SERVER_ACTION_INSTRUCTION {
                // The action owner consumes the parallel action_calls metadata;
                // model::stage must never evaluate a server write as a pure
                // signal assignment.
                cursor = edges[cursor].next; continue;
            }
            if ins.kind == LIFECYCLE_REGISTER { out.append("        "); out.append(view(ins.code)); cursor = edges[cursor].next; continue; }
            if ins.kind == FLUSH {
                out.append("        published |= Flush(s, q); if s.active==0 { return published; }\n");
                if event.owner >= 0 { format(out, "        if !(", view(owner_active(event.owner)), ") || generation != s.g", event.owner / 8, ".generation[", event.owner % 8, "] { return published; }\n"); }
                cursor = edges[cursor].next; continue;
            }
            if ins.kind == RETURN_FLUSH_INSTRUCTION {
                out.append(view(ins.code)); cursor = edges[cursor].next; continue;
            }
            if ins.kind == UPDATE {
                out.append(view(ins.code));
                cursor = edges[cursor].next; continue;
            }
            if ins.kind == CALLBACK_ACTION {
                out.append(view(ins.code));
                cursor = edges[cursor].next; continue;
            }
            if ins.kind == REF_FOCUS_INSTRUCTION {
                cursor = edges[cursor].next; continue;
            }
            if ins.kind == RESET_ACTION {
                if multi_errors() { format(out, "        q.reset_error[", ins.field, "]=error_epoch(s,", ins.field, "); published|=0x8000000000000000;\n"); } else { out.append("        q.reset_error=s.error_generation; published|=0x8000000000000000;\n"); }
                cursor = edges[cursor].next; continue;
            }
            if ins.kind == REFRESH_ACTION {
                format(out, "        q.refresh_mask |= ", (1 as u64) << ins.field, ";\n");
                cursor = edges[cursor].next; continue;
            }
            format(out, "        {\n            let next: ", view(storage_type(fields[ins.field].value.typ)), " = ", view(ins.code), ";\n");
            out.append("            if preview_invalid { q = before_event; preview_invalid=false; return published; }\n");
            if fields[ins.field].value.typ >= RECORD_BASE && fields[ins.field].value.typ < ENUM_BASE {
                format(out, "            if !valid_draft_", ins.field, "(next) { q = before_event; selected_bounds_reject(s); return published; }\n");
            }
            var projection_guard: u8[>..] = [];
            for projection, p in selected_projections {
                if projection.source == ins.field { format(projection_guard, "            if !selected_bounds_source_", p, "(s,q,next) { s.list_error=1; return published; }\n"); }
                if projection.index == ins.field { format(projection_guard, "            if !selected_bounds_index_", p, "(s,q,next) { s.list_error=1; return published; }\n"); }
                if projection.guard_field == ins.field { format(projection_guard, "            if !selected_bounds_guard_", p, "(s,q,next) { s.list_error=1; return published; }\n"); }
            }
            format(out,
                projection_guard,
                "            q.p", ins.field, " = next;\n",
                "            if next != s.v", ins.field, " { q.mask |= ", (1 as u64) << ins.field, "; }\n",
                "            else { q.mask &= ~(", (1 as u64) << ins.field, " as u64); }\n",
                "        }\n");
            cursor = edges[cursor].next;
        }
        out.append("        return published | q.mask;\n    }\n");
    }
    out.append("    return 0;\n}\nfn stage<Flush>(s: State&, q: Writes&, event: i32, generation: i64 = 0, checked: i32 = -1, input:const u8[:]=[], text_input:bool=false) -> u64 {\n    return stage_projected(s,q,event,s,generation,checked,input,text_input,Flush);\n}\nfn commit(s: State&, q: Writes&");
    if async_view_mode && instances.len > 1 { out.append(", enabled:u64=READY"); }
    out.append(") -> u64 {\n    if s.active == 0 { q.mask = 0; q.leaf_dirty = 0; return 0; }\n    q.leaf_dirty = 0;\n");
    for f, i in fields { if f.kind == SIGNAL && (f.value.typ == OWNED_TEXT_TYPE || (async_view_mode && f.value.typ == STRING_TYPE)) { format(out, "    if (q.mask & ", (1 as u64) << i, ")!=0 && !av::valid(q.p", i, ") { q.mask=0;return 0; }\n"); } }
    if selected_projections.len > 0 { out.append("    if !selected_bounds_candidate(s,q) { q.mask=0; s.list_error=1; return 0; }\n"); }
    out.append("    var dirty: u64 = 0;\n");
    for f, i in fields {
        if f.kind != SIGNAL { continue; }
        if f.value.typ >= RECORD_BASE && f.value.typ < LIST_BASE {
            format(out, "    if (q.mask & ", (1 as u64) << i, ") != 0 && s.v", i, " != q.p", i, " {\n");
            emit_record_leaf_compare(out, i, f.value.typ, cat(store("s.v"), number(i)), cat(store("q.p"), number(i)), Text {}, (1 as u64) << i);
            format(out, "        s.v", i, " = q.p", i, "; dirty |= ", (1 as u64) << i, "; }\n");
        } else {
            format(out, "    if (q.mask & ", (1 as u64) << i, ") != 0 && s.v", i, " != q.p", i, " { s.v", i, " = q.p", i, "; dirty |= ", (1 as u64) << i, "; }\n");
        }
    }
    out.append("    q.mask = 0; return settle(s, dirty");
    if !async_view_mode { out.append(", q.leaf_dirty"); }
    else if instances.len > 1 { out.append(", enabled & q.enabled"); }
    out.append(");\n}\nfn apply(s: State&, event: i32) -> u64 {\n    var q = Writes {};\n    let published = stage(s, q, event, commit);\n    return published | commit(s, q);\n}\n");
    out.append("fn project(s: const State&, q: const Writes&");
    if async_view_mode && instances.len > 1 { out.append(", enabled:u64=READY"); }
    out.append(") -> State {\n    var result = s; var pending = q; commit(result, pending");
    if async_view_mode && instances.len > 1 { out.append(", enabled"); }
    out.append("); return result;\n}\nfn settle(s: State&, var dirty: u64");
    if !async_view_mode { out.append(", leaf_dirty:u64=0xffffffffffffffff"); }
    else if instances.len > 1 { out.append(", enabled:u64=READY"); }
    out.append(") -> u64 {\n");
    for group, g in keyed_groups { format(out, "    if (dirty & ", group.source.deps, ") != 0 { dirty |= reconcile_group", g, "(s); }\n"); }
    for f, i in fields {
        if async_view_mode && f.kind == ASYNC_SIGNAL {
            if instances.len > 1 { format(out, "    if (enabled & ", (1 as u64) << i, ")!=0 {\n"); }
            format(out, "    if (dirty & ", view(active_async_dependencies(i)), ")!=0 { s.ready &= ~(", (1 as u64) << i, " as u64); dirty|=", (1 as u64) << i, "; }\n");
            if instances.len > 1 { out.append("    }\n"); } continue;
        }
        if f.kind != MEMO || f.value.deps == 0 { continue; }
        let code = stored(f.value);
        if async_view_mode {
            let bit = (1 as u64) << i;
            if instances.len > 1 { format(out, "    if (enabled & ", bit, ")!=0 {\n"); }
            format(out, "    if (s.ready & ", f.value.deps, ")!=", f.value.deps, " { s.ready &= ~(", bit, " as u64); dirty|=", bit, "; }\n",
                "    else if (dirty & ", f.value.deps, ")!=0 || (s.ready & ", bit, ")==0 { let next:", view(storage_type(f.value.typ)), "=", view(code), ";\n",
                "        if next!=s.v", i, " || (s.ready & ", bit, ")==0 { s.v", i, "=next; dirty|=", bit, "; } s.ready|=", bit, "; }\n");
            if instances.len > 1 { out.append("    }\n"); } continue;
        }
        let dependencies = if f.value.active_deps.len > 0 { f.value.active_deps } else { number(f.value.deps as i64) };
        format(out, "    if (", view(owner_active(f.owner)), ") && ");
        if f.owner < 0 && f.value.active_deps.len == 0 && f.value.leaf_complete && f.value.leaf_deps != 0 {
            emit_leaf_dirty_condition(out, f.value.deps, f.value.leaf_sources, f.value.leaf_deps, f.value.unfiltered_deps);
        } else {
            format(out, "(dirty & ", view(dependencies), ") != 0");
        }
        format(out, " {\n        let next: ", view(storage_type(f.value.typ)), " = ", view(code), ";\n",
            "        if next != s.v", i, " { s.v", i, " = next; dirty |= ", (1 as u64) << i, "; }\n    }\n");
    }
    out.append("    return dirty;\n}\nfn read(s: const State&, index: i32) -> i64 {\n");
    for f, i in fields { if f.value.typ == INT_TYPE || f.value.typ == BOOL_TYPE { format(out, "    if index == ", i, " { return s.v", i, "; }\n"); } }
    out.append("    return 0;\n}\n");
    out.append("fn preview_state(latest:const State&,q:const Writes&) -> State { var result=project(latest,q);\n");
    if async_view_mode {
        for field, i in fields {
            if field.kind == ASYNC_SIGNAL || (field.kind == MEMO && (field.value.deps & async_influence) != 0) {
                let bit = (1 as u64) << i;
                format(out, "    if (latest.ready & ", bit, ")!=0 { result.v", i, "=latest.v", i, "; result.ready|=", bit, "; }\n");
            }
        }
    }
    out.append("    return result; }\n");
    for value, i in previews {
        let typ = if value.typ == OWNED_TEXT_TYPE { store("av::Text") } else if value.typ == STRING_TYPE { store(if async_view_mode { "av::Text" } else { "const u8[:]" }) } else { type_name(value.typ) };
        if async_view_mode {
            let ready = value.deps & async_influence;
            format(out, "fn preview_ready", i, "(latest:const State&,q:const Writes&) -> bool { let tentative=preview_state(latest,q); return (tentative.ready & ", ready, ")==", ready, "; }\n",
                "fn preview", i, "(s: const State&, q: const Writes&, latest: const State&) -> ", view(typ), " {\n    let tentative = preview_state(latest, q); return preview_value", i, "(tentative, q);\n}\n",
                "fn preview_value", i, "(s: const State&, q: const Writes&) -> ", view(typ), " {\n    if (s.ready & ", ready, ")==", ready, " { return ", view(value.code), "; }\n    preview_invalid=true; return ", view(zero_value(value.typ)), ";\n}\n");
        } else {
            format(out, "fn preview_ready", i, "(latest:const State&,q:const Writes&) -> bool { return true; }\n",
                "fn preview", i, "(s: const State&, q: const Writes&, latest: const State&) -> ", view(typ), " {\n    let tentative = preview_state(latest, q); return preview_value", i, "(tentative, q);\n}\n",
                "fn preview_value", i, "(s: const State&, q: const Writes&) -> ", view(typ), " { return ", view(value.code), "; }\n");
        }
    }
    out.append("""
fn escaped(out: u8[>..]&, text: const u8[:]) {
    var start:i64=0; var i:i64=0;
    while i < text.len {
        let c=text[i];
        if c==0 || c==13 || c==38 || c==60 || c==62 || c==34 {
            if i>start { out.append(text[start..i]); }
            if c==0 { out.append("�"); }
            else if c==13 { out.append("&#13;"); }
            else if c==38 { out.append("&amp;"); }
            else if c==60 { out.append("&lt;"); }
            else if c==62 { out.append("&gt;"); }
            else { out.append("&quot;"); }
            i++; start=i;
        } else { i++; }
    }
    if start<text.len { out.append(text[start..]); }
}
fn html(out: u8[>..]&, s: const State&) {
    let include_nested = true;
""");
    if async_view_mode { out.append(if loading_boundaries.len > 0 || error_boundaries.len > 0 { "    assert(renderable(s));\n" } else { "    assert(valid(s));\n" }); }
    html_flush();
    out.push('\n'); out.append(html_code); out.append("}\n");
    conditional_compiler::model_helpers(out);
    loading_compiler::model_helpers(out);
    errored_compiler::model_helpers(out);
    emit_group_functions(out);
    if resource_acquisitions.len > 0 {
        out.append("fn cleanup_resources(scope: ResourceScope&) -> bool { var ok = true;\n");
        var reverse: i64 = resource_acquisitions.len - 1;
        while reverse >= 0 {
            let selected = resource_acquisitions[reverse]; let resource = resource_contracts[selected]; let i = reverse;
            let cleanup = cat(resource.cleanup.module, store("::"), resource.cleanup.name);
            format(out, "    if !scope.consumed_", i, " && !", view(cleanup), "(scope.handle_", i, ") { ok = false; }\n");
            reverse--;
        }
        out.append("    return ok; }\n");
        // Native/SSR owners use this generated scope wrapper.  The resource
        // lifetime ends after serialization, so cleanup is part of the actual
        // render path rather than a caller's ad-hoc direct hook invocation.
        out.append("fn render(out: u8[>..]&) -> bool { var scope = ResourceScope {}; var state = initial_scope(scope); html(out, state); return cleanup_resources(scope); }\n");
    }
    if keyed_groups.len > 0 {
        out.append("fn apply_scoped(s: State&, event: i32, generation: i64) -> u64 { var q = Writes {}; let published = stage(s, q, event, generation, commit); return published | commit(s, q); }\n");
        emit_keyed_model_api(out);
    }
    format(out, "fn head(out:u8[>..]&) { out.append(", view(quoted(head_markup())), "); }\n");
    lifecycle_compiler::model_runtime(out);
    emit_pending_projection(out);
    return out;
}
fn emit_client(module_name: Text) -> u8[>..] {
    var out: u8[>..] = [];
    if resource_acquisitions.len > 0 {
        // Typed resources are server-initialization scope only in this slice.
        // Emit a deliberate inert client artifact rather than importing a
        // native adapter into browser code.
        out.append("// Resource contracts are server-only in this profile.\nimport std;\nexport fn resume() -> bool { return false; }\nexport fn dispose() {}\nfn main() {}\n"); return out;
    }
    format(out, "// Generated component runtime bindings; application logic stays in Goose.\nimport std;\nimport ", view(module_name), ";\n");
    if ref_slots.len > 0 { out.append("import browser;\nimport browser_runtime;\nnamespace br=browser_runtime;\n"); }
    for imported, imported_index in imported_modules { if !(async_browser_emit && async_server_module_start >= 0 && imported_index >= async_server_module_start) && !imported.native_only { format(out, "import ", view(imported.alias), " from \"", view(module_import_path(imported.path)), "\";\n"); } }
    if effects_mode { format(out, "import ", view(effects_support_namespace), ";\n"); }
    format(out, "namespace av=", view(module_name), ";\n");
    if text_inputs() { out.append("extern fn host_input_text(destination:u8[:]) -> i64;\n"); }
    for b in bindings { if b.kind == 3 { out.append("extern fn host_text_property(id:i32,name:const u8[:],value:const u8[:]);\n"); break; } }
    format(out,
        "extern fn host_text(id: i32, text: const u8[:]);\nextern fn host_attribute(id: i32, name: const u8[:], value: const u8[:]);\nextern fn host_class(id: i32, name: const u8[:], value: bool);\nextern fn host_property(id: i32, name: const u8[:], value: bool);\nextern fn host_remove();\n",
        "extern fn host_schedule_flush();\n",
        "var image: ", view(module_name), "::State[1] = [", view(module_name), "::State {}];\nvar resumed = false;\n",
        "var pending_writes = ", view(module_name), "::Writes {};\n");
    emit_frame_restore(out, module_name);
    if text_inputs() { format(out, "export fn event_text(id:i32,generation:i64=0) -> u64 { if !resumed || image[0].active==0 || generation!=0 { return 0; } var bytes:u8[256]=[0;256];let size=host_input_text(bytes);if size<0 || size>256 { return 0; } let mask=", view(module_name), "::stage(image[0],pending_writes,id,0,-1,bytes[..size],true,flush_turn);if pending_writes.mask!=0 { host_schedule_flush(); }return mask; }\n"); }
    if ref_slots.len > 0 {
        out.append("var ref_scope: br::Scope = br::Scope {};\nvar ref_ready: bool = false;\nvar ref_status:i32 = br::FAILED;\nvar ref_handles: web::HTMLElement[16] = [web::HTMLElement {}; 16];\nfn activate_refs() -> bool {\n    let opened = br::scope(); if opened.status != br::OK { ref_status=opened.status; return false; } ref_scope = opened.value;\n    let app_root = web::appRoot(ref_scope); if app_root.status != br::OK { ref_status=app_root.status; br::dispose(ref_scope); return false; }\n");
        for slot, i in ref_slots {
            format(out, "    let ref_selector", i, ":u8[>..]=[]; ref_selector", i, ".append(\"[data-gs-ref=\\\"", i, "\\\"]\"); let ref_found", i, "=web::Element_call_querySelector(app_root.value,br::text(ref_selector", i, ")); if ref_found", i, ".status != br::OK || !ref_found", i, ".value.has { ref_status=ref_found", i, ".status; br::dispose(ref_scope); return false; } ref_handles[", i, "]=web::HTMLElement { handle: ref_found", i, ".value.value.handle };\n");
        }
        out.append("    ref_ready=true; ref_status=br::OK; return true;\n}\nfn ref_focus(slot:i32)->bool { if !ref_ready || slot<0 || slot>=16 { ref_status=br::FAILED; return false; } let result=web::HTMLElement_call_focus(ref_handles[slot]); ref_status=result.status; return result.status == br::OK; }\nexport fn ref_diagnostic()->i32 { return ref_status; }\n");
        var uses_blur = false;
        for instruction in instructions { if instruction.kind == REF_FOCUS_INSTRUCTION && eq(instruction.code, "blur") { uses_blur = true; } }
        if uses_blur { out.append("fn ref_blur(slot:i32)->bool { if !ref_ready || slot<0 || slot>=16 { ref_status=br::FAILED; return false; } let result=web::HTMLElement_call_blur(ref_handles[slot]); ref_status=result.status; return result.status == br::OK; }\n"); }
    }
    emit_keyed_client_storage(out);
    format(out, "export fn resume() -> bool {\n    if resumed || !restore_state_frame(image) { return false; }\n");
    if ref_slots.len > 0 { out.append("    if !activate_refs() { return false; }\n"); }
    emit_keyed_resume(out);
    format(out,
        "    resumed = true; run_effects(0); return true;\n}\nexport fn event(id: i32) -> u64 {\n    if !resumed || image[0].active == 0 { return 0; }\n",
        "    if id < 0 { return 0; }\n");
    if ref_slots.len > 0 {
        out.append("    ref_status=br::OK;\n");
        for event, i in events {
            var ref_cursor = event.instructions.head;
            while ref_cursor >= 0 {
                let ref_instruction = instructions[edges[ref_cursor].value];
                if ref_instruction.kind == REF_FOCUS_INSTRUCTION { format(out, "    if id == ", i, " && !ref_", if eq(ref_instruction.code, "blur") { "blur" } else { "focus" }, "(", ref_instruction.field, ") { return 0; }\n"); }
                ref_cursor = edges[ref_cursor].next;
            }
        }
    }
    for event, i in events { if event.payload == 1 { format(out, "    if id == ", i, " { return 0; }\n"); } }
    format(out,
        "    let staged = ", view(module_name), "::stage(image[0], pending_writes, id, flush_turn);\n",
        "    if pending_writes.mask != 0 { host_schedule_flush(); }\n    return staged;\n}\n",
        "export fn event_checked(id: i32, checked: i32) -> u64 {\n    if !resumed || image[0].active == 0 || checked < 0 || checked > 1 { return 0; }\n");
    for event, i in events { if event.payload == 0 { format(out, "    if id == ", i, " { return 0; }\n"); } }
    format(out,
        "    let staged = ", view(module_name), "::stage(image[0], pending_writes, id, 0, checked, flush_turn);\n",
        "    if pending_writes.mask != 0 { host_schedule_flush(); } return staged;\n}\n",
        "export fn flush() -> u64 { if !resumed || image[0].active == 0 { return 0; } return flush_turn(image[0], pending_writes); }\n",
        "export fn pending() -> u64 { return pending_writes.mask; }\n",
        "fn flush_turn(state: ", view(module_name), "::State&, writes: ", view(module_name), "::Writes&) -> u64 {\n",
        "    let dirty = ", view(module_name), "::commit(state, writes); let leaf_dirty = writes.leaf_dirty; writes.leaf_dirty = 0;\n    publish(dirty, leaf_dirty); return dirty;\n}\n",
    );
    emit_publication(out, module_name);
    format(out, "export fn read(index: i32) -> i64 { return ", view(module_name), "::read(image[0], index); }\n",
        "export fn read_latest(index: i32) -> i64 { let preview = ", view(module_name), "::project(image[0], pending_writes); return ", view(module_name), "::read(preview, index); }\n",
        "export fn snapshot_size() -> i64 { return to_bytes(image).len; }\n");
    if dev_state_mode {
        out.append("export fn dev_seed(index: i32, value: i64) -> bool { if !resumed || image[0].active == 0 { return false; }\n");
        for field, index in fields {
            if field.kind != SIGNAL || field.owner >= 0 { continue; }
            if field.value.typ == BOOL_TYPE { format(out, "    if index == ", index, " { if value != 0 && value != 1 { return false; } pending_writes.p", index, " = value; pending_writes.mask |= ", (1 as u64) << index, "; return true; }\n"); }
            else { format(out, "    if index == ", index, " { pending_writes.p", index, " = value; pending_writes.mask |= ", (1 as u64) << index, "; return true; }\n"); }
        }
        out.append("    return false; }\n");
    }
    if effects_mode {
        out.append("export fn dispose() { if resumed && image[0].active == 1 { dispose_effects(); image[0].active = 0; pending_writes.mask = 0; host_remove();"); if ref_slots.len > 0 { out.append(" if ref_ready { br::dispose(ref_scope); ref_ready=false; }"); } out.append(" } }\nfn main() {}\n");
    } else {
        out.append("export fn dispose() { if resumed && image[0].active == 1 { image[0].active = 0; pending_writes.mask = 0; host_remove();"); if ref_slots.len > 0 { out.append(" if ref_ready { br::dispose(ref_scope); ref_ready=false; }"); } out.append(" } }\nfn main() {}\n");
    }
    if keyed_groups.len > 0 {
        format(out, "export fn event_scoped(id: i32, generation: i64) -> u64 {\n    if !resumed || image[0].active == 0 { return 0; }\n");
        for event, i in events { if event.payload == 1 { format(out, "    if id == ", i, " { return 0; }\n"); } }
        format(out, "    let staged = ", view(module_name), "::stage(image[0], pending_writes, id, generation, flush_turn);\n    if pending_writes.mask != 0 { host_schedule_flush(); } return staged;\n}\n",
            "export fn event_checked_scoped(id: i32, generation: i64, checked: i32) -> u64 {\n    if !resumed || image[0].active == 0 || checked < 0 || checked > 1 { return 0; }\n");
        for event, i in events { if event.payload == 0 { format(out, "    if id == ", i, " { return 0; }\n"); } }
        format(out, "    let staged = ", view(module_name), "::stage(image[0], pending_writes, id, generation, checked, flush_turn);\n    if pending_writes.mask != 0 { host_schedule_flush(); } return staged;\n}\n",
            "export fn diagnostic() -> i64 { return image[0].list_error; }\n",
            "export fn group_len(group: i32) -> i64 { return ", view(module_name), "::group_len(image[0], group); }\n",
            "export fn group_slot(group: i32, index: i64) -> i64 { return ", view(module_name), "::group_slot(image[0], group, index); }\n",
            "export fn group_key(group: i32, index: i64) -> i64 { return ", view(module_name), "::group_key(image[0], group, index); }\n",
            "export fn group_generation(group: i32, slot: i64) -> i64 { return ", view(module_name), "::group_generation(image[0], group, slot); }\n");
    }
    if keyed_groups.len == 0 && selected_projections.len > 0 { out.append("export fn diagnostic() -> i64 { return image[0].list_error; }\n"); }
    lifecycle_compiler::extend_default_client(out, module_name);
    return out;
}
fn emit_publication(out: u8[>..]&, module_name: Text) {
    format(out, "fn publish(dirty: u64, leaf_dirty: u64 = 0) {\n    let s: const ", view(module_name), "::State& = image[0];\n    var text: u8[>..] = [];\n");
    conditional_compiler::client_publish(out);
    errored_compiler::client_publish(out);
    loading_compiler::client_publish(out);
    emit_keyed_publish(out, module_name);
    for binding, i in bindings {
        if binding.value.latest_field >= 0 || binding.value.pending_field >= 0 { continue; }
        if binding.value.deps == 0 { continue; }
        if async_view_mode && instances.len > 1 {
            if conditional_branches.len > 0 || loading_boundaries.len > 0 || error_boundaries.len > 0 { format(out, "    if owner::visible(state,", binding.instance, ") {\n"); }
            else { format(out, "    if owner::child(state,", binding.instance, ").slot>=0 {\n"); }
        }
        format(out, "    if (", view(owner_active(binding.owner)), ") && ");
        emit_leaf_dirty_condition(out, binding.value.deps, binding.value.leaf_sources, binding.value.leaf_deps, binding.value.unfiltered_deps);
        out.append(" {\n");
        if binding.kind == 4 { let name = quoted(binding.name); format(out, "        host_class(", binding.node, ", ", view(name), ", ", view(binding.value.code), ");\n"); }
        else {
            out.append("        text.clear();");
            if binding.value.typ == OWNED_TEXT_TYPE || (async_view_mode && binding.value.typ == STRING_TYPE) { format(out, " let value=", view(binding.value.code), "; av::display(text,value);\n"); }
            else { format(out, " format(text, ", view(binding.value.code), ");\n"); }
            if binding.kind == 0 { format(out, "        host_text(", i, ", text);\n"); }
            else if binding.kind == 3 { let name = quoted(binding.name); format(out, "        host_text_property(", binding.node, ", ", view(name), ", text);\n"); }
            else if binding.kind == 2 { let name = quoted(binding.name); format(out, "        host_property(", binding.node, ", ", view(name), ", ", view(binding.value.code), ");\n"); }
            else { let name = quoted(binding.name); format(out, "        host_attribute(", binding.node, ", ", view(name), ", text);\n"); }
        }
        out.append("    }\n");
        if async_view_mode && instances.len > 1 { out.append("    }\n"); }
    }
    out.append("    run_effects(dirty);\n}\n");
    for effect, i in effects {
        let record_trigger = effect.trigger.typ >= RECORD_BASE && effect.trigger.typ < LIST_BASE;
        if record_trigger {
            let effect_type = cat(module_name, store("::"), storage_type(effect.trigger.typ));
            let effect_zero = cat(module_name, store("::"), zero_value(effect.trigger.typ));
            format(out, "fn effect_record_same", i, "(a: const ", view(effect_type), "&, b: const ", view(effect_type), "&) -> bool { return ");
            emit_effect_record_compare(out, effect.trigger.typ, store("a"), store("b"));
            out.append("; }\n");
            format(out, "var effect_ready", i, " = false;\nvar effect_previous", i, ": ", view(effect_type), " = ", view(effect_zero), ";\n");
        } else if effect.trigger.typ == OWNED_TEXT_TYPE || (async_view_mode && effect.trigger.typ == STRING_TYPE) { format(out, "var effect_ready", i, " = false;\nvar effect_previous", i, ": av::Text = av::Text {};\n"); }
        else if effect.trigger.typ >= ENUM_BASE { format(out, "var effect_ready", i, " = false;\nvar effect_previous", i, ": ", view(storage_type(effect.trigger.typ)), " = ", view(zero_value(effect.trigger.typ)), ";\n"); }
        else { format(out, "var effect_ready", i, " = false;\nvar effect_previous", i, ": i64 = 0;\n"); }
        var cleanup_arg_base: i64 = effect.cleanup_arg_start;
        for cleanup in effect.cleanup_count {
            let cleanup_type = effect_cleanup_types[effect.cleanup_start + cleanup];
            format(out, "var effect_handle", i, "_", cleanup, ": ", if cleanup_type == BOOL_TYPE { "bool" } else { "i64" }, " = ", if cleanup_type == BOOL_TYPE { "false" } else { "0" }, ";\nvar effect_cleanup", i, "_", cleanup, ": bool = false;\n");
            let argument_count = effect_cleanup_arg_counts[effect.cleanup_start + cleanup];
            for argument in argument_count {
                let argument_type = effect_cleanup_arg_types[cleanup_arg_base + argument];
                format(out, "var effect_cleanup_arg", cleanup_arg_base + argument, ": ", if argument_type == BOOL_TYPE { "bool" } else if argument_type == OWNED_TEXT_TYPE { "av::Text" } else { "i64" }, " = ", if argument_type == BOOL_TYPE { "false" } else if argument_type == OWNED_TEXT_TYPE { "av::Text {}" } else { "0" }, ";\n");
            }
            cleanup_arg_base += argument_count;
        }
        if effect.owner >= 0 || (conditional_branches.len > 0 && instances[effect.instance].branch >= 0) { format(out, "var effect_generation", i, ": i64 = 0;\n"); }
    }
    for effect, i in effects { if effect.cleanup_count > 0 { format(out, "fn cleanup_effect", i, "() {\n"); for reverse in effect.cleanup_count { let j = effect.cleanup_count - 1 - reverse; let call = effect_cleanup_calls[effect.cleanup_start + j]; let args = effect_cleanup_args[effect.cleanup_start + j]; format(out, "    if effect_cleanup", i, "_", j, " { ", view(effects_support_namespace), "::", view(call), "(effect_handle", i, "_", j, if args.len > 0 { ", " } else { "" }, view(args), "); effect_cleanup", i, "_", j, " = false; }\n"); } out.append("}\n"); } }
    if effects_mode && sync_owned_view_mode {
        out.append("fn cleanup_effects(mask:u64) {\n");
        for effect, i in effects {
            format(out, "    if (mask & ", (1 as u64) << effect.instance, ")!=0 { ");
            if effect.cleanup_count > 0 { format(out, "cleanup_effect", i, "(); "); }
            format(out, "effect_ready", i, "=false; }\n");
        }
        out.append("}\n");
    }
    if effects_mode { out.append("fn dispose_effects() {\n"); for effect, i in effects { if effect.cleanup_count > 0 { format(out, "    cleanup_effect", i, "();\n"); } } out.append("}\n"); }
    format(out, "fn run_effects(dirty: u64) {\n    if !resumed || image[0].active == 0 { return; }\n    let s: const ", view(module_name), "::State& = image[0];\n");
    for effect, i in effects {
        let trigger = effect.trigger;
        let stored_trigger = stored(Value { code: store("effect_value"), typ: trigger.typ });
        if async_view_mode && instances.len > 1 {
            if conditional_branches.len > 0 || loading_boundaries.len > 0 || error_boundaries.len > 0 { format(out, "    if owner::visible(state,", effect.instance, ") {\n"); }
            else { format(out, "    if owner::child(state,", effect.instance, ").slot>=0 {\n"); }
        }
        if conditional_branches.len > 0 && instances[effect.instance].branch >= 0 {
            let branch = instances[effect.instance].branch;
            format(out, "    if effect_generation", i, "!=s.branch_generation[", branch, "] { ");
            if effect.cleanup_count > 0 { format(out, "cleanup_effect", i, "(); "); }
            format(out, "effect_ready", i, "=false; effect_generation", i, "=s.branch_generation[", branch, "]; }\n");
        }
        if effect.owner >= 0 {
            format(out, "    if ", view(owner_active(effect.owner)), " {\n        if effect_generation", i, " != s.g", effect.owner / 8, ".generation[", effect.owner % 8, "] { ");
            if effect.cleanup_count > 0 { format(out, "cleanup_effect", i, "(); "); }
            format(out, "effect_ready", i, " = false; effect_generation", i, " = s.g", effect.owner / 8, ".generation[", effect.owner % 8, "]; }\n");
        }
        let text_trigger = trigger.typ == OWNED_TEXT_TYPE || (async_view_mode && trigger.typ == STRING_TYPE);
        let record_trigger = trigger.typ >= RECORD_BASE && trigger.typ < LIST_BASE;
        format(out, "    if !effect_ready", i, " || (dirty & ", trigger.deps, ") != 0 {\n", "        let effect_value = ", view(trigger.code), ";\n");
        if text_trigger {
            format(out, "        let effect_stored: av::Text = effect_value;\n        if !effect_ready", i, " || !av::same(effect_previous", i, ", effect_stored) {\n");
        } else if record_trigger {
            let effect_type = cat(module_name, store("::"), storage_type(trigger.typ));
            format(out, "        let effect_stored: ", view(effect_type), " = effect_value;\n        if !effect_ready", i, " || !effect_record_same", i, "(effect_previous", i, ", effect_stored) {\n");
        } else if trigger.typ >= ENUM_BASE {
            let effect_type = storage_type(trigger.typ);
            format(out, "        let effect_stored: ", view(effect_type), " = effect_value;\n        if !effect_ready", i, " || effect_previous", i, " != effect_stored {\n");
        } else {
            format(out, "        let effect_stored: i64 = ", view(stored_trigger), ";\n        if !effect_ready", i, " || effect_previous", i, " != effect_stored {\n");
        }
        format(out, "            effect_ready", i, " = true; effect_previous", i, " = effect_stored;\n");
        if effect.cleanup_count > 0 { format(out, "            cleanup_effect", i, "();\n"); }
        out.append(view(effect.body));
        for j in effect.cleanup_count { format(out, "            effect_handle", i, "_", j, "=effect_capture", j, "; effect_cleanup", i, "_", j, "=true;\n"); }
        out.append("        }\n    }\n");
        if effect.owner >= 0 { out.append("    }\n"); }
        if async_view_mode && instances.len > 1 { out.append("    }\n"); }
    }
    out.append("}\n");
}
fn jstring(out: u8[>..]&, text: Text) { json::format_string(out, view(text)); }
fn jkey(out: u8[>..]&, key: const u8[:]) { json::format_key(out, key); }
fn jvalue(out: u8[>..]&, value: Value) {
    jkey(out, "code"); jstring(out, value.code); out.push(',');
    jkey(out, "type");
    if value.typ == CALLBACK_TYPE {
        var signature: u8[>..] = []; signature.append("fn("); if value.callback_type != RESET_TYPE { signature.append(view(type_name(value.callback_type))); } signature.append(")");
        if value.callback_result_type != RESET_TYPE { signature.append(" -> "); signature.append(view(type_name(value.callback_result_type))); }
        json::format_string(out, signature);
    } else { jstring(out, type_name(value.typ)); }
    out.push(',');
    jkey(out, "deps"); format(out, value.deps);
}
fn has_latest_controls() -> bool { for binding in bindings { if binding.value.latest_field >= 0 { return true; } } return false; }

// Control previews own transient caches; ordinary content/effects retain their
// coherent published image. No JavaScript application state is introduced.
fn emit_latest_controls(out: u8[>..]&, module_name: Text) {
    if !has_latest_controls() { return; }
    for binding, i in bindings {
        if binding.value.latest_field < 0 { continue; }
        let text = binding.value.typ == OWNED_TEXT_TYPE || binding.value.typ == STRING_TYPE;
        format(out, "var __gsx_control_ready", i, "=false;var __gsx_control_previous", i, ":", if text { "av::Text=av::Text{}" } else if binding.value.typ == BOOL_TYPE { "bool=false" } else { "i64=0" }, ";\n");
    }
    format(out, "fn seed_latest_controls() { let s:const ", view(module_name), "::State& = image[0];\n");
    for binding, i in bindings {
        if binding.value.latest_field < 0 { continue; }
        let bit = (1 as u64) << binding.value.latest_field;
        format(out, "if (s.ready&", bit, ")==", bit);
        if instances.len > 1 { format(out, " && owner::visible(state,", binding.instance, ")"); }
        format(out, " {__gsx_control_previous", i, "=", view(binding.value.code), ";__gsx_control_ready", i, "=true;}\n");
    }
    format(out, "}\nfn publish_latest_controls() { if !resumed || state.closed { return; } let projected=owner::latest_state(state);let s:const ", view(module_name), "::State& = projected;var text:u8[>..]=[];\n");
    for binding, i in bindings {
        if binding.value.latest_field < 0 { continue; }
        let bit = (1 as u64) << binding.value.latest_field;
        let text = binding.value.typ == OWNED_TEXT_TYPE || binding.value.typ == STRING_TYPE;
        format(out, "if (s.ready&", bit, ")==", bit);
        if instances.len > 1 { format(out, " && owner::visible(state,", binding.instance, ")"); }
        format(out, " {let next=", view(binding.value.code), ";if !__gsx_control_ready", i, " || ");
        if text { format(out, "!av::same(__gsx_control_previous", i, ",next)"); }
        else { format(out, "__gsx_control_previous", i, "!=next"); }
        format(out, " {__gsx_control_previous", i, "=next;__gsx_control_ready", i, "=true;");
        if binding.kind == 2 { format(out, "host_property(", binding.node, ",", view(quoted(binding.name)), ",next);"); }
        else { out.append("text.clear();"); if text { out.append("av::display(text,next);"); } else { out.append("format(text,next);"); } format(out, if binding.kind == 3 { "host_text_property(" } else { "host_attribute(" }, binding.node, ",", view(quoted(binding.name)), ",text);"); }
        out.append("if state.closed {return;}}}\n");
    }
    out.append("}\n");
}

// Pending describes an unrevealed source update, not a job's running phase.
// Manual refresh alone carries no affected-source mark. Keep this projection
// pure: comparisons and compile-time dependency masks never execute user code.
fn emit_pending_projection(out: u8[>..]&) {
    if !ui_pending_seen { return; }
    out.append("fn pending_projection(published:const State&,current:const State&,queued:const Writes&) -> u64 { var mask:u64=0;\n");
    for source, i in fields {
        if source.kind != SIGNAL { continue; }
        var affected: u64 = (1 as u64) << i;
        loop {
            let before = affected;
            for field, j in fields { if field.kind != SIGNAL && (field.value.deps & affected) != 0 { affected |= (1 as u64) << j; } }
            for signal in async_signals { if ((signal.argument.deps | signal.other_argument.deps | signal.selector.deps) & affected) != 0 { affected |= (1 as u64) << signal.field; } }
            if before == affected { break; }
        }
        let next = cat(store("(if (queued.mask&"), number(((1 as u64) << i) as i64), store(")!=0 {queued.p"), number(i), store("} else {current.v"), number(i), store("})"));
        if source.value.typ == STRING_TYPE || source.value.typ == OWNED_TEXT_TYPE { format(out, "if !av::same(", view(next), ",published.v", i, ") {mask|=", affected, ";}\n"); }
        else { format(out, "if ", view(next), "!=published.v", i, " {mask|=", affected, ";}\n"); }
    }
    out.append("return mask & published.ready; }\n");
}
fn has_pending_status() -> bool { for binding in bindings { if binding.value.pending_field >= 0 { return true; } } return false; }
fn emit_pending_status(out: u8[>..]&, module_name: Text) {
    if !has_pending_status() { return; }
    for binding, i in bindings { if binding.value.pending_field >= 0 { format(out, "var __gsx_pending_previous", i, "=false;\n"); } }
    out.append("fn publish_pending_status() { if !resumed || state.closed {return;} let pending=owner::pending_fields(state);var text:u8[>..]=[];\n");
    for binding, i in bindings {
        if binding.value.pending_field < 0 { continue; }
        let bit = (1 as u64) << binding.value.pending_field;
        format(out, "if (state.published.ready&", bit, ")==", bit);
        if instances.len > 1 { format(out, " && owner::visible(state,", binding.instance, ")"); }
        format(out, " {let next=(pending&", bit, ")!=0;if __gsx_pending_previous", i, "!=next {__gsx_pending_previous", i, "=next;");
        if binding.kind == 2 { format(out, "host_property(", binding.node, ",", view(quoted(binding.name)), ",next);"); }
        else { out.append("text.clear();format(text,next);"); format(out, if binding.kind == 0 { "host_text(" } else if binding.kind == 3 { "host_text_property(" } else { "host_attribute(" }, if binding.kind == 0 { i } else { binding.node }, if binding.kind == 0 { "," } else { view(cat(store(","), quoted(binding.name), store(","))) }, "text);"); }
        out.append("if state.closed {return;}}}\n");
    }
    out.append("}\n");
}

fn emit_manifest(root: Text, schema: Text, source_hash: Text) -> u8[>..] {
    var out: u8[>..] = [];
    // Action manifests have a distinct wire/profile marker. The general
    // profile selection below remains unchanged for every existing profile.
    out.append(if forms_profile() { "{\"format\":17,\"profile\":\"forms-v1\"," } else if multi_errors() { "{\"format\":16,\"profile\":\"async-view-errored-v2\"," } else if text_inputs() { "{\"format\":15,\"profile\":\"text-input-v1\"," } else if has_owned_text() && !async_view_mode { "{\"format\":14,\"profile\":\"owned-text-v1\"," } else if error_composition() { "{\"format\":13,\"profile\":\"async-view-error-composition-v1\"," } else if nested_reveal() { "{\"format\":12,\"profile\":\"async-view-reveal-v3\"," } else if keyed_conditions() { if reveal_groups.len > 0 { "{\"format\":11,\"profile\":\"async-view-reveal-v2\"," } else { "{\"format\":11,\"profile\":\"async-view-conditional-v2\"," } } else if reveal_groups.len > 0 { "{\"format\":10,\"profile\":\"async-view-reveal-v1\"," } else if error_boundaries.len > 0 { "{\"format\":9,\"profile\":\"async-view-errored-v1\"," } else if nested_loading() { "{\"format\":8,\"profile\":\"async-view-loading-v2\"," } else if loading_boundaries.len > 0 { "{\"format\":7,\"profile\":\"async-view-loading-v1\"," } else if conditional_branches.len > 0 { "{\"format\":6,\"profile\":\"async-view-conditional-v1\"," } else if async_view_mode { "{\"format\":5,\"profile\":\"async-view-v1\"," } else { "{\"format\":4," }); jkey(out, "root"); jstring(out, root); out.push(',');
    if actions_mode { out.clear(); out.append("{\"format\":18,\"profile\":\"actions-v1\","); jkey(out, "root"); jstring(out, root); out.push(','); }
    jkey(out, "schema"); jstring(out, schema); out.push(','); jkey(out, "sourceSha256"); jstring(out, source_hash);
    if ref_slots.len > 0 {
        out.append(",\"browserRefs\":[");
        for ref, i in ref_slots { if i > 0 { out.push(','); } format(out, "{\"slot\":", i, ",\"interface\":"); jstring(out, ref.interface_name); out.append("}"); }
        out.push(']');
    }
    out.append(",\"dependencies\":[");
    for module, index in module_loaded {
        if index > 0 { out.push(','); }
        out.append("{\"path\":"); jstring(out, module); out.append(",\"sha256\":"); jstring(out, module_hashes[index]); out.push('}');
    }
    out.push(']');
    if resource_acquisitions.len > 0 { out.append(",\"serverOnly\":true,\"clientSupported\":false"); }
    out.append(",\"goosePackages\":[");
    if sync_owned_view_mode {
        out.append("{\"name\":\"async_tasks\",\"path\":");
        jstring(out, async_compiler::runtime_path);
        out.push('}');
    }
    for imported, index in imported_modules {
        if index > 0 || sync_owned_view_mode { out.push(','); }
        out.append("{\"name\":"); jstring(out, imported.alias); out.append(",\"path\":"); jstring(out, imported.path); if imported.native_only { out.append(",\"nativeOnly\":true"); } out.push('}');
    }
    out.push(']');
    if route_layout_count > 0 { format(out, ",\"routeLayouts\":1,\"layoutCount\":", route_layout_count); }
    if child_slots.len > 0 { out.append(",\"childrenSlots\":1"); }
    if async_view_mode { out.append(",\"ownedFailures\":1"); }
    if async_view_mode && instances.len > 1 { out.append(if multi_errors() { ",\"componentOwnership\":10" } else if error_composition() { ",\"componentOwnership\":9" } else if nested_reveal() { ",\"componentOwnership\":8" } else if keyed_conditions() { ",\"componentOwnership\":7" } else if reveal_groups.len > 0 { ",\"componentOwnership\":6" } else if error_boundaries.len > 0 { ",\"componentOwnership\":5" } else if nested_loading() { ",\"componentOwnership\":4" } else if loading_boundaries.len > 0 { ",\"componentOwnership\":3" } else if conditional_branches.len > 0 { ",\"componentOwnership\":2" } else { ",\"componentOwnership\":1" }); }
    out.append(",\"instances\":[");
    for inst, i in instances {
        if i > 0 { out.push(','); }
        format(out, "{\"id\":", i, ",");
        if async_view_mode && instances.len > 1 { format(out, "\"parent\":", inst.parent, ",\"branch\":", inst.branch, ","); }
        if loading_boundaries.len > 0 { format(out, "\"loading\":", inst.loading, ","); }
        if error_boundaries.len > 0 { format(out, "\"errored\":", inst.errored, ",\"errorFallback\":", if inst.error_fallback { "true" } else { "false" }, ","); }
        jkey(out, "component"); jstring(out, inst.name); out.append(",\"props\":{");
        for p in inst.props.count {
            if p > 0 { out.push(','); }
            let entry = inst.props.entries[p]; jstring(out, entry.name); out.append(":{\"kind\":\"prop\","); jvalue(out, entry.value); out.push('}');
        }
        out.append("}}");
    }
    if conditional_branches.len > 0 {
        out.append("],\"branches\":[");
        for branch, i in conditional_branches {
            if i > 0 { out.push(','); }
            format(out, "{\"id\":", i, ",\"parent\":", branch.parent, ",\"firstInstance\":", branch.first, ",\"endInstance\":", branch.end, ",\"fields\":", branch_fields(i), ",\"dependencies\":", branch.condition.deps, "}");
            if branch.keyed { out.resize(out.len - 1); out.append(",\"keyed\":true}"); }
        }
    }
    if loading_boundaries.len > 0 {
        out.append("],\"loading\":[");
        for boundary, b in loading_boundaries {
            if b > 0 { out.push(','); }
            format(out, "{\"id\":", b, ",\"range\":", conditional_branches.len + b, ",\"branch\":", boundary.branch, ",\"firstInstance\":", boundary.first, ",\"endInstance\":", boundary.end, ",\"fields\":", loading_fields(b), ",\"dependencies\":", loading_dependencies(b), "}");
            if nested_loading() { out.resize(out.len - 1); format(out, ",\"parent\":", boundary.parent, ",\"ancestors\":", loading_ancestors(b), "}"); }
        }
    }
    if reveal_groups.len > 0 {
        out.append("],\"reveal\":[");
        for group, g in reveal_groups {
            if g > 0 { out.push(','); }
            format(out, "{\"id\":", g, ",\"order\":");
            jstring(out, store(if group.order == REVEAL_SEQUENTIAL { "sequential" } else if group.order == REVEAL_TOGETHER { "together" } else { "natural" }));
            format(out, ",\"collapsed\":", if group.collapsed { "true" } else { "false" }, ",\"members\":[");
            for i in group.count {
                if i > 0 { out.push(','); }
                if nested_reveal() { if group.members[i] >= 0 { format(out, "{\"loading\":", group.members[i], "}"); } else { format(out, "{\"reveal\":", -group.members[i] - 1, "}"); } }
                else { format(out, group.members[i]); }
            }
            out.append("]"); if nested_reveal() { format(out, ",\"parent\":", group.parent); } out.push('}');
        }
    }
    if error_boundaries.len > 0 { out.append("],\"errored\":["); for boundary, b in error_boundaries { if b > 0 { out.push(','); } format(out, "{\"id\":", b, ",\"fields\":", errored_fields(b), ",\"dependencies\":", errored_dependencies(b)); if multi_errors() { format(out, ",\"parent\":", boundary.parent, ",\"loadingParent\":", boundary.loading); } else if error_composition() { format(out, ",\"loadingParent\":", boundary.loading); } out.push('}'); } }
    out.append("],\"fields\":[");
    for f, i in fields {
        if i > 0 { out.push(','); }
        format(out, "{\"id\":", i, ",\"instance\":", f.instance, ","); jkey(out, "name"); jstring(out, f.name);
        out.append(",\"kind\":"); jstring(out, store(if f.kind == ASYNC_SIGNAL { "async" } else if f.kind == SIGNAL { "signal" } else if f.kind == CONSTANT { "constant" } else { "memo" }));
        out.append(",\"field\":"); jstring(out, field_name(i)); out.push(','); jvalue(out, f.value); out.push('}');
    }
    out.append("],\"events\":[");
    for event, i in events {
        if i > 0 { out.push(','); }
        format(out, "{\"id\":", i, ",\"instance\":", event.instance, ",\"instructions\":[");
        var cursor = event.instructions.head; var first = true;
        while cursor >= 0 {
            if !first { out.push(','); } first = false;
            let ins = instructions[edges[cursor].value];
            if ins.kind == FLUSH {
                out.append("{\"kind\":\"flush\"}"); cursor = edges[cursor].next; continue;
            }
            if ins.kind == RESET_ACTION { out.append("{\"kind\":\"reset-error\"}"); cursor = edges[cursor].next; continue; }
            if ins.kind == SERVER_ACTION_INSTRUCTION { out.append("{\"kind\":\"server-action\"}"); cursor = edges[cursor].next; continue; }
            out.append("{\"field\":"); jstring(out, field_name(ins.field)); format(out, ",\"id\":", ins.field, ",\"code\":"); jstring(out, ins.code); out.push('}');
            cursor = edges[cursor].next;
        }
        out.append("]}");
    }
    if actions_mode {
        out.append("],\"actions\":[");
        for call, i in action_calls {
            if i > 0 { out.push(','); }
            format(out, "{\"id\":", i, ",\"target\":", call.target, ",\"pending\":", action_targets[call.target].pending, ",\"function\":", call.function, ",\"event\":", call.event, ",\"arity\":", call.arity, ",\"args\":[");
            for a in call.arity { if a > 0 { out.push(','); } out.push('{'); jvalue(out, action_call_argument(call, a)); out.push('}'); }
            out.append("]}");
        }
        out.append("],\"effects\":[");
    } else { out.append("],\"effects\":["); }
    for effect, i in effects {
        if i > 0 { out.push(','); }
        format(out, "{\"id\":", i, ",\"instance\":", effect.instance, ","); jvalue(out, effect.trigger); out.push('}');
    }
    out.append("],\"bindings\":[");
    for binding, i in bindings {
        if i > 0 { out.push(','); }
        format(out, "{\"id\":", i, ",\"kind\":"); jstring(out, store(if binding.kind == 0 { "text" } else if binding.kind == 3 { "text-property" } else if binding.kind == 2 { "property" } else if binding.kind == 4 { "class" } else { "attribute" })); out.push(',');
        jvalue(out, binding.value);
        if binding.kind != 0 { format(out, ",\"node\":", binding.node, ",\"name\":"); jstring(out, binding.name); }
        out.push('}');
    }
    out.append("],\"head\":{\"title\":");
    if has_head_title { jstring(out, head_title); } else { out.append("null"); }
    out.append(",\"meta\":[");
    for meta, i in head_metas {
        if i > 0 { out.push(','); }
        out.push('{'); jstring(out, meta.attr); out.push(':'); jstring(out, meta.key);
        out.append(",\"content\":"); jstring(out, meta.content); out.push('}');
    }
    out.append("]}");
    if keyed_groups.len > 0 {
        out.append(",\"keyed\":[");
        for group, g in keyed_groups {
            if g > 0 { out.push(','); }
            format(out, "{\"id\":", g, ",\"capacity\":", group.capacity, ",\"parentOwner\":", group.parent_owner, ",\"sourceField\":", group.source.root, ",\"keyField\":"); jstring(out, group.key);
            if group.key_expr.len > 0 { out.append(",\"keyExpression\":"); jstring(out, group.key_expr); }
            out.append(",\"itemFields\":[");
            for item, slot in group.items { if slot < group.capacity { if slot > 0 { out.push(','); } format(out, item); } }
            out.append("]}");
        }
        out.append("],\"fieldOwners\":[");
        for f, i in fields { if i > 0 { out.push(','); } format(out, f.owner); }
        out.append("],\"eventOwners\":[");
        for event, i in events { if i > 0 { out.push(','); } format(out, event.owner); }
        out.push(']');
    }
    out.append("}\n");
    return out;
}
fn emit_dev_state() -> u8[>..] {
    var out: u8[>..] = [];
    out.append("{\"format\":1,\"profile\":\"dev-state-scalar-v1\",\"root\":");
    if instances.len > 0 { jstring(out, instances[0].name); } else { out.append("null"); }
    out.append(",\"sources\":["); var first = true;
    for field, index in fields {
        if field.kind != SIGNAL || field.owner >= 0 { continue; }
        if !first { out.push(','); } first = false;
        out.append("{\"id\":"); format(out, index); out.append(",\"name\":"); jstring(out, field.name);
        out.append(",\"type\":"); jstring(out, store(if field.value.typ == BOOL_TYPE { "bool" } else { "i64" })); out.push('}');
    }
    out.append("]}\n"); return out;
}
