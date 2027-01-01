import text from "../packages/runtime/tasks/third_party/goose_text";
// Goose-owned bounded filesystem-site build helper (B278).
// Discovery is delegated to the existing Goose route generator; this helper
// only compiles the discovered route modules and their page Wasm.
import std;
import os;
import json;
import common from "../packages/compiler";
import build_hash from "../packages/cli/build_hash";
import hash from "../packages/cli/third_party/goose_hash";

extern fn gandr_clock_us() -> i64;
var trace_last: i64 = 0;
fn trace_phase(label: const u8[:]) {
    var flag: u8[>..] = []; if !env("GANDR_TRACE_BUILD", flag) || flag != "1" { return; }
    let now = gandr_clock_us(); if trace_last != 0 { write_stderr(str("Gandr timing: ", label, " ", now - trace_last, " us\n")); } trace_last = now;
}
extern fn gandr_exec(command: const u8[:], length: i64) -> i32;
extern fn gandr_compiler_start(executable: const u8[:]) -> i64;
extern fn gandr_compiler_request(request: const u8[:], out: u8[:]) -> i64;
extern fn gandr_is_symlink(path: const u8[:], length: i64) -> i32;
var root:            u8[>..] = [];
var routes:          u8[>..] = [];
var shared:          u8[>..] = [];
var out:             u8[>..] = [];
var public:          u8[>..] = [];
var public_relative: u8[>..] = [];
var check_mode:      bool    = false;
var json_check:      bool    = false;
var diagnostic_dir:  u8[>..] = [];
var build_report:    u8[>..] = [];
var public_source:   u8[>..] = [];
var public_module:   u8[>..] = [];
var public_paths:    u8[>..] = [];
var public_hashes:   u8[>..] = [];
var public_mimes:    u8[>..] = [];
var public_prefix:   u8[>..] = [];
var public_count:    i64     = 0;
var public_total:    i64     = 0;
// One immutable tool snapshot per build, shared by every page cache key.
var compiler_identity: gs::Text;
var wasm_identity:     gs::Text;
var wasm_std_identity: gs::Text;
var compiler_is_native = false;
struct NativeTool { path: gs::Text, fingerprint: gs::Text, identity: gs::Text }
var native_tools:                NativeTool[>..] = [];
var native_environment:          gs::Text;
var native_environment_identity: gs::Text;
// Shared dependency files are immutable inputs for one site build. Keep the
// first verified digest and perform one fresh pass before publication.
struct DependencyDigest { path: gs::Text, digest: gs::Text }
var dependency_digests: DependencyDigest[>..] = [];
struct DependencyTree { path: gs::Text, fingerprint: gs::Text }
var dependency_trees: DependencyTree[>..] = [];
// Watch carries existing publication authority; it does not admit unchecked
// new candidates. The serving dispatcher still hashes each library before load.
struct PublishedNative { identity: gs::Text, library: gs::Text, digest: gs::Text, schema: i64, input_identity: gs::Text = gs::Text {} }
var published_native:        PublishedNative[>..] = [];
var published_revision:      gs::Text;
var published_native_reuses: i64 = 0;
var native_input_reuses:     i64 = 0;
fn cache_hash(value: const u8[:]) -> bool {
    if value.len != 64 { return false; }
    for c in value { if !((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')) { return false; } }
    return true;
}
fn capture_published_native() {
    var revision: u8[>..] = [];
    if read_file(str(out, "/development/current"), 0, 65, revision) < 0 || !cache_hash(revision) { return; }
    var raw: u8[>..] = [];
    if read_file(str(out, "/development/snapshots/", revision, ".json"), 0, 4194305, raw) < 0 || raw.len > 4194304 || build_hash::hex(raw) != revision { return; }
    var nodes: json::Node[>..] = []; var decoded: u8[>..] = [];
    let doc, error = json::parse(raw, nodes, decoded); let version, valid = json::as_i64(json::member(doc, "format"));
    if error.len > 0 || !valid || (version != 2 && version != 3) { return; }
    let routes = json::member(doc, "routes"); if !routes { return; }
    var candidates: PublishedNative[>..] = []; var route = routes.first;
    while route {
        let native = json::member(route, "native");
        if !json::member(native, "identity") { if version != 3 { return; } route .= route.next; continue; }
        let identity, identity_ok = json::as_string(json::member(native, "identity"));
        let library, library_ok = json::as_string(json::member(native, "library"));
        let digest, digest_ok = json::as_string(json::member(native, "sha256"));
        let schema, schema_ok = json::as_i64(json::member(native, "schema"));
        if !identity_ok || !library_ok || !digest_ok || !schema_ok || !cache_hash(identity) || !cache_hash(digest) || library != str(out, "/native-modules/", identity, "/page.so") || candidates.len >= 1024 { return; }
        let input, has_input = json::as_string(json::member(native, "inputIdentity"));
        if has_input && !cache_hash(input) { return; }
        candidates.push(PublishedNative { identity: gs::store(identity), library: gs::store(library), digest: gs::store(digest), schema: schema, input_identity: if has_input { gs::store(input) } else { gs::Text {} } });
        route .= route.next;
    }
    published_native.append(candidates); published_revision = gs::store(revision);
}
fn published_native_input(input: const u8[:], schema: i64) -> i64 {
    for entry, i in published_native { if entry.schema == schema && gs::eq(entry.input_identity, input) { return i; } }
    return -1;
}
fn published_native_digest(identity: const u8[:], library: const u8[:], schema: i64) -> gs::Text {
    for entry in published_native {
        if gs::eq(entry.identity, identity) && gs::eq(entry.library, library) && entry.schema == schema { return entry.digest; }
    }
    return gs::Text {};
}
fn native_environment_inputs(out: u8[>..]&) {
    for name in ["CPATH", "C_INCLUDE_PATH", "LIBRARY_PATH", "LD_LIBRARY_PATH", "GOOSE_CC", "CFLAGS", "LDFLAGS"] {
        var value: u8[>..] = []; if !env(name, value) || value.len == 0 { continue; } out.append(name); out.push('='); out.append(value); out.push('\n');
        if name == "CPATH" || name == "C_INCLUDE_PATH" || name == "LIBRARY_PATH" || name == "LD_LIBRARY_PATH" { let paths = split(value, ':'); for path in paths { if path.len > 0 && (file_exists(path) || is_dir(path)) { tree_fingerprint(path, out); } } }
    }
}
fn capture_native_tools() {
    native_tools.clear(); for name in ["GANDR_GOOSE", "GANDR_NATIVE_STDLIB", "GANDR_CC", "GANDR_MODULE_CHECK"] { let path = env_required(name); var bytes: u8[>..] = []; tree_fingerprint(path, bytes); native_tools.push(NativeTool { path: gs::store(path), fingerprint: gs::store(bytes), identity: gs::store(build_hash::hex(bytes)) }); }
    var environment: u8[>..] = []; native_environment_inputs(environment); native_environment = gs::store(environment); native_environment_identity = gs::store(build_hash::hex(environment));
}
fn verify_native_tools() {
    for tool in native_tools { var path: u8[>..] = []; path.append(gs::view(tool.path)); var current: u8[>..] = []; tree_fingerprint(path, current); if !gs::eq(tool.fingerprint, current) { fail("native module toolchain changed during build"); } }
    var environment: u8[>..] = []; native_environment_inputs(environment); if !gs::eq(native_environment, environment) { fail("native module environment changed during build"); }
}
fn tool_snapshot(path: const u8[:]) -> gs::Text { var data: u8[>..] = []; tree_fingerprint(path, data); return gs::store(build_hash::hex(data)); }
fn capture_tools() {
    let compiler = env_required("GANDR_GSXC"); var bytes: u8[>..] = []; if !read_file(compiler, bytes) { fail("cannot read GSX compiler"); }
    compiler_identity = gs::store(build_hash::hex(bytes)); compiler_is_native = bytes.len > 4 && bytes[0] == 127 && bytes[1..4] == "ELF";
    if !check_mode && native_modules() { capture_native_tools(); capture_published_native(); }
    if !check_mode { wasm_identity = tool_snapshot(env_required("GANDR_WASM")); wasm_std_identity = tool_snapshot(env_required("GANDR_WASM_STDLIB")); }
}
fn verify_tools() {
    if published_revision.len > 0 {
        var revision: u8[>..] = [];
        if !read_file(str(out, "/development/current"), revision) || !gs::eq(published_revision, revision) { fail("published module generation changed during build"); }
    }
    if !check_mode && native_modules() { verify_native_tools(); }
    if gs::view(digest_file(env_required("GANDR_GSXC"))) != gs::view(compiler_identity) { fail("GSX compiler changed during build"); }
    if !check_mode && (gs::view(tool_snapshot(env_required("GANDR_WASM"))) != gs::view(wasm_identity) || gs::view(tool_snapshot(env_required("GANDR_WASM_STDLIB"))) != gs::view(wasm_std_identity)) { fail("Wasm SDK changed during build"); }
}

var prepared_nodes: json::Node[>..] = [];
var prepared_text:  u8[>..]         = [];
var prepared_bytes: u8[>..]         = [];
var prepared:       json::Node?;
var host_root = false;
var content_links: u8[>..] = [];
fn verify_generation() {
    let marker = json::member(prepared, "generationFile"); if !marker { return; }
    let path, ok = json::as_string(marker); let generation = member_text(prepared, "generation");
    if !ok || !inside(path) { fail("invalid producer generation marker"); }
    var bytes: u8[>..] = []; if !read_file(absolute(path), bytes) || bytes != str(gs::view(generation), "\n") { fail("source generation is incomplete; retaining the previous build"); }
}
fn append_mounts(command: u8[>..]&) {
    let mounts = json::member(prepared, "mounts"); if !mounts { return; } var item = mounts.first;
    while item {
        let directory = member_text(item, "directory"); let prefix = member_text(item, "prefix"); let layout = member_text(item, "layout");
        let directory_path: u8[>..] = if host_root { gs::view(directory) } else { absolute(gs::view(directory)) };
        let layout_path:    u8[>..] = if gs::eq(layout, "-") { "-" } else if host_root { gs::view(layout) } else { absolute(gs::view(layout)) };
        command.append(" --mount "); quote(command, directory_path); command.push(' '); quote(command, gs::view(prefix)); command.push(' '); quote(command, layout_path);
        item .= item.next;
    }
}
fn route_includes(item: json::Node?, paths: u8[>..]&) {
    let global = json::member(prepared, "includes"); if global { var file = global.first; while file { let path, ok = json::as_string(file); if !ok { fail("invalid generated include path"); } paths.append(absolute(path)); paths.push('\n'); file .= file.next; } }
    let selections = json::member(prepared, "routes"); if !selections { return; } var selected = selections.first;
    while selected { if gs::same(member_text(item, "path"), member_text(selected, "path")) { let includes = json::member(selected, "includes"); if includes { var file = includes.first; while file { let path, ok = json::as_string(file); if !ok { fail("invalid generated route include path"); } paths.append(absolute(path)); paths.push('\n'); file .= file.next; } } } selected .= selected.next; }
}
fn route_source_inputs(item: json::Node?) -> gs::Text[>..] {
    var paths: gs::Text[>..] = [];
    let captures = json::member(prepared, "sourceCaptures"); if !captures { return paths; }
    let inputs = json::member(captures, gs::view(member_text(item, "path"))); if !inputs { return paths; }
    match inputs.val { Arr => {}, _ => { fail("route source captures must be an array"); } }
    var input = inputs.first;
    while input {
        let path, ok = json::as_string(input);
        if !ok || !inside(path) || paths.len >= 16 { fail("invalid route source input"); }
        let full = absolute(path); reject_symlink_segments(full);
        paths.push(gs::store(full)); input .= input.next;
    }
    return paths;
}
fn prepare_content_links(list: json::Node?) {
    assert(list);
    var body: u8[>..] = []; body.append("{\"routes\":["); var first = true; var route = list.first;
    while route { if !first { body.push(','); } first = false; body.append("{\"file\":"); json::format_string(body, absolute(gs::view(member_text(route, "file")))); body.append(",\"path\":"); json::format_string(body, gs::view(member_text(route, "path"))); body.push('}'); route .= route.next; }
    body.append("],\"aliases\":["); first = true; let aliases = json::member(prepared, "aliases"); if aliases { var item = aliases.first; while item { if !first { body.push(','); } first = false; body.append("{\"file\":"); json::format_string(body, absolute(gs::view(member_text(item, "file")))); body.append(",\"path\":"); json::format_string(body, gs::view(member_text(item, "path"))); body.push('}'); item .= item.next; } }
    body.append("]}\n"); content_links = str(out, "/content-links.json"); if !write_changed(content_links, body) { fail("cannot publish compiler content link map"); }
    var native: u8[>..] = []; native.append("{\"files\":["); first = true; let inputs = json::member(prepared, "nativeInputs"); if inputs { var item = inputs.first; while item { let file, ok = json::as_string(item); if !ok || !inside(file) || starts_with(file, "build/gandr/") { fail("invalid native compiler input path"); } if !first { native.push(','); } first = false; json::format_string(native, file); item .= item.next; } }
    native.append("]}\n"); if !write_changed(str(out, "/native-inputs.json"), native) { fail("cannot publish native compiler input list"); }
}
fn fail(message: const u8[:]) { if json_check { gs::diagnostics_mode = 1; gs::fail(message); } write_stderr(str("gandr site-build: ", message, "\n")); exit(1); }
fn env_required(name: const u8[:]) -> u8[>..] { var value: u8[>..] = []; if !env(name, value) || value.len == 0 { fail(str("missing tool environment ", name)); } return value; }
fn quote(out: u8[>..]&, value: const u8[:]) { out.push('\''); for c in value { if c == '\'' { out.append("'\\''"); } else { out.push(c); } } out.push('\''); }
fn command(command: const u8[:], compiler: bool = false) {
    if !json_check { let status = gandr_exec(command, command.len); if status != 0 { fail(str("command failed (status ", status, ")")); } return; }
    let output = str(diagnostic_dir, "/command.stdout"); let errors = str(diagnostic_dir, "/command.stderr");
    var captured: u8[>..] = []; captured.append("("); captured.append(command); captured.append(") >"); quote(captured, output); captured.append(" 2>"); quote(captured, errors);
    let status = gandr_exec(captured, captured.len); if status == 0 { return; }
    if compiler {
        var record: u8[>..]         = []; read_file(output, record);
        var nodes:  json::Node[>..] = []; var scratch: u8[>..] = [];
        let doc, error = json::parse(record, nodes, scratch);
        let format, valid = json::as_i64(json::member(doc, "format"));
        let severity, severity_ok = json::as_string(json::member(doc, "severity"));
        if error.len == 0 && valid && format == 1 && severity_ok && severity == "error" { write_stdout(record); exit(1); }
    }
    var detail: u8[>..] = []; read_file(errors, 0, 16385, detail);
    if detail.len > 16384 { var end: i64 = 16384; while end > 0 && (detail[end] & 0xc0) == 0x80 { end--; } detail.resize(end); detail.append("\n[truncated]"); }
    fail(str("filesystem-site command failed (status ", status, "): ", detail));
}
fn reject_symlink_segments(path: const u8[:]) {
    if path.len == 0 || path[0] != '/' { fail("path must be absolute"); }
    var i: i64 = 1; while i <= path.len { if i == path.len || path[i] == '/' { if gandr_is_symlink(path[..i], i) != 0 { fail(str("symlink path segment is not allowed: ", path)); } } i++; }
}
fn inside(path: const u8[:]) -> bool { return path.len > 0 && path[0] != '/' && find(path, "\\") < 0 && find(path, "..") < 0; }
fn absolute(relative: const u8[:]) -> u8[>..] {
    // Route discovery emits canonical absolute source paths.  Accept those
    // only when they remain inside the declared project; author-facing
    // arguments stay relative so they cannot escape through `..`.
    if relative.len > 0 && relative[0] == '/' {
        if relative != root && !(relative.len > root.len && relative[0..root.len] == root && relative[root.len] == '/') { fail("absolute path escapes PROJECT_ROOT"); }
        var path: u8[>..] = []; path.append(relative); return path;
    }
    if !inside(relative) { fail("project paths must be relative and cannot contain .."); } var path: u8[>..] = []; format(path, root, "/", relative); return path;
}
fn read_text(path: const u8[:]) -> gs::Text { var bytes: u8[>..] = []; if !read_file(path, bytes) { fail(str("cannot read ", path)); } return gs::store(bytes); }
fn digest_file(path: const u8[:]) -> gs::Text { var bytes: u8[>..] = []; if !read_file(path, bytes) { fail(str("cannot read cache input ", path)); } return gs::store(build_hash::hex(bytes)); }
fn dependency_digest(path: const u8[:]) -> gs::Text {
    for entry in dependency_digests { if gs::eq(entry.path, path) { return entry.digest; } }
    let saved_path = gs::store(path); let digest = digest_file(gs::view(saved_path));
    dependency_digests.push(DependencyDigest { path: saved_path, digest: digest }); return digest;
}
fn verify_dependency_digests() {
    for entry in dependency_digests {
        let current = digest_file(gs::view(entry.path));
        if !gs::eq(current, gs::view(entry.digest)) { fail(str("shared dependency changed during build: ", gs::view(entry.path))); }
    }
}
fn dependency_tree_fingerprint(path: const u8[:]) -> gs::Text {
    for entry in dependency_trees { if gs::eq(entry.path, path) { return entry.fingerprint; } }
    let saved_path = gs::store(path); var bytes: u8[>..] = []; tree_fingerprint(gs::view(saved_path), bytes, 0, true);
    let fingerprint = gs::store(bytes); dependency_trees.push(DependencyTree { path: saved_path, fingerprint: fingerprint }); return fingerprint;
}
fn verify_dependency_trees() {
    for entry in dependency_trees {
        var bytes: u8[>..] = []; tree_fingerprint(gs::view(entry.path), bytes);
        if bytes != gs::view(entry.fingerprint) { fail(str("shared dependency package changed during build: ", gs::view(entry.path))); }
    }
}
fn route_input_fingerprint(item: json::Node?, out: u8[>..]&) {
    let file = member_text(item, "file");
    var source = absolute(gs::view(file)); reject_symlink_segments(source); out.append("route:"); out.append(source); out.push(':'); out.append(gs::view(digest_file(source))); out.push('\n');
    let layouts = json::member(item, "layouts"); if layouts { var layout = layouts.first; while layout { let raw, ok = json::as_string(layout); if !ok || raw.len == 0 { fail("route layout must be a nonempty path"); } var path = absolute(raw); reject_symlink_segments(path); if !file_exists(path) { fail(str("route layout does not exist: ", path)); } out.append("layout:"); out.append(path); out.push(':'); out.append(gs::view(digest_file(path))); out.push('\n'); layout .= layout.next; } }
    for input in route_source_inputs(item) {
        out.append("source-input:"); out.append(gs::view(input)); out.push(':');
        out.append(gs::view(digest_file(gs::view(input)))); out.push('\n');
    }
}
struct FingerprintEntry { path: gs::Text, name: gs::Text = gs::Text {}, depth: i64 = 0, kind: i32 = 0 }
fn tree_fingerprint(path: const u8[:], out: u8[>..]&, depth: i64 = 0, memoize_dependencies: bool = false) {
    var stack: FingerprintEntry[>..] = []; stack.push(FingerprintEntry { path: gs::store(path), depth: depth });
    while stack.len > 0 {
        let entry = stack[stack.len - 1]; stack.resize(stack.len - 1);
        if entry.kind == 2 { out.append("}\n"); continue; }
        var file: u8[>..] = []; file.append(gs::view(entry.path));
        if entry.depth > 32 { fail("cache input nesting exceeds32levels"); }
        if entry.kind == 1 { out.append(gs::view(entry.name)); out.push(':'); if is_dir(file) { out.append("directory{\n"); stack.push(FingerprintEntry { path: entry.path, kind: 2 }); stack.push(FingerprintEntry { path: entry.path, depth: entry.depth + 1 }); } else { out.append(gs::view(if memoize_dependencies { dependency_digest(file) } else { digest_file(file) })); out.push('\n'); } continue; }
        if !is_dir(file) { out.append(gs::view(if memoize_dependencies { dependency_digest(file) } else { digest_file(file) })); continue; }
        var names:    u8[>..]               = []; if !list_dir(file, names) { fail(str("cannot enumerate cache input ", file)); }
        var children: FingerprintEntry[>..] = []; var at: i64 = 0;
        while at < names.len { let start = at; while at < names.len && names[at] != '\n' { at++; } let name = names[start..at]; at++; if name.len == 0 || name[0] == '.' { continue; } children.push(FingerprintEntry { path: gs::store(str(file, "/", name)), name: gs::store(name), depth: entry.depth, kind: 1 }); }
        var index = children.len; while index > 0 { index--; stack.push(children[index]); }
    }
}
fn dependency_fingerprint(root_node: json::Node?, out: u8[>..]&) {
    let deps = json::member(root_node, "dependencies"); if !deps || !deps.first { fail("generated dependency identity is missing"); } var item = deps.first; while item { let path, ok = json::as_string(json::member(item, "path")); let expected, hash_ok = json::as_string(json::member(item, "sha256")); if !ok || !hash_ok || path.len == 0 || path[0] != '/' || !file_exists(path) { fail("invalid generated dependency identity"); } let actual = dependency_digest(path); if gs::view(actual) != expected { fail(str("dependency changed before Wasm cache key: ", path)); } out.append(path); out.push(':'); out.append(gs::view(actual)); out.push('\n'); item .= item.next; }
    let packages = json::member(root_node, "goosePackages"); if packages { var package = packages.first; while package { let path, ok = json::as_string(json::member(package, "path")); if !ok || path.len == 0 || path[0] != '/' || !is_dir(path) { fail("invalid generated Goose package identity"); } out.append("package:"); out.append(path); out.push(':'); out.append(gs::view(dependency_tree_fingerprint(path))); out.push('\n'); package .= package.next; } }
}
// Matched generated browser bindings are distribution/build assets, not
// authored project imports. Only ref-enabled routes stage or hash this closure.
var binding_identity: gs::Text;
fn stage_ref_bindings(directory: const u8[:]) -> gs::Text {
    let raw = read_text(str(directory, "/manifest.json")); var nodes: json::Node[>..] = []; var scratch: u8[>..] = [];
    let doc, error = json::parse(gs::view(raw), nodes, scratch); if error.len > 0 { fail("invalid route manifest while staging browser bindings"); }
    let refs = json::member(doc, "browserRefs"); if !refs || !refs.first { return gs::Text {}; }
    let source = env_required("GANDR_BROWSER_BINDINGS"); if source.len == 0 || source[0] != '/' { fail("GANDR_BROWSER_BINDINGS must be an absolute generated asset directory"); }
    reject_symlink_segments(source); var identity: u8[>..] = []; identity.append("ref-bindings-v1\n");
    for name in ["browser.goose", "browser_runtime.goose", "browser-host.js", "bindings.js", "manifest.json"] {
        let path = str(source, "/", name); reject_symlink_segments(path); var bytes: u8[>..] = [];
        if read_file(path, 0, 262145, bytes) < 0 || bytes.len > 262144 { fail(str("cannot read bounded generated binding asset: ", name)); }
        identity.append(name); identity.push(':'); identity.append(build_hash::hex(bytes)); identity.push('\n');
        let staged_name = if name == "manifest.json" { "browser-bindings-manifest.json" } else { name };
        if !write_changed(str(directory, "/", staged_name), bytes) { fail("cannot stage route browser binding asset"); }
        if name == "bindings.js" || name == "browser-host.js" { if !write_changed(str(out, "/", name), bytes) { fail("cannot stage host browser binding asset"); } }
    }
    let hash = gs::store(build_hash::hex(identity));
    if binding_identity.len > 0 && !gs::same(binding_identity, hash) { fail("browser binding assets changed during the route build"); }
    binding_identity = hash; return hash;
}
fn wasm_cache_key(module: const u8[:], manifest: const u8[:], client: const u8[:], model: const u8[:], deps: const u8[:]) -> gs::Text {
    var data: u8[>..] = []; data.append("site-wasm-cache-v2\nmodule:"); data.append(module); data.append("\nmanifest:"); data.append(gs::view(digest_file(manifest))); data.append("\nclient:"); data.append(gs::view(digest_file(client))); data.append("\nmodel:"); data.append(gs::view(digest_file(model))); data.append("\ndependencies:\n"); data.append(deps); let wasm = env_required("GANDR_WASM"); let stdlib = env_required("GANDR_WASM_STDLIB"); data.append("wasm-tool:"); data.append(wasm); data.append(":"); data.append(gs::view(wasm_identity)); data.append("\nstdlib:"); data.append(stdlib); data.append(":"); data.append(gs::view(wasm_std_identity)); data.append("\nflags:-O2--wasm-max-pages-256\n"); return gs::store(build_hash::hex(data));
}
fn cache_valid(cache: const u8[:], key: const u8[:], asset: const u8[:], verified_digest: gs::Text = gs::Text {}) -> bool { if !file_exists(cache) || !file_exists(asset) { return false; } var text: u8[>..] = []; if !read_file(cache, text) { return false; } let digest = if verified_digest.len > 0 { verified_digest } else { digest_file(asset) }; var expected: u8[>..] = []; format(expected, "key=", key, "\noutput=", gs::view(digest), "\n"); return text == expected; }
fn member_text(node: json::Node?, key: const u8[:]) -> gs::Text { let value = json::member(node, key); let text, ok = json::as_string(value); if !ok || text.len == 0 { fail(str("route plan field is missing: ", key)); } return gs::store(text); }
fn mkdir(path: const u8[:]) { var c: u8[>..] = []; c.append("mkdir -p "); quote(c, path); command(c); }
fn copy_if_present(source: const u8[:], target: const u8[:]) {
    if !file_exists(source) { return; }
    var bytes: u8[>..] = []; if !read_file(source, bytes) || !write_changed(target, bytes) { fail(str("cannot publish asset ", source)); }
}
fn suffix(path: const u8[:], value: const u8[:]) -> bool { return path.len >= value.len && path[path.len - value.len..] == value; }
fn public_mime(path: const u8[:]) -> i64 {
    if suffix(path, ".txt") { return 0; } if suffix(path, ".wasm") { return 3; }
    if suffix(path, ".html") { return 1; } if suffix(path, ".css") { return 4; }
    if suffix(path, ".js") { return 2; } if suffix(path, ".json") { return 6; }
    if suffix(path, ".png") { return 7; } if suffix(path, ".jpg") || suffix(path, ".jpeg") { return 8; }
    if suffix(path, ".svg") { return 9; } if suffix(path, ".gif") { return 10; }
    if suffix(path, ".ico") { return 11; } if suffix(path, ".woff2") { return 12; }
    if suffix(path, ".xml") { return 13; }
    return 5;
}
fn public_reserved(path: const u8[:], plan: json::Node?) -> bool {
    if path == "/" || suffix(path, "/index.html") { return true; }
    for reserved in ["/bindings.js", "/browser-host.js", "/_pages/bindings.js", "/_pages/browser-host.js", "/health", "/app.css", "/application-bridge.js", "/app.wasm", "/hosting.json"] { if path == reserved { return true; } }
    for prefix in ["/vendor", "/__gandr_dev", "/_pages"] { if path == prefix || (starts_with(path, prefix) && path.len > prefix.len && path[prefix.len] == '/') { return true; } }
    var route = plan; if route { let routes = json::member(route, "routes"); if routes { var item = routes.first; while item { let known, ok = json::as_string(json::member(item, "path")); if ok && known == path { return true; } item .= item.next; } } }
    return false;
}
fn public_name_ok(name: const u8[:]) -> bool { if name.len == 0 || name == "." || name == ".." { return false; } for c in name { if !((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.') { return false; } } return true; }
fn discover_public(directory: const u8[:], prefix: const u8[:], plan: json::Node?) {
    var queue: u8[>..] = []; format(queue, "0\t", directory, "\t", prefix, "\n"); var cursor: i64 = 0;
    while cursor < queue.len {
        let record_start = cursor; while cursor < queue.len && queue[cursor] != '\n' { cursor++; } let record = queue[record_start..cursor]; cursor++;
        let first = find(record, "\t"); let second = find(record[first + 1..], "\t") + first + 1; let depth, depth_ok = parse_int(record[..first]); if !depth_ok || depth > 32 { fail("public asset nesting exceeds 32 levels"); } let current = record[first + 1..second]; let current_prefix = record[second + 1..];
        var names: u8[>..] = []; if !list_dir(current, names) { fail(str("cannot enumerate public directory ", current)); }
        var at: i64 = 0; while at < names.len {
            let start = at; while at < names.len && names[at] != '\n' { at++; } let name = names[start..at]; at++;
            if name.len == 0 { continue; } if !public_name_ok(name) { fail("invalid public asset name"); }
            var source:   u8[>..] = []; format(source, current, "/", name); reject_symlink_segments(source);
            var relative: u8[>..] = []; if current_prefix.len > 0 { format(relative, current_prefix, "/", name); } else { relative.append(name); }
            if is_dir(source) { var next: u8[>..] = []; format(next, depth + 1, "\t", source, "\t", relative, "\n"); queue.append(next); continue; }
            if !file_exists(source) { fail(str("public asset is not a regular file: ", relative)); }
            var bytes: u8[>..] = []; if read_file(source, 0, 262145, bytes) < 0 { fail(str("cannot read public asset: ", source)); }
            if bytes.len > 262144 { fail(str("public asset exceeds 256 KiB: ", relative)); }
            public_total += bytes.len; if public_total > 4194304 { fail("public assets exceed 4 MiB total"); }
            public_count++; if public_count > 128 { fail("public asset count exceeds 128 files"); }
            var url:    u8[>..] = []; format(url, "/", relative); if public_reserved(url, plan) { fail(str("public asset collides with a reserved or route path: ", url)); }
            var target: u8[>..] = []; format(target, out, "/public-assets-staging/", relative); var last: i64 = 0; var i: i64 = 0; while i < target.len { if target[i] == '/' { last = i; } i++; } var parent = target[..last]; if !is_dir(parent) { mkdir(parent); }
            if !write_file_atomic(target, bytes) { fail(str("cannot stage public asset: ", relative)); }
            var hash = build_hash::hex(bytes); var second: u8[>..] = []; if read_file(source, 0, 262145, second) < 0 || build_hash::hex(second) != hash { fail(str("public asset changed during capture: ", relative)); }
            public_paths.append(url); public_paths.push('\n'); public_hashes.append(hash); public_hashes.push('\n'); var mime_line: u8[>..] = []; format(mime_line, public_mime(relative), "\n"); public_mimes.append(mime_line);
        }
    }
}
fn emit_public_module() {
    var identity_input: u8[>..] = []; identity_input.append(public_paths); identity_input.append(public_hashes); var identity = build_hash::hex(identity_input); public_prefix.clear(); format(public_prefix, "public-assets/", identity, "/"); var final_dir: u8[>..] = []; format(final_dir, out, "/", public_prefix[..public_prefix.len - 1]); var parent: u8[>..] = []; format(parent, out, "/public-assets"); if !is_dir(parent) { mkdir(parent); } if !is_dir(final_dir) && !rename_file(str(out, "/public-assets-staging"), final_dir) { fail("cannot publish immutable public asset capture"); }
    var module:         u8[>..] = []; module.append("// Generated fixed public asset table. Do not edit.\nnamespace public_assets;\nimport std;\nimport os;\n");
    format(module, "fn count() -> i64 { return ", public_count, "; }\nfn path(index:i64) -> const u8[:] {\n");
    var at: i64 = 0; var line: i64 = 0; while at < public_paths.len { let start = at; while at < public_paths.len && public_paths[at] != '\n' { at++; } format(module, "    if index==", line, " { return ", gs::view(gs::quoted(gs::store(public_paths[start..at]))), "; }\n"); line++; at++; }
    module.append("    return \"\";\n}\nfn mime(index:i64) -> i64 {\n"); at = 0; line = 0; while at < public_mimes.len { let start = at; while at < public_mimes.len && public_mimes[at] != '\n' { at++; } format(module, "    if index==", line, " { return ", public_mimes[start..at], "; }\n"); line++; at++; } module.append("    return 5;\n}\nfn expected(index:i64) -> const u8[:] {\n"); at = 0; line = 0; while at < public_hashes.len { let start = at; while at < public_hashes.len && public_hashes[at] != '\n' { at++; } format(module, "    if index==", line, " { return ", gs::view(gs::quoted(gs::store(public_hashes[start..at]))), "; }\n"); line++; at++; } module.append("    return \"\";\n}\nfn read(index:i64, out:u8[>..]&) -> bool {\n"); at = 0; line = 0; while at < public_paths.len { let start = at; while at < public_paths.len && public_paths[at] != '\n' { at++; } format(module, "    if index==", line, " { return read_file(\"", public_prefix, public_paths[start + 1..at], "\", out); }\n"); line++; at++; } module.append("    return false;\n}\n");
    if !write_changed(str(out, "/public_assets.goose"), module) { fail("cannot publish public asset table"); }
}
fn write_changed(path: const u8[:], text: const u8[:]) -> bool { var old: u8[>..] = []; if read_file(path, old) && old == text { return true; } return write_file_atomic(path, text); }
fn write_forwarding(module: const u8[:]) { var path: u8[>..] = []; format(path, out, "/", module, ".goose"); var text: u8[>..] = []; format(text, "// Generated route model import.\nimport .", module, ".", module, ";\n"); if !write_changed(path, text) { fail("cannot write route forwarding module"); } }
fn write_check_root(module: const u8[:], directory: const u8[:]) -> u8[>..] {
    var manifest: u8[>..]         = []; format(manifest, directory, "/manifest.json");
    var raw:      u8[>..]         = []; if !read_file(manifest, raw) { fail("cannot read route manifest for Goose check root"); }
    var nodes:    json::Node[>..] = []; var scratch: u8[>..] = [];
    let document, parse_error = json::parse(raw, nodes, scratch); if parse_error.len > 0 { fail("invalid route manifest for Goose check root"); }
    var check: u8[>..] = [];
    let packages = json::member(document, "goosePackages");
    if packages { var item = packages.first; while item {
        let name, name_ok = json::as_string(json::member(item, "name"));
        let path, path_ok = json::as_string(json::member(item, "path"));
        if !name_ok || !path_ok || name.len == 0 || path.len == 0 || path[0] != '/' || !is_dir(path) { fail("invalid generated Goose package identity in check root"); }
        format(check, "import ", name, " from \"", path, "\";\n"); item .= item.next;
    } }
    var forward: u8[>..] = []; let forward_path = str(out, "/", module, ".goose"); if !read_file(forward_path, forward) { fail("missing generated route forwarder for Goose check root"); }
    check.append(forward);
    let check_path = str(out, "/", module, "-check.goose"); if !write_file_atomic(check_path, check) { fail("cannot write generated Goose check root"); }
    return check_path;
}
// Per-route GSX reuse complements the existing per-page Wasm cache. Both
// source content and generated output bytes participate, never timestamps.
fn gsx_key(item: json::Node?, directory: const u8[:]) -> gs::Text {
    var data:     u8[>..] = []; data.append("site-gsx-cache-v1\n"); route_input_fingerprint(item, data);
    var includes: u8[>..] = []; route_includes(item, includes); var at: i64 = 0;
    while at < includes.len { let start = at; while at < includes.len && includes[at] != '\n' { at++; } let file = includes[start..at]; at++; data.append(file); data.append(gs::view(dependency_digest(file))); }
    let authored_file = gs::view(member_text(item, "file")); if suffix(authored_file, ".md") { data.append(gs::view(digest_file(content_links))); }
    data.append(gs::view(dependency_digest(shared))); let compiler = env_required("GANDR_GSXC"); data.append(compiler); data.append(gs::view(compiler_identity));
    var raw: u8[>..] = [];
    if read_file(str(directory, "/manifest.json"), raw) {
        var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let doc, error = json::parse(raw, nodes, scratch);
        if error.len == 0 { let dependencies = json::member(doc, "dependencies"); if dependencies { var dependency = dependencies.first; while dependency {
            let path, ok = json::as_string(json::member(dependency, "path")); if ok { data.append(path); if file_exists(path) { data.append(gs::view(dependency_digest(path))); } else { data.append("missing"); } }
            dependency .= dependency.next;
        } }
            if error.len == 0 { let packages = json::member(doc, "goosePackages"); if packages { var package = packages.first; while package {
                let path, ok = json::as_string(json::member(package, "path")); if ok { data.append(path); if is_dir(path) { data.append(gs::view(dependency_tree_fingerprint(path))); } else { data.append("missing"); } } package .= package.next;
            } } }
        }
    }
    return gs::store(build_hash::hex(data));
}
fn gsx_outputs(directory: const u8[:], module: const u8[:]) -> gs::Text {
    var data: u8[>..] = [];
    for name in ["client.goose", "manifest.json"] { var bytes: u8[>..] = []; if !read_file(str(directory, "/", name), bytes) { return gs::store("missing"); } data.append(build_hash::hex(bytes)); }
    var model: u8[>..] = []; if !read_file(str(directory, "/", module, ".goose"), model) { return gs::store("missing"); } data.append(build_hash::hex(model)); return gs::store(build_hash::hex(data));
}
fn compiler_argument(command: u8[>..]&, request: u8[>..]&, value: const u8[:]) {
    command.push(' '); quote(command, value); request.push(','); json::format_string(request, value);
}
fn compile_route(item: json::Node?) {
    let file = member_text(item, "file"); let module = member_text(item, "module"); let layouts = json::member(item, "layouts");
    let source = absolute(gs::view(file)); reject_symlink_segments(source); var directory: u8[>..] = []; format(directory, out, "/", gs::view(module)); mkdir(directory);
    var before: u8[>..] = []; route_input_fingerprint(item, before);
    let gsxc = env_required("GANDR_GSXC");
    let marker = str(directory, "/gsx-cache.txt"); var prior: u8[>..] = []; let key = gsx_key(item, directory);
    let outputs = gsx_outputs(directory, gs::view(module)); var expected: u8[>..] = []; format(expected, gs::view(key), "\n", gs::view(outputs), "\n");
    // Source launchers can conceal a changing compiler behind unchanged script
    // bytes; cache only the native executable supplied by normal app builds.
    let native_compiler = compiler_is_native;
    let reused = !check_mode && native_compiler && gs::view(outputs) != "missing" && read_file(marker, prior) && prior == expected;
    if reused { write_forwarding(gs::view(module)); build_report.append("gsx reused "); build_report.append(gs::view(module)); build_report.push('\n'); return; }
    let shared_before = digest_file(shared); let compiler_before = compiler_identity;
    var c:       u8[>..] = []; quote(c, gsxc);
    var request: u8[>..] = []; request.append("[\"gsxc\"");
    compiler_argument(c, request, source); compiler_argument(c, request, "--include"); compiler_argument(c, request, shared);
    var includes: u8[>..] = []; route_includes(item, includes); var at: i64 = 0;
    while at < includes.len { let start = at; while at < includes.len && includes[at] != '\n' { at++; } let file = includes[start..at]; at++; compiler_argument(c, request, "--include"); compiler_argument(c, request, file); }
    for input in route_source_inputs(item) { compiler_argument(c, request, "--source-input"); compiler_argument(c, request, gs::view(input)); }
    if suffix(source, ".md") { compiler_argument(c, request, "--content-routes"); compiler_argument(c, request, content_links); }
    if layouts { var layout = layouts.first; while layout { let raw, ok = json::as_string(layout); if !ok || raw.len == 0 { fail("route layout must be a nonempty path"); } var path = absolute(raw); reject_symlink_segments(path); compiler_argument(c, request, "--layout"); compiler_argument(c, request, path); layout .= layout.next; } }
    for value in ["--root", "Page", "--namespace", gs::view(module), "--out", directory] { compiler_argument(c, request, value); }
    if json_check { compiler_argument(c, request, "--diagnostics"); compiler_argument(c, request, "json"); }
    request.push(']');
    var mode: u8[>..] = []; env("GANDR_COMPILER_MODE", mode);
    if compiler_is_native && mode != "process" && !json_check {
        if gandr_compiler_start(gsxc) != 1 { fail("cannot start resident GSX compiler"); }
        var bytes: u8[4096] = [0; 4096]; let n = gandr_compiler_request(request, bytes);
        if n < 0 { fail("resident GSX compiler connection failed; restart development watch"); }
        var nodes: json::Node[>..] = []; var scratch: u8[>..] = [];
        let result, error = json::parse(bytes[..n], nodes, scratch);
        let status, valid = json::as_i64(json::member(result, "status"));
        let hash, hash_ok = json::as_string(json::member(result, "compilerSha256"));
        if error.len > 0 || !valid || status != 0 { fail("resident GSX compilation failed; previous published build is retained"); }
        if !hash_ok || hash != gs::view(compiler_identity) { fail("resident GSX compiler identity changed; restart development watch"); }
        build_report.append("compiler "); build_report.append(bytes[..n]); build_report.push('\n');
    } else { command(c, true); }
    var after:        u8[>..] = []; route_input_fingerprint(item, after); if gs::view(digest_file(shared)) != gs::view(shared_before) || gs::view(compiler_identity) != gs::view(compiler_before) { fail("shared input or compiler changed during GSX compilation"); } if before != after { fail(str("route source or layout changed during compilation: ", gs::view(file))); }
    var input_marker: u8[>..] = []; format(input_marker, directory, "/route-inputs.txt"); if !write_file_atomic(input_marker, before) { fail("cannot publish route input marker"); } write_forwarding(gs::view(module));
    var cache_body:   u8[>..] = []; format(cache_body, gs::view(gsx_key(item, directory)), "\n", gs::view(gsx_outputs(directory, gs::view(module))), "\n"); if !write_file_atomic(marker, cache_body) { fail("cannot publish GSX cache marker"); }
    build_report.append("gsx built "); build_report.append(gs::view(module)); build_report.push('\n');
    if check_mode {
        let binding_hash = stage_ref_bindings(directory);
        let goose = env_required("GANDR_GOOSE"); let stdlib = env_required("GANDR_NATIVE_STDLIB");
        let check_root = write_check_root(gs::view(module), directory); var verify: u8[>..] = []; quote(verify, goose); verify.append(" check "); quote(verify, check_root); verify.append(" --stdlib "); quote(verify, stdlib); command(verify);
        var client: u8[>..] = []; format(client, directory, "/client.goose"); if file_exists(client) { verify.clear(); quote(verify, goose); verify.append(" check "); quote(verify, client); verify.append(" --stdlib "); quote(verify, stdlib); command(verify); }
    }
}
fn compile_wasm(item: json::Node?) {
    let module = member_text(item, "module"); var manifest: u8[>..] = []; format(manifest, out, "/", gs::view(module), "/manifest.json"); let doc = read_text(manifest); var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let root_node, error = json::parse(gs::view(doc), nodes, scratch); if error.len > 0 { fail("invalid compiled route manifest"); }
    let events = json::member(root_node, "events"); let effects = json::member(root_node, "effects"); if (!events || !events.first) && (!effects || !effects.first) { return; }
    var client: u8[>..] = []; format(client, out, "/", gs::view(module), "/client.goose"); var model: u8[>..] = []; format(model, out, "/", gs::view(module), "/", gs::view(module), ".goose"); var asset: u8[>..] = []; format(asset, public, "/", gs::view(module), ".wasm"); var cache: u8[>..] = []; format(cache, out, "/", gs::view(module), "/build-cache.txt"); var route_marker: u8[>..] = []; format(route_marker, out, "/", gs::view(module), "/route-inputs.txt"); var route_before: u8[>..] = []; if !read_file(route_marker, route_before) { fail("missing compiled route input marker"); } var route_current: u8[>..] = []; route_input_fingerprint(item, route_current); if route_before != route_current { fail(str("route source or layout changed after compilation: ", gs::view(member_text(item, "file")))); } var goose_deps: u8[>..] = []; dependency_fingerprint(root_node, goose_deps); var deps: u8[>..] = []; deps.append(goose_deps); deps.append(route_current); let binding_directory = str(out, "/", gs::view(module)); let binding_before = stage_ref_bindings(binding_directory); deps.append(gs::view(binding_before)); let key = wasm_cache_key(gs::view(module), manifest, client, model, deps); if cache_valid(cache, gs::view(key), asset) { build_report.append("reused:"); build_report.append(gs::view(module)); build_report.push('\n'); return; } let wasm = env_required("GANDR_WASM"); let stdlib = env_required("GANDR_WASM_STDLIB"); var c: u8[>..] = []; quote(c, wasm); c.push(' '); quote(c, client); c.append(" --stdlib "); quote(c, stdlib); c.append(" -O2 --wasm-max-pages 256 -o "); quote(c, asset); command(c); var after: u8[>..] = []; dependency_fingerprint(root_node, after); var route_after: u8[>..] = []; route_input_fingerprint(item, route_after); if after != goose_deps || route_after != route_current { fail("Wasm inputs changed during compilation; cache marker withheld"); } var after_deps: u8[>..] = []; after_deps.append(after); after_deps.append(route_after); let binding_after = stage_ref_bindings(binding_directory); after_deps.append(gs::view(binding_after)); let after_key = wasm_cache_key(gs::view(module), manifest, client, model, after_deps); if gs::view(after_key) != gs::view(key) { fail(str("Wasm tool or generated input changed during compilation; cache marker withheld for ", gs::view(module), " key=", gs::view(key), " after=", gs::view(after_key))); } var marker: u8[>..] = []; format(marker, "key=", gs::view(key), "\noutput=", gs::view(digest_file(asset)), "\n"); if !write_file_atomic(cache, marker) { fail("cannot publish Wasm cache marker"); } build_report.append("built:"); build_report.append(gs::view(module)); build_report.push('\n');
}
// Selection is executable Goose configuration; this is its internal build output.
fn replace_all(source: const u8[:], needle: const u8[:], replacement: const u8[:]) -> u8[>..] {
    var out: u8[>..] = []; var at: i64 = 0;
    loop {
        let offset = find(source[at..], needle);
        if offset < 0 { out.append(source[at..]); break; }
        let found = at + offset; out.append(source[at..found]); out.append(replacement); at = found + needle.len;
    }
    return out;
}

// Development route libraries use the same generated model and complete
// imported Goose package closure as the normal combined native build.
fn demand_selected(item: json::Node?) -> bool {
    var mode:   u8[>..] = []; if check_mode || !native_modules() || !env("GANDR_DEV_DEMAND", mode) || mode != "1" { return true; }
    var target: u8[>..] = []; env("GANDR_DEMAND_ROUTE", target);
    return gs::eq(member_text(item, "path"), target);
}
fn native_modules() -> bool { var flag: u8[>..] = []; return env("GANDR_WATCH", flag) && flag == "1"; }

// Reuse upstream's separate runtime object only for the simple native-tool
// contract we can reproduce exactly. Packages and customized toolchains retain
// Goose's complete build driver; shared GSX still rejects native sidecars.
fn private_runtime_eligible(document: json::Node?) -> bool {
    let packages = json::member(document, "goosePackages"); if !packages || packages.first { return false; }
    match packages.val { Arr => {}, _ => { return false; } }
    let refs = json::member(document, "browserRefs"); if refs && refs.first { return false; }
    let cc = env_required("GANDR_CC");
    if !(ends_with(cc, "/gcc") || ends_with(cc, "/clang") || ends_with(cc, "/cc")) { return false; }
    var home: u8[>..] = []; if !env("GOOSE_HOME", home) || home.len == 0 || file_exists(str(home, "/config")) { return false; }
    for name in ["GOOSE_CC", "CFLAGS", "LDFLAGS"] { var value: u8[>..] = []; if env(name, value) && value.len > 0 { return false; } }
    return true;
}
fn native_trace(label: const u8[:], started: i64) {
    var flag: u8[>..] = []; if env("GANDR_TRACE_BUILD", flag) && flag == "1" { write_stderr(str("Gandr native timing: ", label, " ", gandr_clock_us() - started, " us\n")); }
}
var private_runtime_path:   gs::Text;
var private_runtime_digest: gs::Text;
fn private_runtime_object() -> gs::Text {
    if private_runtime_path.len > 0 { return private_runtime_path; }
    let started = gandr_clock_us();
    var key: u8[>..] = []; key.append("gandr-private-runtime-v1:-O0:-g:-fPIC:-fvisibility=hidden\n");
    for index in [0, 2] { key.append(gs::view(native_tools[index].path)); key.append(gs::view(native_tools[index].fingerprint)); }
    key.append(gs::view(native_environment)); let identity = build_hash::hex(key);
    let folder = str(out, "/native-runtime/", identity); mkdir(str(out, "/native-runtime")); mkdir(folder); reject_symlink_segments(folder);
    let object = str(folder, "/runtime.o"); let cache = str(folder, "/cache"); reject_symlink_segments(object); reject_symlink_segments(cache);
    var known = if file_exists(object) { digest_file(object) } else { gs::Text {} };
    if !cache_valid(cache, identity, object, known) {
        let source = str(folder, "/runtime.c"); reject_symlink_segments(source);
        var emit: u8[>..] = []; quote(emit, env_required("GANDR_GOOSE")); emit.append(" --emit-runtime "); quote(emit, source); command(emit);
        let source_before = digest_file(source);
        let candidate = str(folder, "/runtime-", gandr_clock_us(), ".o");
        var compile: u8[>..] = []; quote(compile, env_required("GANDR_CC")); compile.append(" -O0 -g -fPIC -fvisibility=hidden -c "); quote(compile, source); compile.append(" -o "); quote(compile, candidate); command(compile);
        if !gs::eq(source_before, gs::view(digest_file(source))) { fail("private native runtime source changed during compilation"); }
        let digest = digest_file(candidate);
        if !rename_file(candidate, object) || !write_changed(cache, str("key=", identity, "\noutput=", gs::view(digest), "\n")) { fail("cannot publish private native runtime object"); }
        known = digest;
        build_report.append("native runtime built\n");
    } else { build_report.append("native runtime reused\n"); }
    private_runtime_path = gs::store(object); private_runtime_digest = known; native_trace("runtime-object", started); return private_runtime_path;
}
fn compile_private_runtime_page(entry: const u8[:], library: const u8[:], folder: const u8[:]) {
    let object = private_runtime_object(); let before = digest_file(gs::view(object));
    if !gs::same(before, private_runtime_digest) { fail("private native runtime object changed during build"); }
    let c = str(folder, "/page.c"); let header = str(folder, "/page.h");
    let emitted = gandr_clock_us();
    var emit: u8[>..] = []; quote(emit, env_required("GANDR_GOOSE")); emit.append(" --debug --header "); quote(emit, header); emit.append(" --stdlib "); quote(emit, env_required("GANDR_NATIVE_STDLIB")); emit.append(" -o "); quote(emit, c); emit.push(' '); quote(emit, entry); command(emit); native_trace("page-c", emitted);
    let compiled = gandr_clock_us();
    // Hidden runtime definitions bind inside each image: the object is reused
    // at build time, never shared as live state across module generations.
    var link: u8[>..] = []; quote(link, env_required("GANDR_CC")); link.append(" -O0 -g -fPIC -shared -Wl,-z,defs "); quote(link, c); link.push(' '); quote(link, gs::view(object)); link.append(" -o "); quote(link, library); link.append(" -lm -pthread -ldl"); command(link); native_trace("page-compile-link", compiled);
    if !gs::eq(before, gs::view(digest_file(gs::view(object)))) { fail("private native runtime object changed during build"); }
}
fn compile_native_module(item: json::Node?) {
    let module = gs::view(member_text(item, "module")); let directory = str(out, "/", module);
    let manifest = str(directory, "/manifest.json"); let raw = read_text(manifest);
    var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let doc, error = json::parse(gs::view(raw), nodes, scratch);
    if error.len > 0 { fail("invalid route native manifest"); }
    let private_runtime = private_runtime_eligible(doc);
    let repo = env_required("GANDR_REPO_ROOT"); let template_path = str(repo, "/packages/server/development/modules/page.goose.in");
    let template = read_text(template_path); let goose = env_required("GANDR_GOOSE"); let stdlib = env_required("GANDR_NATIVE_STDLIB"); let cc = env_required("GANDR_CC");
    var deps: u8[>..] = []; dependency_fingerprint(doc, deps); route_input_fingerprint(item, deps);
    let model_path = str(directory, "/", module, ".goose"); let model_digest = digest_file(model_path);
    let checker = env_required("GANDR_MODULE_CHECK");
    let browser_file = str(public, "/", module, ".wasm");
    let browser_digest = if file_exists(browser_file) { digest_file(browser_file) } else { gs::store("no-browser") };
    let schema_text = gs::view(member_text(doc, "schema")); let unsigned_schema, ok = parse_uint(schema_text, 16); let schema = if unsigned_schema <= 9223372036854775807 { unsigned_schema as i64 } else { -1 - ((18446744073709551615 - unsigned_schema) as i64) }; if !ok { fail("invalid route schema"); }
    // A compact input identity avoids hashing the same complete SDK directory
    // listing for every already-published route. Runtime identities stay v2;
    // old snapshots acquire this additive receipt on their next publication.
    var inputs: u8[>..] = []; inputs.append(if private_runtime { "gandr-page-input-v2:private-runtime-v1\n" } else { "gandr-page-input-v1\n" });
    inputs.append(build_hash::hex(gs::view(template))); inputs.append(build_hash::hex(deps));
    inputs.append(model_path); inputs.append(gs::view(model_digest));
    for tool in native_tools { inputs.append(gs::view(tool.path)); inputs.append(gs::view(tool.identity)); }
    inputs.append(gs::view(native_environment_identity)); inputs.append(gs::view(browser_digest));
    let input_identity = build_hash::hex(inputs); let accepted = published_native_input(input_identity, schema);
    var identity: u8[64] = [0; 64]; var fast = false;
    if accepted >= 0 {
        let entry = published_native[accepted];
        if cache_valid(str(out, "/native-modules/", gs::view(entry.identity), "/cache"), gs::view(entry.identity), gs::view(entry.library), entry.digest) {
            let bytes = gs::view(entry.identity); for i in 64 { identity[i] = bytes[i]; } fast = true; native_input_reuses++;
        }
    }
    if !fast {
        var key_bytes: u8[>..] = []; key_bytes.append(if private_runtime { "gandr-page-module-v3:private-runtime-v1\n" } else { "gandr-page-module-v2\n" }); key_bytes.append(gs::view(template)); key_bytes.append(deps);
        key_bytes.append(model_path); key_bytes.append(gs::view(model_digest));
        for index in 3 { let tool = native_tools[index]; key_bytes.append(gs::view(tool.path)); key_bytes.append(gs::view(tool.fingerprint)); }
        key_bytes.append(gs::view(native_environment)); key_bytes.append(gs::view(native_tools[3].fingerprint)); key_bytes.append(gs::view(browser_digest));
        identity = build_hash::hex(key_bytes);
    }
    let folder = str(out, "/native-modules/", identity); mkdir(str(out, "/native-modules")); mkdir(folder);
    let library = str(folder, "/page.so"); let cache = str(folder, "/cache");
    // Reuse only the matching, already-published identity. Other candidates
    // retain full checksum validation, including caches from failed builds.
    var library_digest = published_native_digest(identity, library, schema);
    let published = library_digest.len > 0;
    if library_digest.len == 0 && file_exists(library) { library_digest = digest_file(library); }
    let reused = cache_valid(cache, identity, library, library_digest);
    if reused && published { published_native_reuses++; }
    if !reused {
        let check = write_check_root(module, directory); var check_bytes: u8[>..] = []; if !read_file(check, check_bytes) { fail("missing generated route import root"); }
        let forward = str("import .", module, ".", module, ";\n"); let imports = replace_all(check_bytes, forward, "");
        var fallback: u8[>..] = [];
        // Static metadata comes from discovery, including generated head output.
        var manifest_head = json::member(doc, "head"); let declared_title = json::member(manifest_head, "title");
        let title_value, title_ok = json::as_string(declared_title);
        if !title_ok { fallback.append("<title>"); fallback.append(gs::view(gs::html_escape(member_text(item, "title")))); fallback.append("</title>"); }
        var source: u8[>..] = []; source.append(gs::view(template));
        { let replacement = replace_all(source, "@IMPORTS@", imports); source = copy(replacement); } { let replacement = replace_all(source, "@MODEL@", module); source = copy(replacement); }
        { let replacement = replace_all(source, "@MODEL_DIRECTORY@", directory); source = copy(replacement); } { let replacement = replace_all(source, "@SCHEMA@", str(schema)); source = copy(replacement); } { let replacement = replace_all(source, "@IDENTITY@", identity); source = copy(replacement); }
        let events = json::member(doc, "events"); let effects = json::member(doc, "effects"); var interactive = false; if events && events.first { interactive = true; } if effects && effects.first { interactive = true; } { let replacement = replace_all(source, "@INTERACTIVE@", if interactive { "true" } else { "false" }); source = copy(replacement); }
        { let replacement = replace_all(source, "@FALLBACK@", gs::view(gs::quoted(gs::store(fallback)))); source = copy(replacement); }
        let entry = str(folder, "/page.goose"); if !write_changed(entry, source) { fail("cannot stage native route entry"); }
        if private_runtime { compile_private_runtime_page(entry, library, folder); }
        else {
            let started = gandr_clock_us();
            var command_line: u8[>..] = []; quote(command_line, goose); command_line.append(" build --debug --shared --stdlib "); quote(command_line, stdlib); command_line.append(" --cc "); quote(command_line, cc); command_line.append(" -o "); quote(command_line, library); command_line.push(' '); quote(command_line, entry); command(command_line); native_trace("standalone-page", started);
        }
        let validated = gandr_clock_us();
        var validation: u8[>..] = []; quote(validation, checker); validation.push(' '); quote(validation, library); validation.push(' '); quote(validation, identity); validation.push(' '); quote(validation, str(schema)); command(validation);
        native_trace("module-validation", validated);
        var after: u8[>..] = []; dependency_fingerprint(doc, after); route_input_fingerprint(item, after); if after != deps { fail("native route dependencies changed during build"); }
        library_digest = digest_file(library);
        var marker: u8[>..] = []; format(marker, "key=", identity, "\noutput=", gs::view(library_digest), "\n"); if !write_changed(cache, marker) { fail("cannot publish native route cache"); }
    }
    var metadata:  u8[>..] = []; metadata.append("{\"identity\":"); json::format_string(metadata, identity); format(metadata, ",\"schema\":", schema, ",\"library\":"); json::format_string(metadata, library); metadata.append(",\"sha256\":"); json::format_string(metadata, gs::view(library_digest));
    var wasm_hash: u8[>..] = [];
    if file_exists(browser_file) { wasm_hash.append(gs::view(digest_file(browser_file))); let asset = str(out, "/native-assets/", wasm_hash, ".wasm"); mkdir(str(out, "/native-assets")); var wasm_bytes: u8[>..] = []; if !read_file(browser_file, wasm_bytes) || !write_changed(asset, wasm_bytes) { fail("cannot retain versioned module Wasm"); } }
    metadata.append(",\"inputIdentity\":"); json::format_string(metadata, input_identity);
    metadata.append(",\"wasm\":"); json::format_string(metadata, wasm_hash); metadata.append("}\n"); if !write_changed(str(directory, "/native-module.json"), metadata) { fail("cannot publish native route identity"); }
    build_report.append(if reused { "native reused " } else { "native built " }); build_report.append(module); build_report.push('\n');
}
fn render_policy(list: json::Node?) {
    assert(list);
    var selected: u8[>..] = []; let file = str(root, "/build/gandr/render-selection");
    if file_exists(file) && !read_file(file, selected) { fail("cannot read prerender selection"); }
    var paths: gs::Text[>..] = []; var at: i64 = 0;
    while at < selected.len {
        let start = at; while at < selected.len && selected[at] != '\n' { at++; } let path = selected[start..at]; at++;
        if path.len == 0 { continue; }
        for known in paths { if gs::eq(known, path) || path == "*" || gs::eq(known, "*") { fail("duplicate or overlapping prerender selection"); } }
        var found = path == "*"; var route = list.first;
        while route { if gs::eq(member_text(route, "path"), path) { found = true; } route .= route.next; }
        if !found { fail(str("prerender URL is not a discovered route: ", path)); }
        paths.push(gs::store(path));
    }
    var policy: u8[>..] = []; policy.append("// Generated prerender policy. Do not edit.\nnamespace route_rendering;\nimport std;\n");
    format(policy, "fn configured() -> bool { ", paths.len > 0, " }\nfn selected(path:const u8[:]) -> bool {\n");
    for path in paths { if gs::eq(path, "*") { policy.append("return true;\n"); } else { format(policy, "if path==", gs::view(gs::quoted(path)), " {return true;}\n"); } }
    if paths.len != 1 || !gs::eq(paths[0], "*") { policy.append("return false;\n"); }
    policy.append("}\n"); format(policy, "fn identity() -> const u8[:] { return ", gs::view(gs::quoted(gs::store(build_hash::hex(policy)))), "; }\n");
    if !write_changed(str(out, "/rendering.goose"), policy) { fail("cannot write prerender policy"); }
}
fn main() {
    let argv = args(); if argv.len == 2 && (argv[1] == "--help" || argv[1] == "-h") { print("Usage: site-build PROJECT_ROOT ROUTES_DIR SHARED_FILE OUT_DIR PUBLIC_DIR\n       site-build --check PROJECT_ROOT ROUTES_DIR SHARED_FILE OUT_DIR PUBLIC_DIR"); exit(0); }
    var check:           bool    = false; var offset: i64 = 1; if argv.len > 1 && argv[1] == "--check" { check = true; offset = 2; } check_mode = check;
    var diagnostic_mode: u8[>..] = []; json_check = check && env("GANDR_CHECK_DIAGNOSTICS", diagnostic_mode) && diagnostic_mode == "json";
    if json_check { diagnostic_dir = env_required("GANDR_CHECK_CAPTURE"); if !starts_with(diagnostic_dir, "/tmp/gandr-check-") || !is_dir(diagnostic_dir) { fail("invalid site diagnostic directory"); } reject_symlink_segments(diagnostic_dir); }
    if argv.len < offset + 5 { write_stderr("Usage: site-build [--check] PROJECT_ROOT ROUTES_DIR SHARED_FILE OUT_DIR PUBLIC_DIR\n"); exit(2); }
    root.clear(); root.append(argv[offset]); if root.len == 0 || root[0] != '/' || root[root.len - 1] == '/' || find(root, "..") >= 0 { fail("PROJECT_ROOT must be a canonical absolute directory"); } reject_symlink_segments(root);
    routes = absolute(argv[offset + 1]); shared = absolute(argv[offset + 2]); out = absolute(argv[offset + 3]); public = absolute(argv[offset + 4]);
    if public.len <= out.len || public[0..out.len] != out || public[out.len] != '/' { fail("PUBLIC_DIR must be inside OUT_DIR for relocatable assets"); }
    var option = offset + 5; while option < argv.len {
        if argv[option] == "--host-root" { host_root = true; option++; continue; }
        if argv[option] != "--inputs" || option + 1 >= argv.len || prepared { fail("invalid site-build input option"); }
        let file = argv[option + 1]; reject_symlink_segments(file); if !read_file(file, prepared_bytes) { fail("cannot read generated compiler inputs"); }
        let doc, error = json::parse(prepared_bytes, prepared_nodes, prepared_text); if error.len > 0 { fail("invalid generated compiler inputs"); }
        let version, ok = json::as_i64(json::member(doc, "format")); if !ok || version != 1 { fail("unsupported generated compiler inputs format"); } prepared .= doc; option += 2;
    }
    public_relative.clear(); public_relative.append(if host_root { public[root.len + 1..] } else { public[out.len + 1..] });
    reject_symlink_segments(routes); reject_symlink_segments(shared); if !is_dir(routes) || !file_exists(shared) { fail("routes/shared input does not exist"); } mkdir(out); mkdir(public); reject_symlink_segments(out); reject_symlink_segments(public);
    verify_generation();
    trace_phase("start"); capture_tools(); trace_phase("tool-fingerprints");
    let gsroutes = env_required("GANDR_GSROUTES"); var discover: u8[>..] = []; discover.append("export GANDR_SOURCE_ROOT="); quote(discover, root); discover.append("; export GANDR_SHARED_SOURCE="); quote(discover, shared); discover.append("; cd "); quote(discover, if host_root { root } else { out }); discover.append(" && "); quote(discover, gsroutes); discover.push(' '); quote(discover, if host_root { argv[offset + 1] } else { routes }); discover.push(' '); quote(discover, if host_root { out } else { "." }); discover.push(' '); quote(discover, public_relative); append_mounts(discover); command(discover); trace_phase("route-discovery");
    var plan_path: u8[>..] = []; format(plan_path, out, "/plan.json"); let raw = read_text(plan_path); var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let plan, error = json::parse(gs::view(raw), nodes, scratch); if error.len > 0 { fail("invalid route discovery plan"); } let list = json::member(plan, "routes"); if !list || !list.first { fail("route plan has no routes"); }
    prepare_content_links(list);
    var public_tree: u8[>..] = []; format(public_tree, out, "/public-assets"); mkdir(public_tree); var public_staging: u8[>..] = []; format(public_staging, out, "/public-assets-staging"); var clear_staging: u8[>..] = []; clear_staging.append("rm -rf -- "); quote(clear_staging, public_staging); command(clear_staging); mkdir(public_staging);
    public_source.clear(); format(public_source, root, "/public"); if is_dir(public_source) { reject_symlink_segments(public_source); discover_public(public_source, "", plan); } emit_public_module();
    dependency_digests.clear(); dependency_trees.clear();
    render_policy(list); trace_phase("public-assets-and-policy");
    var item = list.first; while item { if demand_selected(item) { compile_route(item); } item .= item.next; }
    trace_phase("gsx-targets");
    if !check { item .= list.first; while item { if demand_selected(item) { compile_wasm(item); } item .= item.next; } }
    // Remove only framework-owned generated JS when the last ref route is
    // removed. No-ref builds/export must not retain a previous capability.
    var demand_mode: u8[>..] = []; let demanded = env("GANDR_DEV_DEMAND", demand_mode) && demand_mode == "1" && native_modules();
    if !check && !demanded && binding_identity.len == 0 {
        for name in ["bindings.js", "browser-host.js"] { let stale = str(out, "/", name); reject_symlink_segments(stale); if file_exists(stale) && !delete_file(stale) { fail("cannot retire unused browser binding asset"); } }
    }
    trace_phase("wasm-targets");
    if !check && native_modules() { item .= list.first; while item { if demand_selected(item) { compile_native_module(item); } item .= item.next; } }
    if published_native_reuses > 0 { format(build_report, "native publication-reused ", published_native_reuses, "\n", "native input-reused ", native_input_reuses, "\n"); }
    trace_phase("native-route-modules");
    if check { verify_dependency_digests(); verify_dependency_trees(); verify_tools(); if !json_check { print("Gandr filesystem-site check passed ", out); } exit(0); }
    var emit: u8[>..] = []; emit.append("export GANDR_SOURCE_ROOT="); quote(emit, root); emit.append("; export GANDR_SHARED_SOURCE="); quote(emit, shared); emit.append("; cd "); quote(emit, if host_root { root } else { out }); emit.append(" && "); quote(emit, gsroutes); emit.push(' '); quote(emit, if host_root { argv[offset + 1] } else { routes }); emit.push(' '); quote(emit, if host_root { out } else { "." }); emit.push(' '); quote(emit, public_relative); emit.append(" --emit"); append_mounts(emit); command(emit); trace_phase("route-emission");
    var css:  u8[>..] = []; format(css, root, "/app.css"); var published: u8[>..] = []; format(published, public, "/app.css"); copy_if_present(css, published);
    verify_generation(); verify_dependency_digests(); verify_dependency_trees(); verify_tools(); trace_phase("final-tool-validation");
    print("Gandr filesystem-site build prepared ", out); if build_report.len > 0 { print(build_report); }
}
