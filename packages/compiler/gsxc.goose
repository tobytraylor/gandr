import text from "../runtime/tasks/third_party/goose_text";
import guide_data from "../../build/compiler-guides";
import std;
import syntax from "../highlight";
import os;
import common;
import sha256;
import parser;
import head;
import lower;
import emit;
import collections;
import async;
import async_view;
import sync_owners;
import server_functions;
import actions;
import content;
import documentation;
import layouts;
import stream_output;
import modules;
import resource_analysis;
import resource_contracts;
import lsp;
import service;
import guides;
import lifecycle_emit;

fn ensure_directory(path: const u8[:]) {
    for c, i in path {
        if c == '/' && i > 0 && !is_dir(path[..i]) && !make_dir(path[..i]) { gs::fail("cannot create output directory"); }
    }
    if !is_dir(path) && !make_dir(path) { gs::fail("cannot create output directory"); }
}
fn write_output(directory: const u8[:], name: const u8[:], data: const u8[:]) {
    var path: u8[>..] = []; format(path, directory, "/", name);
    if !write_file_atomic(path, data) { gs::fail("cannot write compiler output"); }
}
fn colocated_stylesheet() -> u8[>..] {
    var out: u8[>..] = [];
    for style in gs::colocated_styles {
        let css = gs::view(style.source_text)[style.content_start..style.content_end];
        let separator = css.len > 0 && css[css.len - 1] != '\n';
        if out.len + css.len + (if separator { 1 } else { 0 }) > 262144 {
            let origin = gs::Node { file: style.file, source_text: style.source_text, pos: style.start };
            gs::error_node(gs::store("colocated stylesheet exceeds 256 KiB"), origin);
        }
        out.append(css);
        if separator { out.push('\n'); }
    }
    return out;
}
// Collection helpers are embedded in the generated client. Resolve their
// leading relative Goose imports from the authored helper, not its output dir.
fn collection_helper_source(path: gs::Text, raw: const u8[:], packages: u8[>..]&) -> gs::Text {
    let saved_source = gs::store(gs::source); let saved_file = gs::store(gs::filename); let saved_position = gs::position;
    gs::source.clear(); gs::source.append(raw); gs::filename.clear(); gs::filename.append(gs::view(path)); gs::position = 0;
    var output: u8[>..] = []; var copied: i64 = 0;
    while gs::at("import") || gs::at("namespace") {
        let importing = gs::at("import"); let first = gs::token(); var package = false;
        output.append(raw[copied..first.pos]); copied = first.pos; let statement = output.len;
        while !gs::at(";") {
            let part = gs::token();
            if part.value.len == 0 { gs::fail("unterminated collection helper import", part.pos); }
            if importing && gs::eq(part.value, "from") {
                let target = gs::token();
                if target.kind != 3 { gs::fail("collection helper import requires a quoted path", target.pos); }
                let bytes = gs::view(target.value);
                let resolved = if bytes.len > 0 && bytes[0] == '/' { target.value } else { gs::absolute_module_path(gs::module_join(path, target.value)) };
                output.append(raw[copied..target.pos]); output.append(gs::view(gs::quoted(resolved))); copied = gs::position; package = true;
            }
        }
        gs::token(); output.append(raw[copied..gs::position]); copied = gs::position;
        // Goose requires transitive package roots to be declared by the entry
        // file too. Preserve the exact alias/path identity in that declaration.
        if importing && package { packages.append(output[statement..]); packages.push('\n'); }
    }
    output.append(raw[copied..]);
    gs::source.clear(); gs::source.append(gs::view(saved_source)); gs::filename.clear(); gs::filename.append(gs::view(saved_file)); gs::position = saved_position;
    return gs::store(output);
}
// Async declarations are parsed by the bounded async profile rather than the
// normal GSX parser, so ordinary Goose imports in --functions cannot go
// through module_load (which would try to parse the file as GSX). Discover
// just the leading imports here and scan their Goose declarations into the
// shared enum/record tables before async_compiler::parse runs.
fn preload_async_modules(path: gs::Text) {
    load_source(gs::view(path));
    gs::parse_file = path; gs::parse_source = gs::store(gs::source);
    while gs::at("import") { gs::token(); gs::parse_import_declaration(); }
    var cursor: i64 = 0;
    while cursor < gs::module_imports.len {
        let edge = gs::module_imports[cursor];
        if gs::same(edge.owner, path) && edge.ordinary {
            var resolved = gs::module_import_join(edge); if !file_exists(gs::view(resolved)) { let direct = gs::cat(resolved, gs::store(".goose")); if file_exists(gs::view(direct)) { resolved = direct; } }
            if !file_exists(gs::view(resolved)) { let package = gs::cat(resolved, gs::store("/"), edge.alias, gs::store(".goose")); if file_exists(gs::view(package)) { resolved = package; } }
            if !file_exists(gs::view(resolved)) {
                var message: u8[>..] = []; format(message, "cannot resolve async Goose module import: ", gs::view(edge.path));
                gs::module_import_path_fail(edge.owner, edge.path_pos, message, "point the import to an existing Goose helper file or a package containing the imported alias's .goose file");
            }
            gs::scan_goose_module(resolved, edge.alias, edge.owner, edge.path_pos);
        } else if gs::same(edge.owner, path) {
            gs::module_identity_fail(edge.owner, edge.path_pos, "", "move the dotted import to the GSX view or use a quoted Goose helper import here", "async function inputs only accept ordinary Goose imports");
        }
        cursor++;
    }
    load_source(gs::view(path));
    // Leave the cursor after imports so async_compiler::parse sees only its
    // declarations; parse_import_declaration is deliberately reused for the
    // same syntax and the duplicate graph edges are harmless/deduped by the
    // existing module loader.
    while gs::at("import") { gs::token(); gs::parse_import_declaration(); }
}
// Parse the view entry once, then load its component imports before lowering.
// Server-function views keep Goose helpers in their separate function inputs.
fn load_view_component_imports(path: gs::Text, server_view: bool) {
    let limit = gs::module_imports.len; let depth = gs::module_active.len;
    var loaded = false; gs::module_active.push(path);
    for i in limit {
        let edge = gs::module_imports[i];
        if gs::same(edge.owner, path) && !edge.ordinary {
            gs::module_load(gs::module_join(path, edge.path), edge.owner, edge.path_pos, server_view); loaded = true;
        }
    }
    gs::module_active.resize(depth);
    if loaded {
        load_source(gs::view(path));
        if gs::resource_contracts.len > 0 { gs::fail(if server_view { "server-function view component imports do not support resource contracts" } else { "private async-view component imports do not support server-only resource contracts" }); }
    }
}
fn configure_diagnostics<T>(argv: T[:]) {
    var seen = false; var i: i64 = 1;
    while i < argv.len {
        if argv[i] == "--diagnostics" {
            if seen { gs::fail("--diagnostics may be specified only once"); }
            if i + 1 >= argv.len { gs::fail("--diagnostics requires text or json"); }
            if argv[i + 1] == "text" { gs::diagnostics_mode = 0; }
            else if argv[i + 1] == "json" { gs::diagnostics_mode = 1; }
            else { gs::fail("--diagnostics requires text or json"); }
            seen = true; i += 2; continue;
        }
        i++;
    }
}
fn load_source(path: const u8[:]) {
    gs::filename.clear(); gs::filename.append(path);
    gs::source.clear(); gs::position = 0;
    var bytes: u8[>..] = [];
    if !language_server::read_overlay(path, bytes) && !read_file(path, bytes) { gs::fail("cannot read source file"); }
    gs::raw_source_hash = gs::store(sha256::hex(bytes));
    var offset: i64 = 0;
    while offset < bytes.len {
        if bytes[offset] == '\r' {
            gs::source.push('\n'); offset++;
            if offset < bytes.len && bytes[offset] == '\n' { offset++; }
        } else { gs::source.push(bytes[offset]); offset++; }
    }
    gs::validate_utf8();
}
fn check_resource_contracts() {
    for component in gs::components {
        for declaration in gs::resource_contracts {
            let result = resource_analysis::check_registered(component, declaration);
            if result.code != resource_contracts::OK {
                var reason = if result.code == resource_contracts::DOUBLE_CONSUME { "resource handle is already consumed" } else if result.code == resource_contracts::ESCAPE { "resource handle escapes its synchronous owner" } else if result.code == resource_contracts::ASYNC_ESCAPE { "resource handle cannot cross an async boundary" } else if result.code == resource_contracts::CONTROL_FLOW { "resource operations must be direct synchronous declarations; conditional or composed use is unsupported" } else if result.code == resource_contracts::BAD_ISSUER { "resource issuer does not match its typed contract" } else { "resource operation does not match its typed contract" };
                var message: u8[>..] = []; format(message, "resource contract analysis rejected ", gs::view(declaration.name), ": ", reason, " (code ", result.code, ")");
                if result.node >= 0 && result.node < gs::nodes.len { gs::error_node(gs::store(message), gs::nodes[result.node]); }
                else { gs::fail(message, component.name_pos); }
            }
        }
    }
}
fn validate_sync_owned_view(support_available: bool) {
    for imported in gs::imported_modules {
        if gs::eq(imported.alias, "async_tasks") { gs::fail("sync owner preview reserves the async_tasks package name"); }
    }
    var helper_effect_source = gs::Node {};
    for declaration in gs::declarations { if declaration.kind == gs::EFFECT { helper_effect_source = gs::nodes[declaration.expression]; break; } }
    if gs::effects_mode && !support_available { gs::error_node(gs::store("synchronous owned-view effects with cleanup require --support EFFECTS.goose"), helper_effect_source); }
    if gs::lifecycle_hooks.len > 0 {
        gs::error_node(gs::store("job-free conditional views do not support lifecycle hooks"), gs::lifecycle_hooks[0].origin);
    }
    if gs::ref_slots.len > 0 { gs::fail("job-free conditional views do not support refs"); }
    if gs::reveal_groups.len > 0 {
        gs::error_node(gs::store("job-free conditional views do not support Reveal"), gs::reveal_groups[0].origin);
    }
    if gs::loading_boundaries.len > 0 {
        gs::error_node(gs::store("job-free conditional views do not support Loading"), gs::loading_boundaries[0].origin);
    }
    if gs::error_boundaries.len > 0 {
        gs::error_node(gs::store("job-free conditional views do not support Errored"), gs::error_boundaries[0].origin);
    }
    for branch in gs::conditional_branches {
        if branch.keyed { gs::error_node(gs::store("job-free conditional views require unkeyed Show"), gs::nodes[branch.keyed_origin]); }
    }
    for field in gs::fields {
        if field.value.typ != gs::INT_TYPE && field.value.typ != gs::BOOL_TYPE {
            let message = gs::cat(gs::store("job-free conditional view field "), field.name, gs::store(" has unsupported type "), async_compiler::source_type_name(field.value.typ), gs::store("; only i64/bool signals, props and memos are supported"));
            if field.origin >= 0 && field.origin < gs::nodes.len { gs::error_node(message, gs::nodes[field.origin]); }
            else { gs::fail(gs::view(message)); }
        }
    }
    for event in gs::events {
        if event.payload != 0 { gs::fail("job-free conditional views currently reject text/checked event payloads"); }
        var cursor = event.instructions.head;
        while cursor >= 0 {
            let instruction = gs::instructions[gs::edges[cursor].value];
            if instruction.kind == gs::REF_FOCUS_INSTRUCTION { gs::fail("job-free conditional views currently reject ref focus events"); }
            cursor = gs::edges[cursor].next;
        }
    }
    if gs::instances.len == 0 { gs::fail("async-view requires a static component instance"); }
    if gs::instances.len > 64 { gs::fail("async-view supports at most 64 static component lifetimes"); }
    if gs::conditional_branches.len == 0 { gs::fail("job-free async-view requires at least one Show branch"); }
}
// Configure the shared async parser for editor analysis.  This intentionally
// stops before component lowering and never calls an emitter: diagnostics and
// completion see the same declarations as a normal profile without producing
// an application artifact.
fn mark_server_import_boundary() {
    async_compiler::imported_server_start = gs::imported_functions.len;
    async_compiler::imported_server_module_start = gs::imported_modules.len;
    gs::async_server_function_start = gs::imported_functions.len;
    gs::async_server_module_start = gs::imported_modules.len;
}
fn prepare_lsp_profile(profile_path: const u8[:]) {
    gs::colocated_css_mode = language_server::profile_colocated;
    if !language_server::profile_async && !language_server::profile_async_view && !language_server::profile_actions { return; }
    gs::async_mode = language_server::profile_async; gs::async_view_mode = language_server::profile_async_view; gs::actions_mode = language_server::profile_actions;
    gs::stream_output_mode = language_server::profile_stream; async_compiler::native_host = language_server::profile_native_host;
    async_compiler::default_timeout_ms = language_server::profile_timeout;
    if language_server::profile_support_name.len > 0 { async_compiler::support_namespace = gs::store(language_server::profile_support_name); }
    else { async_compiler::support_namespace = gs::store("lsp_async_support"); }
    let sync_owned = language_server::profile_async_view && language_server::profile_functions.len == 0 && language_server::profile_server.len == 0 && !language_server::profile_stream && !language_server::profile_actions;
    if sync_owned {
        gs::sync_owned_view_mode = true;
        gs::effects_support_namespace = async_compiler::support_namespace;
        if language_server::profile_support.len > 0 {
            var support: u8[>..] = [];
            if !language_server::read_overlay(language_server::profile_support, support) && !read_file(language_server::profile_support, support) { gs::fail("cannot read effect support module"); }
        }
        return;
    }
    var function_path: u8[>..] = []; function_path.append(language_server::profile_functions);
    if function_path.len == 0 && language_server::profile_async { function_path.append(profile_path); }
    if function_path.len == 0 { gs::fail("async LSP analysis requires --functions"); }
    preload_async_modules(gs::store(function_path)); async_compiler::parse();
    if language_server::profile_server.len > 0 { mark_server_import_boundary(); preload_async_modules(gs::store(language_server::profile_server)); async_compiler::parse(true); }
    let checked = async_compiler::lower(gs::store(""), true);
    var support: u8[>..] = [];
    if !language_server::read_overlay(language_server::profile_support, support) && !read_file(language_server::profile_support, support) { gs::fail("cannot read async capability support module"); }
}
// LSP-only preflight diagnostics are deliberately narrower than parser
// recovery: once the source parsed, walk only the reachable component trees
// and collect definite component name/prop and literal-type errors. The
// normal CLI remains fail-fast and continues to use the lowerer's diagnostics.
var lsp_preflight_records: u8[>..]       = [];
var lsp_preflight_seen:    gs::Text[>..] = [];
var lsp_preflight_first:   bool          = true;
var lsp_preflight_count:   i64           = 0;
fn lsp_preflight_builtin(name: gs::Text) -> bool {
    for item in ["Show", "For", "Loading", "Errored", "Reveal", "Title", "Meta"] { if gs::eq(name, item) { return true; } }
    return false;
}
fn lsp_preflight_hint() -> u8[>..] {
    var out: u8[>..] = []; out.append("supported components: "); var count: i64 = 0;
    for component in gs::components {
        if count > 0 { out.append(", "); }
        out.append(gs::view(component.name)); count++;
        if count >= 16 { if gs::components.len > count { out.append(", ..."); } break; }
    }
    if count == 0 { out.append("(none)"); }
    return out;
}
fn lsp_preflight_add(message: const u8[:], code: const u8[:], n: const gs::Node&, hint: const u8[:] = "") {
    if lsp_preflight_count >= 64 { return; }
    var record = gs::diagnostic_json_record(message, code, gs::view(n.file), gs::view(n.source_text), n.pos, hint);
    let max_bytes: i64 = 48 * 1024 - 16;
    if record.len > max_bytes || lsp_preflight_records.len + record.len + 3 > 48 * 1024 { record = gs::diagnostic_json_record(message, code, gs::view(n.file), gs::view(n.source_text), n.pos, "", true); }
    if record.len > max_bytes || lsp_preflight_records.len + record.len + 3 > 48 * 1024 { record = gs::diagnostic_json_record("diagnostic detail omitted to fit LSP budget", code, gs::view(n.file), gs::view(n.source_text), n.pos, "", true); }
    if record.len > max_bytes || lsp_preflight_records.len + record.len + 3 > 48 * 1024 { lsp_preflight_count = 64; return; }
    lsp_preflight_count++;
    if !lsp_preflight_first { lsp_preflight_records.push(','); } lsp_preflight_first = false;
    lsp_preflight_records.append(record);
}
fn lsp_preflight_record(n: const gs::Node&) {
    var message: u8[>..] = []; format(message, "unknown component ", gs::view(n.text));
    lsp_preflight_add(message, "GSX001", n, lsp_preflight_hint());
}
fn lsp_preflight_prop(component: const gs::Component&, name: gs::Text) -> i64 {
    var prop = component.props.head;
    while prop >= 0 {
        if gs::same(gs::nodes[gs::edges[prop].value].text, name) { return gs::edges[prop].value; }
        prop = gs::edges[prop].next;
    }
    return -1;
}
fn lsp_preflight_prop_record(component: const gs::Component&, attr: const gs::Node&) {
    if lsp_preflight_count >= 64 { return; }
    // Reuse the lowerer's bounded declaration-order hint so editor and CLI
    // diagnostics describe the same accepted prop surface.
    gs::prop_name_hint(component);
    var message: u8[>..] = []; format(message, "unknown prop ", gs::view(attr.text), " on ", gs::view(component.name));
    lsp_preflight_add(message, "GSX002", attr, gs::view(gs::diagnostic_hint));
}
fn lsp_preflight_prop_type(component: const gs::Component&, attr: const gs::Node&, declaration: i64) {
    if lsp_preflight_count >= 64 || attr.a < 0 { return; }
    let expected = gs::nodes[declaration].a as i32;
    if expected != gs::INT_TYPE && expected != gs::BOOL_TYPE && expected != gs::STRING_TYPE { return; }
    let value = gs::nodes[attr.a];
    if value.kind != gs::NUM && value.kind != gs::BOOL && value.kind != gs::STRING { return; }
    // Invalid/oversized literals still follow normal fail-fast validation.
    if value.kind == gs::NUM { let number, ok = parse_int(gs::view(value.text)); if !ok || number < 0 { return; } }
    if value.kind == gs::STRING && gs::async_view_mode && value.text.len > 256 { return; }
    let env = gs::Env {}; let actual = gs::lower_expression(attr.a, env).typ;
    if actual == expected { return; }
    let name = gs::cat(component.name, gs::store("."), attr.text);
    let message = gs::expected_type_message("component prop type does not match its declaration", name, expected, actual);
    lsp_preflight_add(gs::view(message), "", value);
}
fn lsp_preflight_required_props(component: const gs::Component&, call: const gs::Node&) {
    var prop = component.props.head;
    while prop >= 0 {
        if lsp_preflight_count >= 64 { return; }
        let declaration = gs::nodes[gs::edges[prop].value]; prop = gs::edges[prop].next;
        // Children alone support defaults; unnamed nested markup supplies
        // only the declared `children` slot, just as in normal lowering.
        if declaration.a == gs::CHILDREN_TYPE && (declaration.b >= 0 || (gs::eq(declaration.text, "children") && call.list.count > 0)) { continue; }
        var found = false; var attr = call.attrs.head;
        while attr >= 0 { let node = gs::nodes[gs::edges[attr].value]; if node.kind == gs::ATTR && gs::same(node.text, declaration.text) { found = true; break; } attr = gs::edges[attr].next; }
        if !found { let message = gs::missing_prop_message(component.name, declaration.text); lsp_preflight_add(gs::view(message), "", call); }
    }
}
recursive fn lsp_preflight_component(name: gs::Text) {
    for prior in lsp_preflight_seen { if gs::same(prior, name) { return; } }
    lsp_preflight_seen.push(name); let index = gs::component_index(name); if index >= 0 { lsp_preflight_node(gs::components[index].tree); }
}
recursive fn lsp_preflight_node(id: i64) {
    if id < 0 || id >= gs::nodes.len { return; }
    let n = gs::nodes[id];
    if n.kind == gs::ELEMENT {
        let declared = gs::component_index(n.text);
        if declared >= 0 {
            let component = gs::components[declared];
            var attr = n.attrs.head;
            while attr >= 0 {
                let attr_node = gs::nodes[gs::edges[attr].value];
                if attr_node.kind == gs::ATTR {
                    let prop = lsp_preflight_prop(component, attr_node.text);
                    if prop < 0 { lsp_preflight_prop_record(component, attr_node); }
                    else { lsp_preflight_prop_type(component, attr_node, prop); }
                }
                attr = gs::edges[attr].next;
            }
            lsp_preflight_required_props(component, n);
            lsp_preflight_component(n.text);
        }
        else if !gs::allowed_tag(n.text) && gs::component_name_like(n.text) && !lsp_preflight_builtin(n.text) { lsp_preflight_record(n); }
    }
    var child = n.list.head; while child >= 0 { lsp_preflight_node(gs::edges[child].value); child = gs::edges[child].next; }
    var attr = n.attrs.head; while attr >= 0 { let attr_node = gs::nodes[gs::edges[attr].value]; if attr_node.kind == gs::ATTR && attr_node.a >= 0 { let value = gs::nodes[attr_node.a]; if value.kind == gs::ELEMENT || value.kind == gs::FRAGMENT { lsp_preflight_node(attr_node.a); } } attr = gs::edges[attr].next; }
}
fn lsp_preflight_unknown(root: gs::Text) -> u8[>..] {
    lsp_preflight_records.clear(); lsp_preflight_seen.clear(); lsp_preflight_first = true; lsp_preflight_count = 0; lsp_preflight_component(root);
    if lsp_preflight_first { return ""; } return str("[", lsp_preflight_records, "]\n");
}
// Editor checks share the real parser/module loader/lowerer and emit no files.
fn analyze_document(path: const u8[:]) {
    gs::diagnostics_mode = 1;
    for doc in language_server::documents { if doc.opened { gs::module_overlays.push(gs::store(doc.path)); } }
    if (language_server::profile_functions.len > 0 && path == language_server::profile_functions) || (language_server::profile_server.len > 0 && path == language_server::profile_server) || (language_server::profile_async && language_server::profile_functions.len == 0) {
        prepare_lsp_profile(path);
        // Async profile inputs are parsed by the async frontend above, which
        // already leaves their call nodes and imported-function metadata in
        // the shared compiler tables.  Let hover/definition queries use that
        // read-only parse without entering application lowering or emitting
        // profile artifacts.  Server inputs still fail in prepare_lsp_profile
        // before reaching this branch when their private checks reject them.
        if language_server::query_requested() {
            load_source(path);
            write_stdout(language_server::query_json()); write_stdout("\n"); return;
        }
        write_stdout("{\"ok\":true,\"profileInput\":true}\n"); return;
    }
    prepare_lsp_profile(path);
    for file in language_server::includes {
        let resolved = if file.len > 0 && file[0] == '/' { gs::store(file) } else { gs::module_join(gs::store(str(language_server::working_directory, "/__lsp__.gsx")), gs::store(file)) };
        gs::module_load(resolved);
    }
    let main_file = gs::store(path);
    let server_view = language_server::profile_async_view && language_server::profile_server.len > 0 && !language_server::profile_actions && !language_server::profile_stream;
    gs::module_load(main_file, gs::Text {}, -1, server_view); check_resource_contracts(); load_source(path);
    var root = gs::store(language_server::root_name);
    if root.len == 0 { root = gs::store("Page"); if gs::component_index(root) < 0 { root = gs::store("App"); } if gs::component_index(root) < 0 && gs::components.len > 0 { root = gs::components[gs::components.len - 1].name; } }
    // A declaration needing props has no standalone entry values. Its parsed
    // body is checked when an open consuming root supplies those props.
    let index = gs::component_index(root);
    let semantic = index >= 0 && gs::components[index].props.count == 0;
    if semantic { let preflight = lsp_preflight_unknown(root); if preflight.len > 0 { write_stdout(preflight); return; } gs::ref_slots.clear(); let props = gs::Env {}; gs::lower_component(root, props); if gs::sync_owned_view_mode && !language_server::completion_projection_active { validate_sync_owned_view(language_server::profile_support.len > 0); } }
    if language_server::query_requested() { write_stdout(language_server::query_json()); write_stdout("\n"); return; }
    write_stdout(str("{\"ok\":true,\"semantic\":", semantic, "}\n"));
}
fn main() {
    let guide_args = args(); if guide_args.len > 1 && guide_args[1] == "--guide" { compiler_guides::run(guide_args[2..]); return; }
    let startup = args(); if startup.len > 1 && startup[1] == "--lsp" { language_server::run(); return; }
    if startup.len == 3 && startup[1] == "--serve-fd" { let fd, ok = parse_int(startup[2]); if !ok || fd < 3 { gs::fail("invalid compiler service descriptor"); } compiler_service::run(fd); return; }
    compile(startup);
}
fn compile_async_collection(main_file: gs::Text, functions_path: gs::Text, support_path: gs::Text, support_name: gs::Text, module_name: gs::Text, root: gs::Text, output: const u8[:]) {
    var project_root: u8[>..] = [];
    if !env("GANDR_PROJECT_ROOT", project_root) { gs::fail("async collections require scripts/gsxc to locate the runtime"); }
    project_root.append("/packages/runtime/tasks"); async_compiler::runtime_path = gs::store(project_root);
    gs::collection_async_mode = true;
    // This flag selects the existing function-frame continuation policy, not
    // the static async-view model/owner publisher.
    gs::async_view_mode = true;
    gs::async_program_namespace = gs::cat(module_name, gs::store("_tasks"));
    if gs::same(support_name, gs::async_program_namespace) { gs::fail("support namespace collides with generated task module"); }
    async_compiler::support_namespace = support_name;
    preload_async_modules(functions_path); async_compiler::parse();
    let functions_source = gs::store(gs::source);
    let entry = async_compiler::lower(root, true);
    var support: u8[>..] = [];
    if !read_file(gs::view(support_path), support) { gs::fail("cannot read async collection capability module"); }
    load_source(gs::view(main_file)); gs::parse();
    gs::module_emit_root = gs::store(output);
    // Helpers remain in the ordinary async support module. They are never
    // pasted a second time into the collection's compilation unit.
    var support_packages: u8[>..] = []; let helpers = collection_helper_source(support_path, support, support_packages);
    let client = gs::cat(gs::store(support_packages), gs::emit_collections(root, gs::Text {}));
    let tasks = async_compiler::emit_model(gs::async_program_namespace, entry);
    var inputs: u8[>..] = []; format(inputs, "async-collection-rows-v1\n", gs::view(functions_source), "\n", support, "\n", gs::source, "\n", gs::view(root));
    for path, index in gs::module_loaded { format(inputs, "\n", gs::view(path), ":", gs::view(gs::module_hashes[index])); }
    var manifest: u8[>..] = [];
    format(manifest, "{\"format\":4,\"profile\":\"client-collections\",\"domProtocol\":\"cached-template-v3\",\"resumption\":false,\"asyncRows\":true,\"sourceHash\":\"", sha256::hex(inputs), "\"}\n");
    // Source/type rejection must preserve an existing output tree.
    ensure_directory(output); var name: u8[>..] = [];
    format(name, gs::view(gs::async_program_namespace), ".goose"); write_output(output, name, tasks); name.clear();
    format(name, gs::view(support_name), ".goose"); write_output(output, name, gs::view(helpers));
    write_output(output, "client.goose", gs::view(client)); write_output(output, "manifest.json", manifest);
    if gs::diagnostics_mode == 0 { print(gs::view(main_file), ": generated owned async collection rows → ", output); }
}

fn compile<T>(argv: T[:]) {
    gs::diagnostics_mode = 0;
    gs::sync_owned_view_mode = false;
    gs::colocated_css_mode = false;
    gs::colocated_styles.clear();
    configure_diagnostics(argv);
    var output: u8[>..] = [];
    var root = gs::store("App"); var module_name = gs::store("solid_model");
    var includes:        gs::Text[>..] = [];
    var layouts:         gs::Text[>..] = [];
    var snapshot_inputs: gs::Text[>..] = [];
    var support_path = gs::Text {};
    var server_path = gs::Text {}; var functions_path = gs::Text {}; var support_name = gs::store("async_support"); var named_support = false;
    var timeout_seen = false;
    var i: i64 = 1;
    while i < argv.len {
        if argv[i] == "--help" || argv[i] == "-h" {
            print("Usage: gsxc --guide [TOPIC|list] [--json]\n       gsxc --lsp [--include FILE] [--root NAME] [async profile arguments]\n       gsxc SOURCE --out DIRECTORY [--diagnostics text|json] [--root App] [--namespace solid_model] [--dev-state] [--include SHARED.gsx ...] [--layout LAYOUT.gsx ...] [--collections [--functions FUNCTIONS.gsx] --support HELPERS.goose] [--async --support CAPABILITIES.goose] [--async-view [--stream-output] --functions FUNCTIONS.gsx --support CAPABILITIES.goose] [--actions --functions SHARED.gsx --server-functions SERVER.gsx --support BACKEND.goose] [--support-namespace NAME] [--server-functions SERVER.gsx] [--async-timeout-ms 1..60000] [--native-host]"); return;
        }
        if argv[i] == "--async-timeout-ms" {
            if timeout_seen { gs::fail("--async-timeout-ms may be specified only once"); }
            if i + 1 >= argv.len { gs::fail("--async-timeout-ms requires an integer from 1 to 60000"); }
            let value, ok = parse_int(argv[i + 1]);
            if !ok || value < 1 || value > 60000 { gs::fail("--async-timeout-ms requires an integer from 1 to 60000"); }
            timeout_seen = true; async_compiler::default_timeout_ms = value; i += 2; continue;
        }
        if argv[i] == "--native-host" { if async_compiler::native_host { gs::fail("--native-host may be specified only once"); } async_compiler::native_host = true; i++; continue; }
        if argv[i] == "--private-colocated-css" {
            if gs::colocated_css_mode { gs::fail("--private-colocated-css may be specified only once"); }
            gs::colocated_css_mode = true;
            i++;
            continue;
        }
        if argv[i] == "--dev-state" { if gs::dev_state_mode { gs::fail("--dev-state may be specified only once"); } gs::dev_state_mode = true; i++; continue; }
        if argv[i] == "--collections" { gs::collection_mode = true; i++; continue; }
        if argv[i] == "--async" { gs::async_mode = true; i++; continue; }
        if argv[i] == "--async-view" { gs::async_view_mode = true; i++; continue; }
        if argv[i] == "--stream-output" { gs::stream_output_mode = true; i++; continue; }
        if argv[i] == "--actions" { gs::actions_mode = true; i++; continue; }
        if argv[i] == "--functions" || argv[i] == "--support-namespace" || argv[i] == "--server-functions" {
            if i + 1 >= argv.len { gs::fail("option requires a value"); }
            if argv[i] == "--server-functions" { server_path = gs::store(argv[i + 1]); } else if argv[i] == "--functions" { functions_path = gs::store(argv[i + 1]); } else { support_name = gs::store(argv[i + 1]); named_support = true; }
            i += 2; continue;
        }
        if argv[i] == "--support" { if i + 1 >= argv.len { gs::fail("--support requires a Goose source file"); } support_path = gs::store(argv[i + 1]); i += 2; continue; }
        if argv[i] == "--diagnostics" { i += 2; continue; }
        if argv[i] == "--content-routes" {
            if i + 1 >= argv.len || content::routes_file.len > 0 { gs::fail("--content-routes requires one generated route map"); }
            content::routes_file = gs::store(argv[i + 1]); i += 2; continue;
        }
        if argv[i] == "--layout" {
            if i + 1 >= argv.len { gs::fail("--layout requires a GSX template file"); }
            layouts.push(gs::store(argv[i + 1])); i += 2; continue;
        }
        if argv[i] == "--include" {
            if i + 1 >= argv.len { gs::fail("--include requires a source file"); }
            includes.push(gs::store(argv[i + 1])); i += 2; continue;
        }
        if argv[i] == "--source-input" {
            if i + 1 >= argv.len || snapshot_inputs.len >= 16 { gs::fail("--source-input requires a file and accepts up to 16 files"); }
            let path = argv[i + 1];
            if path.len == 0 || path[0] != '/' { gs::fail("--source-input requires an absolute file path"); }
            for byte in path { if byte < 32 || byte == 127 { gs::fail("--source-input path contains a control byte"); } }
            snapshot_inputs.push(gs::store(path)); i += 2; continue;
        }
        if argv[i] == "--out" || argv[i] == "--root" || argv[i] == "--namespace" {
            if i + 1 >= argv.len { gs::fail("option requires a value"); }
            if argv[i] == "--out" { output.clear(); output.append(argv[i + 1]); }
            else if argv[i] == "--root" { root = gs::store(argv[i + 1]); }
            else { module_name = gs::store(argv[i + 1]); }
            i += 2; continue;
        }
        if starts_with(argv[i], "-") || gs::filename.len > 0 { gs::fail("unexpected compiler argument"); }
        gs::filename.append(argv[i]); i++;
    }
    if gs::filename.len == 0 || output.len == 0 { gs::fail("usage: gsxc SOURCE --out DIRECTORY [--root App] [--namespace solid_model]"); }
    if gs::dev_state_mode && (gs::collection_mode || gs::async_mode || gs::async_view_mode || gs::actions_mode || gs::effects_mode) { gs::fail("--dev-state supports only one synchronous scalar root without effects, keyed state or async work"); }
    if module_name.len == 0 { gs::fail("generated namespace must be a Goose identifier"); }
    for c, j in gs::view(module_name) {
        if (j == 0 && !gs::name_start(c)) || !gs::name_char(c) { gs::fail("generated namespace must be a Goose identifier"); }
    }
    if gs::stream_output_mode && !gs::async_view_mode { gs::fail("--stream-output requires --async-view"); }
    if gs::stream_output_mode && gs::actions_mode { gs::fail("--stream-output cannot combine with --actions"); }
    let async_collection = gs::collection_mode && functions_path.len > 0;
    if timeout_seen && !gs::async_mode && !gs::async_view_mode && !gs::actions_mode && !async_collection { gs::fail("--async-timeout-ms requires an async profile"); }
    let main_file = gs::store(gs::filename);
    let markdown = ends_with(gs::view(main_file), ".md");
    if gs::colocated_css_mode && (markdown || layouts.len > 0 || gs::collection_mode || gs::async_mode || gs::async_view_mode || gs::actions_mode || gs::stream_output_mode) {
        gs::fail("--private-colocated-css requires a default synchronous GSX entry without layouts");
    }
    if snapshot_inputs.len > 0 && (gs::collection_mode || gs::async_mode || gs::async_view_mode || gs::actions_mode) { gs::fail("--source-input requires the default GSX or Markdown route profile"); }
    if layouts.len > 0 && (gs::collection_mode || gs::async_mode || gs::async_view_mode || gs::actions_mode) { gs::fail("--layout requires the default GSX or Markdown route profile"); }
    if async_collection {
        if gs::async_mode || gs::async_view_mode || gs::actions_mode || server_path.len > 0 || async_compiler::native_host || gs::stream_output_mode || includes.len > 0 || markdown { gs::fail("async collections use --collections --functions --support without other profiles, server functions or includes"); }
        if support_path.len == 0 { gs::fail("async collections require --support CAPABILITIES.goose"); }
        if !named_support { support_name = gs::cat(module_name, gs::store("_support")); }
        if support_name.len == 0 { gs::fail("support namespace must be an identifier"); }
        for c, j in gs::view(support_name) { if (j == 0 && !gs::name_start(c)) || !gs::name_char(c) { gs::fail("support namespace must be an identifier"); } }
        for reserved in ["client", "async_tasks", "async_frames", "async_values", "collections_runtime"] {
            if gs::eq(support_name, reserved) || gs::eq(module_name, reserved) { gs::fail("async collection namespace collides with runtime files"); }
        }
        if gs::same(support_name, module_name) { gs::fail("support namespace collides with generated namespace"); }
        compile_async_collection(main_file, functions_path, support_path, support_name, module_name, root, output); return;
    }
    if gs::async_mode || gs::async_view_mode || gs::actions_mode {
        if gs::eq(module_name, "gsx_async_functions") || gs::eq(module_name, "client") || gs::eq(module_name, "async_tasks") || gs::eq(module_name, "async_frames") || gs::eq(module_name, "async_support") { gs::fail("async namespace collides with generated/runtime files"); }
        if (gs::async_mode && gs::async_view_mode) || (gs::actions_mode && (gs::async_mode || gs::async_view_mode)) { gs::fail("choose one of --async, --async-view or --actions"); }
        if gs::async_mode && functions_path.len > 0 { gs::fail("--functions requires --async-view"); }
        if !named_support && (gs::async_view_mode || gs::actions_mode) { support_name = gs::cat(module_name, gs::store("_support")); }
        if support_name.len == 0 { gs::fail("support namespace must be an identifier"); }
        for c, j in gs::view(support_name) { if (j == 0 && !gs::name_start(c)) || !gs::name_char(c) { gs::fail("support namespace must be an identifier"); } }
        if gs::same(support_name, module_name) || gs::eq(support_name, "gsx_async_functions") || gs::eq(support_name, "client") || gs::eq(support_name, "async_tasks") || gs::eq(support_name, "async_frames") { gs::fail("support namespace collides with generated/runtime files"); }
        async_compiler::support_namespace = support_name;
    } else if functions_path.len > 0 { gs::fail("function declarations require an async profile"); }
    else if named_support {
        if support_name.len == 0 { gs::fail("support namespace must be an identifier"); }
        for c, j in gs::view(support_name) { if (j == 0 && !gs::name_start(c)) || !gs::name_char(c) { gs::fail("support namespace must be an identifier"); } }
        if gs::same(support_name, module_name) || gs::eq(support_name, "client") { gs::fail("support namespace collides with generated files"); }
        gs::effects_support_namespace = support_name;
    }
    if server_path.len > 0 && !gs::async_view_mode && !gs::actions_mode { gs::fail("--server-functions requires --async-view or --actions"); }
    if async_compiler::native_host && (server_path.len == 0 || (!gs::async_view_mode && !gs::actions_mode)) { gs::fail("--native-host requires an async-view or action server-function profile"); }
    if gs::async_view_mode || gs::actions_mode {
        let sync_owned = gs::async_view_mode && functions_path.len == 0 && server_path.len == 0 && !gs::stream_output_mode && !gs::actions_mode;
        gs::sync_owned_view_mode = sync_owned;
        if gs::actions_mode && server_path.len == 0 { gs::fail("--actions requires --server-functions"); }
        if gs::collection_mode || includes.len > 0 || (!sync_owned && (support_path.len == 0 || functions_path.len == 0)) { gs::fail("--async-view requires --functions/--support and cannot combine with --collections/--include"); }
        var runtime_root: u8[>..] = [];
        // In the consumer CLI the project contains the application and the
        // tool distribution owns the generated owner's runtime package.
        if sync_owned { env("GANDR_REPO_ROOT", runtime_root); }
        if runtime_root.len == 0 && !env("GANDR_PROJECT_ROOT", runtime_root) { gs::fail("async profiles require scripts/gsxc to locate the runtime"); }
        runtime_root.append("/packages/runtime/tasks"); async_compiler::runtime_path = gs::store(runtime_root);
        gs::async_program_namespace = gs::cat(module_name, gs::store("_tasks")); let owner_name = gs::cat(module_name, gs::store("_owner"));
        if gs::same(support_name, gs::async_program_namespace) || gs::same(support_name, owner_name) { gs::fail("support namespace collides with generated owner/task files"); }
        if server_path.len > 0 {
            for suffix in ["_rpc", "_browser", "_browser_tasks", "_browser_owner", "_native_values"] {
                if gs::same(support_name, gs::cat(module_name, gs::store(suffix))) { gs::fail("support namespace collides with generated server/browser files"); }
            }
        }
        var functions_source = gs::Text {};
        if !sync_owned { preload_async_modules(functions_path); async_compiler::parse(); functions_source = gs::store(gs::source); }
        var server_source = gs::Text {};
        if server_path.len > 0 {
            mark_server_import_boundary();
            preload_async_modules(server_path); async_compiler::parse(true); server_source = gs::store(gs::source);
            var public = false; for f in async_compiler::functions { if f.server { public = true; } }
            if !public { gs::fail("server source must declare at least one server async fn"); }
            for f in async_compiler::functions {
                if f.external && !f.server_only { gs::fail("server-function profile requires external capabilities in the server-only input"); }
            }
        }
        let entry: i64 = if sync_owned { -1 } else { async_compiler::lower(root, true) };
        var support: u8[>..] = []; if support_path.len > 0 && !read_file(gs::view(support_path), support) { gs::fail(if sync_owned { "cannot read effect support module" } else { "cannot read async capability support module" }); }
        let shared_records = gs::records.len; load_source(gs::view(main_file)); gs::parse();
        if !gs::actions_mode && !gs::stream_output_mode { load_view_component_imports(main_file, server_path.len > 0); }
        if gs::effects_mode { gs::effects_support_namespace = support_name; }
        if gs::records.len != shared_records { gs::fail("declare async record types in --functions; component-local scalar values, not records/collections declarations are supported"); }
        var helper_effect_source = gs::Node {};
        if gs::effects_mode {
            for declaration in gs::declarations { if declaration.kind == gs::EFFECT { helper_effect_source = gs::nodes[declaration.expression]; break; } }
            if gs::actions_mode || server_path.len > 0 || gs::stream_output_mode { gs::error_node(gs::store("effect helpers and cleanup, including owned UTF-8 cleanup captures, require a private non-streaming async-view; actions and server functions are not supported"), helper_effect_source); }
        }
        let async_props = gs::Env {}; gs::lower_component(root, async_props); lifecycle_compiler::validate();
        if sync_owned { validate_sync_owned_view(support_path.len > 0); }
        if (gs::ui_latest_seen || gs::ui_pending_seen) && (server_path.len > 0 || gs::actions_mode || gs::stream_output_mode || gs::conditional_branches.len > 0 || gs::keyed_groups.len > 0 || gs::loading_boundaries.len > 0 || gs::error_boundaries.len > 0 || gs::reveal_groups.len > 0 || gs::child_slots.len > 0 || gs::ref_slots.len > 0) {
            gs::error_node(gs::store("latest controls and pending status require private static async-view owners without UI/keyed boundaries, Children or refs"), if gs::ui_pending_seen { gs::ui_pending_site } else { gs::ui_latest_site });
        }
        if gs::effects_mode && !sync_owned && (gs::instances.len != 1 || gs::child_slots.len > 0 || gs::conditional_branches.len > 0 || gs::loading_boundaries.len > 0 || gs::error_boundaries.len > 0 || gs::reveal_groups.len > 0 || gs::keyed_groups.len > 0) { gs::error_node(gs::store("async-view effect helpers require one private static owner without UI or keyed boundaries"), helper_effect_source); }
        if gs::actions_mode {
            gs::validate_actions();
        }
        if gs::actions_mode {
            if gs::instances.len != 1 || gs::action_calls.len == 0 || gs::action_targets.len > 4 { gs::fail("--actions requires one static component with one to four action result targets"); }
            if gs::async_signals.len > 0 || gs::conditional_branches.len > 0 || gs::keyed_conditions() || gs::loading_boundaries.len > 0 || gs::error_boundaries.len > 0 || gs::reveal_groups.len > 0 { gs::fail("--actions does not combine with async signals or dynamic/UI boundaries in this slice"); }
        } else if !sync_owned && (gs::instances.len == 0 || gs::async_signals.len == 0) { gs::fail("async-view requires a static component instance with async signals"); }
        if gs::stream_output_mode && (gs::conditional_branches.len > 0 || gs::error_boundaries.len > 0) { gs::fail("--stream-output supports static Loading/Reveal boundaries; Show and Errored are not supported"); }
        if gs::conditional_async() && (gs::instances.len != 1 || gs::conditional_branches.len != 0 || gs::loading_boundaries.len != 0 || gs::error_boundaries.len != 0 || gs::reveal_groups.len != 0) { gs::fail("conditional async signals require one static owner without UI boundaries"); }
        if gs::reveal_groups.len == 0 && gs::async_signals.len > 8 { gs::fail("async-view supports at most eight async signals in the browser-safe owner"); }
        if gs::reveal_groups.len == 0 && gs::loading_boundaries.len > 8 { gs::error_node(gs::store("async-view supports at most eight Loading boundaries without Reveal"), gs::loading_boundaries[8].origin); }
        if !sync_owned && gs::instances.len > 64 { gs::fail("async-view supports at most 64 static component lifetimes"); }
        var inputs: u8[>..] = [];
        if gs::ui_latest_seen { inputs.append("latest-controls-v1\n"); }
        if gs::ui_pending_seen { inputs.append("pending-status-v1\n"); }
        if async_compiler::default_timeout_ms != 1000 { format(inputs, "async-timeout-ms:", async_compiler::default_timeout_ms, "\n"); }
        inputs.append(if sync_owned { "synchronous-owned-views-v1\n" } else if gs::actions_mode { "server-actions-v1\n" } else { "owned-failure-state-v1\n" });
        if async_compiler::contextual() && !gs::actions_mode { inputs.append("request-context-reads-v1\n"); }
        if async_compiler::external_values() { inputs.append("external-owned-results-v1\n"); }
        if async_compiler::native_host { inputs.append("native-task-host-v1\n"); }
        if gs::conditional_async() { inputs.append("selected-branch-async-v1\n"); }
        if gs::keyed_conditions() { inputs.append("keyed-show-v1\n"); }
        if gs::error_boundaries.len > 0 {
            inputs.append(if gs::multi_errors() { "nested-errored-v1\n" } else { "errored-boundary-v1\n" });
            if gs::error_composition() { inputs.append("error-composition-v1\n"); }
        }
        if gs::instances.len > 1 { inputs.append("static-component-owners-v1\n"); }
        if gs::child_slots.len > 0 { inputs.append("children-slots-v1\n"); }
        if gs::conditional_branches.len > 0 { inputs.append("conditional-children-v1\n"); }
        if gs::loading_boundaries.len > 0 { inputs.append("loading-boundaries-v1\n"); }
        if gs::nested_loading() { inputs.append("nested-loading-v1\n"); }
        if gs::reveal_groups.len > 0 {
            inputs.append("reveal-boundaries-v1\n");
            if gs::nested_reveal() { inputs.append("nested-reveal-v1\n"); }
        }
        if gs::stream_output_mode { inputs.append("stream-output-v2-loading-reveal-fallback-range\n"); }
        format(inputs, if gs::actions_mode { "event-actions-v1\n" } else { "async-view-v1\n" }, gs::view(functions_source), "\n", support, "\n", gs::source, "\n", gs::view(root));
        for module, index in gs::module_loaded { format(inputs, "\nmodule:", gs::view(module), ":", gs::view(gs::module_hashes[index])); }
        if server_path.len > 0 { format(inputs, if async_compiler::wire_v5() { "\nserver-functions-v5\n" } else { "\nserver-functions-v4\n" }, gs::view(server_source)); if gs::loading_boundaries.len > 0 || gs::error_boundaries.len > 0 || gs::reveal_groups.len > 0 { inputs.append("\nserver-boundary-composition-v1\n"); } }
        let digest = sha256::hex(inputs); let source_hash = gs::store(digest); let schema = gs::store(digest[..16]);
        gs::module_emit_root = gs::store(output); let model = gs::emit_model(module_name, schema);
        if sync_owned {
            let owner = sync_owners_compiler::emit_owner(module_name, owner_name); let client = sync_owners_compiler::emit_client(module_name, owner_name); let manifest = gs::emit_manifest(root, schema, source_hash);
            ensure_directory(output); var name: u8[>..] = []; format(name, gs::view(module_name), ".goose"); write_output(output, name, model); name.clear(); format(name, gs::view(owner_name), ".goose"); write_output(output, name, owner); write_output(output, "client.goose", client); if support_path.len > 0 { name.clear(); format(name, gs::view(support_name), ".goose"); write_output(output, name, support); } write_output(output, "manifest.json", manifest); return;
        }
        var stream_source: u8[>..] = []; if gs::stream_output_mode { stream_source = stream_output_compiler::emit(module_name); }
        if server_path.len > 0 { server_function_compiler::prepare(module_name, schema); }
        let tasks = async_compiler::emit_model(gs::async_program_namespace, entry);
        let owner = if gs::actions_mode { action_compiler::emit_owner(module_name, owner_name) } else { async_view_compiler::emit_owner(module_name, owner_name) }; let client = if gs::actions_mode { action_compiler::emit_client(module_name, owner_name) } else { async_view_compiler::emit_client(module_name, owner_name) };
        let manifest = gs::emit_manifest(root, schema, source_hash);
        ensure_directory(output); var name: u8[>..] = [];
        format(name, gs::view(module_name), ".goose"); write_output(output, name, model); name.clear();
        format(name, gs::view(gs::async_program_namespace), ".goose"); write_output(output, name, tasks); name.clear();
        format(name, gs::view(owner_name), ".goose"); write_output(output, name, owner); name.clear();
        format(name, gs::view(support_name), ".goose"); write_output(output, name, support);
        if async_compiler::native_host { let native_values = gs::cat(module_name, gs::store("_native_values")); name.clear(); format(name, gs::view(native_values), ".goose"); write_output(output, name, async_compiler::emit_native_values(native_values)); }
        if server_path.len > 0 {
            let native_tasks = gs::async_program_namespace;
            let rpc_name = gs::cat(module_name, gs::store("_rpc"));
            let rpc = server_function_compiler::emit(rpc_name, native_tasks);
            name.clear(); format(name, gs::view(rpc_name), ".goose"); write_output(output, name, rpc);
            write_output(output, "server-functions.json", server_function_compiler::manifest());
            let browser_model = gs::cat(module_name, gs::store("_browser")); let browser_owner = gs::cat(browser_model, gs::store("_owner"));
            gs::async_program_namespace = gs::cat(browser_model, gs::store("_tasks")); async_compiler::remote_servers = true;
            gs::async_browser_emit = true; let browser = gs::emit_model(browser_model, schema); let browser_tasks = async_compiler::emit_model(gs::async_program_namespace, entry);
            let browser_owned = if gs::actions_mode { action_compiler::emit_owner(browser_model, browser_owner) } else { async_view_compiler::emit_owner(browser_model, browser_owner) }; let browser_client = if gs::actions_mode { action_compiler::emit_client(browser_model, browser_owner) } else { async_view_compiler::emit_client(browser_model, browser_owner) };
            name.clear(); format(name, gs::view(browser_model), ".goose"); write_output(output, name, browser);
            name.clear(); format(name, gs::view(gs::async_program_namespace), ".goose"); write_output(output, name, browser_tasks);
            name.clear(); format(name, gs::view(browser_owner), ".goose"); write_output(output, name, browser_owned);
            write_output(output, "client.goose", browser_client); gs::async_browser_emit = false;
        } else { write_output(output, "client.goose", client); }
        write_output(output, "manifest.json", manifest);
        if gs::stream_output_mode { var stream_name: u8[>..] = []; format(stream_name, gs::view(module_name), "_stream.goose"); write_output(output, stream_name, stream_source); }
        if gs::diagnostics_mode == 0 { print(gs::view(main_file), if gs::actions_mode { ": generated explicit server-action owner → " } else { ": generated async scalar signal owner → " }, output); } return;
    }
    if gs::async_mode {
        if gs::eq(module_name, "async_tasks") || gs::eq(module_name, "async_frames") || gs::eq(module_name, "async_support") || gs::eq(module_name, "client") {
            gs::fail("async namespace collides with a generated support file");
        }
        if gs::collection_mode || includes.len > 0 || support_path.len == 0 { gs::fail("--async requires --support and cannot combine with --collections/--include"); }
        var project_root: u8[>..] = []; if !env("GANDR_PROJECT_ROOT", project_root) { gs::fail("--async requires the scripts/gsxc launcher to locate the shared runtime"); }
        project_root.append("/packages/runtime/tasks"); async_compiler::runtime_path = gs::store(project_root);
        preload_async_modules(main_file); async_compiler::parse(); let entry = async_compiler::lower(root);
        gs::module_emit_root = gs::store(output);
        let model = async_compiler::emit_model(module_name, entry); let client = async_compiler::emit_client(module_name);
        var source_inputs: u8[>..] = []; source_inputs.append("async-modules-v1\n"); source_inputs.append(gs::source); for module, index in gs::module_loaded { format(source_inputs, "\n", gs::view(module), ":", gs::view(gs::module_hashes[index])); } let manifest = async_compiler::manifest(root, gs::store(sha256::hex(source_inputs)));
        var support:       u8[>..] = []; if !read_file(gs::view(support_path), support) { gs::fail("cannot read async capability support module"); }
        ensure_directory(output); var name: u8[>..] = []; format(name, gs::view(module_name), ".goose");
        write_output(output, name, model); write_output(output, "client.goose", client); write_output(output, "manifest.json", manifest);
        name.clear(); format(name, gs::view(support_name), ".goose"); write_output(output, name, support);
        if gs::diagnostics_mode == 0 { print(gs::view(main_file), ": generated scalar async functions → ", output); } return;
    }
    var included_signature: u8[>..] = [];
    for path in includes { gs::module_load(path); }
    if !markdown { gs::module_load(main_file); }
    check_resource_contracts();
    included_signature.append(gs::module_signature);
    load_source(gs::view(main_file));
    var source_inputs: u8[>..] = [];
    let includes_modules = includes.len > 0 || gs::module_imports.len > 0;
    if gs::colocated_css_mode {
        if includes_modules { format(source_inputs, "gsx-modules-v1\n", included_signature); }
        gs::append_render_source(source_inputs, gs::filename, gs::source, includes_modules);
    } else {
        if includes_modules { format(source_inputs, "gsx-modules-v1\n", included_signature, gs::source.len, ":"); }
        source_inputs.append(gs::source);
    }
    if markdown { content::prepare(layouts, root); source_inputs.append(content::signature); }
    else { if layouts.len > 0 { route_layouts::prepare(layouts, root); source_inputs.append(route_layouts::signature); } }
    let source_digest = sha256::hex(source_inputs);
    let source_hash = gs::store(source_digest);
    var signature: u8[>..] = [];
    format(signature, "solid-prototype-v4\n", source_inputs, "\n", gs::view(root));
    let digest = sha256::hex(signature);
    var schema = gs::store(digest[..16]);
    if gs::collection_mode {
        if includes.len > 0 { gs::fail("client collections currently use explicit source/support files, not --include"); }
        var support: u8[>..] = [];
        if support_path.len > 0 && !read_file(gs::view(support_path), support) { gs::fail("cannot read collection helper file"); }
        var support_packages: u8[>..] = [];
        let helpers = if support_path.len > 0 { collection_helper_source(support_path, support, support_packages) } else { gs::Text {} };
        let client = gs::emit_collections(root, helpers);
        ensure_directory(output);
        write_output(output, "client.goose", gs::view(client));
        write_output(output, "manifest.json", "{\"format\":4,\"profile\":\"client-collections\",\"domProtocol\":\"cached-template-v3\",\"resumption\":false}\n");
        if gs::diagnostics_mode == 0 { print(gs::filename, ": runtime collection, one reusable row template → ", output); } return;
    }
    if named_support && !gs::effects_mode { gs::fail("--support-namespace requires an effect helper, collection or async profile"); }
    if support_path.len > 0 && !gs::effects_mode { gs::fail("--support requires an effect, collection or async profile"); }
    if gs::effects_mode && support_path.len == 0 { gs::fail("effects with cleanup require --support EFFECTS.goose"); }
    if gs::effects_mode && !named_support { gs::effects_support_namespace = gs::store("effect_support"); }
    let props = gs::Env {};
    gs::resource_acquisitions.clear();
    gs::resource_acquisition_fields.clear();
    gs::ref_slots.clear();
    gs::lower_component(root, props); lifecycle_compiler::validate();
    if gs::resource_acquisitions.len > 0 && (gs::events.len > 0 || gs::effects.len > 0 || gs::async_signals.len > 0 || gs::keyed_groups.len > 0 || gs::conditional_branches.len > 0 || gs::loading_boundaries.len > 0 || gs::error_boundaries.len > 0 || gs::reveal_groups.len > 0) {
        gs::fail("resource contracts are server-only and cannot be used by an interactive or resumable page");
    }
    if gs::dev_state_mode {
        if gs::instances.len != 1 || gs::keyed_groups.len > 0 || gs::conditional_branches.len > 0 || gs::loading_boundaries.len > 0 || gs::error_boundaries.len > 0 || gs::reveal_groups.len > 0 || gs::effects.len > 0 { gs::fail("--dev-state requires one synchronous root without effects, keyed state or UI boundaries"); }
        for field in gs::fields {
            if field.value.typ != gs::INT_TYPE && field.value.typ != gs::BOOL_TYPE { gs::fail("--dev-state supports only i64 and bool fields"); }
            if field.kind == gs::ASYNC_SIGNAL { gs::fail("--dev-state does not support async fields"); }
        }
    }
    if gs::child_slots.len > 0 { signature.append("\nchildren-slots-v1\n"); let children_digest = sha256::hex(signature); schema = gs::store(children_digest[..16]); }
    if gs::has_owned_text() { signature.append("\nowned-text-v1\n"); let text_digest = sha256::hex(signature); schema = gs::store(text_digest[..16]); }
    if gs::forms_profile() { signature.append("\nforms-v1\n"); let form_digest = sha256::hex(signature); schema = gs::store(form_digest[..16]); }
    if gs::selected_projections.len > 0 {
        signature.append("\nselected-bounds-v2\n");
        for projection in gs::selected_projections {
            format(signature, projection.source, ":", projection.index);
            if projection.guard_field >= 0 { format(signature, ":guard:", projection.guard_field, ":", projection.guard_when); }
            signature.push('\n');
        }
        let selected_digest = sha256::hex(signature); schema = gs::store(selected_digest[..16]);
    }
    if gs::nested_keyed() {
        signature.append("\nnested-keyed-v1\n");
        for group, g in gs::keyed_groups { format(signature, "nested-group:", g, ":capacity:", group.capacity, ":parent:", group.parent_owner, "\n"); }
        let nested_digest = sha256::hex(signature); schema = gs::store(nested_digest[..16]);
    }
    gs::module_emit_root = gs::store(output);
    let model = gs::emit_model(module_name, schema);
    let client = gs::emit_client(module_name);
    // Source-only inputs belong to the manifest, not to code generation.
    for input in snapshot_inputs {
        var present = false;
        for dependency in gs::module_loaded { if gs::same(dependency, input) { present = true; break; } }
        if present { continue; }
        var bytes: u8[>..] = [];
        if read_file(gs::view(input), 0, 262145, bytes) < 0 || bytes.len > 262144 { gs::fail(gs::view(gs::cat(gs::store("cannot capture source input (256 KiB limit): "), input))); }
        if !text::valid_utf8(bytes) { gs::fail(gs::view(gs::cat(gs::store("source input must be valid UTF-8: "), input))); }
        gs::module_loaded.push(input); gs::module_hashes.push(gs::store(sha256::hex(bytes)));
    }
    let manifest = gs::emit_manifest(root, schema, source_hash);
    var stylesheet: u8[>..] = [];
    if gs::colocated_css_mode { stylesheet = colocated_stylesheet(); }
    ensure_directory(output);
    var model_name: u8[>..] = []; format(model_name, gs::view(module_name), ".goose");
    write_output(output, model_name, model); write_output(output, "client.goose", client); write_output(output, "manifest.json", manifest);
    if gs::colocated_css_mode { write_output(output, "colocated.css", stylesheet); }
    if gs::dev_state_mode { write_output(output, "dev-state.json", gs::emit_dev_state()); }
    if gs::effects_mode { var support: u8[>..] = []; if !read_file(gs::view(support_path), support) { gs::fail("cannot read effect support module"); } var support_name_out: u8[>..] = []; format(support_name_out, gs::view(gs::effects_support_namespace), ".goose"); write_output(output, support_name_out, support); }
    if gs::diagnostics_mode == 0 { print(gs::filename, ": ", gs::instances.len, " instances, ", gs::fields.len, " bindings, ", gs::events.len, " events → ", output); }
}
