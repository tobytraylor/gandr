import text from "../runtime/tasks/third_party/goose_text";
// Goose-written developer command for the bounded B082 preview slice.
import std;
import argparse from "./third_party/goose_argparse";
import watch from "./third_party/goose_watch";
import terminal from "./third_party/goose_terminal";
import output from "./output";
import .scaffolding;
import .example_projects;
import .scaffold_questions;
import .notifications;
import prompts from "../../extensions/prompts";
import os;
import json;
import dictionary;
import common from "../compiler";
import native_diagnostics;
import build_hash from "./build_hash";
import hash from "./third_party/goose_hash";

var entry_path:          u8[>..] = [];
var selected_entry:      bool    = false;
var default_config:      bool    = false;
var selected_site:       bool    = false;
var application_workers: i32     = 1;
var site_routes:         u8[>..] = [];
var site_shared:         u8[>..] = [];
var site_prerender:      u8[>..] = [];
var site_inputs:         u8[>..] = [];
var site_host:           u8[>..] = [];
var site_style:          u8[>..] = [];
var machine_check:       bool    = false;
var plan_output:         bool    = false;
var build_output_log:    u8[>..] = [];
extern fn gandr_clock_us() -> i64;
var trace_last: i64 = 0;
fn trace_phase(label: const u8[:]) {
    var flag: u8[>..] = []; if !env("GANDR_TRACE_BUILD", flag) || flag != "1" { return; }
    let now = gandr_clock_us(); if trace_last != 0 { write_stderr(str("Gandr timing: ", label, " ", now - trace_last, " us\n")); } trace_last = now;
}
extern fn gandr_exec(command: const u8[:], length: i64) -> i32;
extern fn gandr_is_symlink(path: const u8[:], length: i64) -> i32;
extern fn gandr_temp_dir(destination: u8[:]) -> i64;
extern fn gandr_process_spawn(command: const u8[:], length: i64) -> i64;
extern fn gandr_process_poll(process: i64) -> i32;
extern fn gandr_process_stop(process: i64) -> i32;
extern fn gandr_process_sleep(milliseconds: i64);
extern fn gandr_compiler_start(executable: const u8[:]) -> i64;
extern fn gandr_compiler_stop();
extern fn gandr_compiler_capture(path: const u8[:]) -> i64;
var resident_identity: u8[64] = [0; 64];
var resident_started = false;
fn ensure_resident_compiler() {
    var mode: u8[>..] = []; if env("GANDR_COMPILER_MODE", mode) && mode == "process" { return; }
    let executable = required_env("GANDR_GSXC"); var bytes: u8[>..] = [];
    if !read_file(executable, bytes) { fail("cannot read resident compiler"); }
    let identity = build_hash::hex(bytes);
    if resident_started && resident_identity == identity { return; }
    if resident_started { gandr_compiler_stop(); }
    if gandr_compiler_start(executable) != 1 { fail("cannot start resident compiler"); }
    resident_identity = identity; resident_started = true;
}

fn fail(message: const u8[:]) { build_output::finish(false); if machine_check { gs::diagnostics_mode = 1; gs::fail(message); } write_stderr(str("gandr: ", message, "\n")); exit(1); }
fn ensure_dir(path: const u8[:]) {
    for c, i in path { if c == '/' && i > 0 && !is_dir(path[..i]) && !make_dir(path[..i]) { fail(str("cannot create project directory: ", path[..i])); } }
    if !is_dir(path) && !make_dir(path) { fail(str("cannot create project directory: ", path)); }
}
fn json_keys(n: json::Node?, allowed: const u8[:]) {
    guard n else { fail("gandr.json must be an object"); return; }
    match n.val { Obj => {}, _ => { fail("gandr.json must be an object"); return; } }
    var c = n.first;
    var seen: u8[>..] = [];
    while c {
        let marker = str("|", c.key, "|");
        if find(allowed, marker) < 0 { fail(str("unknown gandr.json field: ", c.key)); }
        if find(seen, marker) >= 0 { fail(str("duplicate gandr.json field: ", c.key)); }
        seen.append(marker);
        c .= c.next;
    }
}
fn config(root: const u8[:]) {
    if private_sync_owner() {
        if selected_site || application_workers != 1 { fail("sync owner preview requires one single-root application worker"); }
        if private_colocated_css() { fail("sync owner and colocated CSS previews cannot be combined"); }
        var preserve: u8[>..] = [];
        if env("GANDR_DEV_STATE", preserve) && preserve == "1" { fail("sync owner preview does not support dev state preservation"); }
    }
    // The executable Goose build entry is authoritative. JSON is retained
    // only for projects created before that entry existed. Without either
    // file, use the same entry and profile as the minimal starter.
    if selected_entry || selected_site { return; }
    var path: u8[>..] = []; format(path, root, "/gandr.json");
    if !file_exists(path) && !is_dir(path) {
        entry_path = str(root, "/src/App.gsx");
        if !file_exists(entry_path) { fail("default entry src/App.gsx is missing; create it or add build.goose to select another entry"); }
        selected_entry = true; default_config = true; return;
    }
    var raw: u8[>..] = []; if !read_file(path, raw) { fail("cannot read gandr.json"); }
    if raw.len > 65536 { fail("gandr.json exceeds the 64 KiB limit"); }
    var nodes: json::Node[>..] = []; var scratch: u8[>..] = [];
    let document, error = json::parse(raw, nodes, scratch); if error.len > 0 { fail(str("invalid gandr.json: ", error)); }
    json_keys(document, "|format|name|entry|profile|");
    let format_number, format_ok = json::as_i64(json::member(document, "format")); if !format_ok || format_number != 1 { fail("gandr.json format must be 1"); }
    let name, name_ok = json::as_string(json::member(document, "name")); if !name_ok || name.len == 0 { fail("gandr.json name must be a nonempty string"); }
    let profile, profile_ok = json::as_string(json::member(document, "profile")); if !profile_ok || profile != "resumable" { fail("the starter profile is resumable"); }
    let entry, entry_ok = json::as_string(json::member(document, "entry")); if !entry_ok || entry.len == 0 { fail("gandr.json entry must be a nonempty source path"); }
    if !selected_entry { var entry_name: u8[>..] = []; entry_name.append(entry); entry_path.clear(); format(entry_path, root, "/", entry_name); if !file_exists(entry_path) { fail("configured entry source is missing"); } }
}

fn valid_entry(entry: const u8[:]) -> bool {
    if entry.len == 0 || entry[0] == '/' || find(entry, "\\") >= 0 || find(entry, "..") >= 0 { return false; }
    for c in entry { if c < 32 || c == 127 { return false; } }
    return true;
}
fn selection_value(bytes: const u8[:], name: const u8[:]) -> u8[>..] {
    var out: u8[>..] = []; var at: i64 = 0; var found = false;
    while at < bytes.len {
        let start = at; while at < bytes.len && bytes[at] != '\n' { at++; } let line = bytes[start..at]; at++;
        if line.len == 0 { continue; } let equal = find(line, "="); if equal <= 0 { fail("invalid build.goose selection line"); }
        let key = line[..equal]; if key != "profile" && key != "entry" && key != "routes" && key != "shared" && key != "prerender" && key != "inputs" && key != "host" && key != "css" && key != "workers" { fail(str("unknown build selection field: ", key)); }
        if key == name { if found { fail(str("duplicate build selection field: ", name)); } found = true; out.append(line[equal + 1..]); }
    }
    return out;
}

fn build_config(root: const u8[:]) {
    application_workers = 1;
    selected_entry = false; default_config = false; selected_site = false; entry_path.clear(); site_routes.clear(); site_shared.clear(); site_prerender.clear(); site_inputs.clear(); site_host.clear(); site_style.clear();
    var path: u8[>..] = []; format(path, root, "/build.goose");
    // config() selects legacy JSON or the built-in starter defaults when
    // no build entry exists. An existing invalid entry must still fail.
    if !file_exists(path) && !is_dir(path) { return; }
    let goose = required_env("GANDR_GOOSE");
    let native_std = required_env("GANDR_NATIVE_STDLIB");
    var output:    u8[>..] = []; format(output, root, "/build/gandr");
    var command:   u8[>..] = []; format(command, "mkdir -p "); quoted(command, output); command_status(command);
    var selection: u8[>..] = []; format(selection, output, "/build-selection");
    if !write_file_atomic(selection, "") { fail("cannot clear the previous build selection"); }
    var config_bytes: u8[>..] = []; if !read_file(path, config_bytes) { fail("cannot read build.goose"); }
    let without_std = replace_all(config_bytes, "import std;", ""); let remaining = replace_all(without_std, "import os;", "");
    let standalone = find(remaining, "import") < 0 && find(remaining, "extern") < 0 && find(remaining, "embed") < 0 && find(remaining, "compile") < 0 && !file_exists(str(root, "/build.build"));
    command.clear(); command.append("cd "); quoted(command, root); command.append(" && ");
    if standalone {
        let executable = str(output, "/configuration"); let marker = str(output, "/configuration-cache");
        let key = derived_key(build_hash::hex(config_bytes), "configuration-v1", goose, native_std, "", "", "");
        let reason = cache_reason(marker, key, executable);
        if reason != "cache-hit" {
            quoted(command, goose); command.append(" build --debug --stdlib "); quoted(command, native_std); command.append(" -o "); quoted(command, executable); command.push(' '); quoted(command, path); command_status(command);
            var after: u8[>..] = []; if !read_file(path, after) || derived_key(build_hash::hex(after), "configuration-v1", goose, native_std, "", "", "") != key { fail("configuration inputs changed during compilation"); }
            publish_cache(marker, key, executable);
        }
        command.clear(); command.append("cd "); quoted(command, root); command.append(" && "); quoted(command, executable);
    } else { quoted(command, goose); command.append(" run --stdlib "); quoted(command, native_std); command.push(' '); quoted(command, path); }
    command_status(command);
    load_build_selection(root);
}
fn load_build_selection(root: const u8[:]) {
    application_workers = 1;
    selected_entry = false; default_config = false; selected_site = false; entry_path.clear(); site_routes.clear(); site_shared.clear(); site_prerender.clear(); site_inputs.clear(); site_host.clear(); site_style.clear();
    if !file_exists(str(root, "/build.goose")) && !is_dir(str(root, "/build.goose")) { return; }
    let output = str(root, "/build/gandr");
    var selected: u8[>..] = []; if !read_file(str(output, "/build-selection"), selected) || selected.len > 65536 { fail("build.goose produced an invalid selection"); }
    let profile = selection_value(selected, "profile"); let entry = selection_value(selected, "entry");
    let routes = selection_value(selected, "routes"); let shared = selection_value(selected, "shared");
    let inputs = selection_value(selected, "inputs"); let host = selection_value(selected, "host");
    let workers = selection_value(selected, "workers");
    if workers.len > 0 {
        let count, ok = parse_int(workers);
        if !ok || count < 1 || count > 16 { fail("workers must be an integer from1 to16"); }
        application_workers = count as i32;
    }
    if profile == "filesystem-site" {
        if private_colocated_css() { fail("colocated CSS preview requires a single-root resumable application"); }
        if application_workers > 1 {
            if host.len > 0 { fail("filesystem-site workers require the built-in native host"); }
            var mode: u8[>..] = [];
            if env("GANDR_WATCH", mode) && mode == "1" { fail("application workers require a non-watch native build"); }
            mode.clear();
            if env("GANDR_DEV_MODE", mode) && mode == "1" { fail("application workers require a non-watch native build"); }
        }
        if entry.len != 0 || !valid_entry(routes) || !valid_entry(shared) { fail("filesystem-site requires safe routes/shared paths and no entry"); }
        if !is_dir(str(root, "/", routes)) || !file_exists(str(root, "/", shared)) { fail("filesystem-site routes or shared source is missing"); }
        var at: i64 = 0;
        while at < selected.len {
            let start = at; while at < selected.len && selected[at] != '\n' { at++; } let line = selected[start..at]; at++;
            if starts_with(line, "prerender=") { let path = line[10..]; if path.len == 0 { fail("prerender requires a route URL or *"); } site_prerender.append(path); site_prerender.push('\n'); }
        }
        if !write_file_atomic(str(output, "/render-selection"), site_prerender) { fail("cannot publish prerender selection"); }
        if inputs.len > 0 { if !valid_entry(inputs) || !file_exists(str(root, "/", inputs)) { fail("invalid generated compiler inputs path"); } site_inputs.append(inputs); }
        if host.len > 0 { if !valid_entry(host) || !file_exists(str(root, "/", host)) { fail("invalid native host entry"); } site_host.append(host); }
        let css = selection_value(selected, "css"); if css.len > 0 { if !valid_entry(css) { fail("invalid development stylesheet path"); } site_style.append(css); }
        site_routes.append(routes); site_shared.append(shared); selected_site = true; return;
    }
    if profile != "resumable" || routes.len != 0 || shared.len != 0 || selection_value(selected, "prerender").len > 0 || inputs.len > 0 || host.len > 0 { fail("build.goose must select resumable or filesystem-site"); }
    if !valid_entry(entry) { fail("build.goose selected an unsafe source entry"); }
    var entry_name: u8[>..] = []; entry_name.append(entry); entry_path.clear(); format(entry_path, root, "/", entry_name); if !file_exists(entry_path) { fail("build.goose selected a missing source entry"); } selected_entry = true;
}

fn private_colocated_css() -> bool {
    var value: u8[>..] = [];
    return env("GANDR_PRIVATE_COLOCATED_CSS", value) && value == "1";
}

fn private_sync_owner() -> bool {
    var value: u8[>..] = [];
    return env("GANDR_PRIVATE_SYNC_OWNER", value) && value == "1";
}

fn consumer_gsx_profile(command: u8[>..]&) {
    if private_colocated_css() { command.append(" --private-colocated-css"); }
    if private_sync_owner() { command.append(" --async-view"); }
}

fn check_project(root: const u8[:]) {
    build_config(root); config(root);
    if machine_check { if selected_site { check_site_project(root); } else { check_project_json(root); } return; }
    if selected_site { check_site_project(root); return; }
    let repo = required_env("GANDR_REPO_ROOT"); let gsxc = required_env("GANDR_GSXC"); let goose = required_env("GANDR_GOOSE"); let native_std = required_env("GANDR_NATIVE_STDLIB"); var binding_root: u8[>..] = []; if !env("GANDR_BROWSER_BINDINGS", binding_root) || binding_root.len == 0 { binding_root = str(repo, "/build/browser-bindings"); }
    var temp_storage: u8[64] = [0; 64]; let temp_len = gandr_temp_dir(temp_storage); if temp_len <= 0 || temp_len >= temp_storage.len { fail("cannot create isolated check directory"); } let temp = temp_storage[..temp_len];
    // gandr_temp_dir returns a constrained /tmp/gandr-check-* path, so it is
    // safe to place directly in the trap.  Keep the executable and source
    // paths shell-quoted as usual; the trap must survive either command
    // failing so failed validation cannot leave generated files behind.
    var command: u8[>..] = []; command.append("trap 'rm -rf "); command.append(temp); command.append("' EXIT; mkdir -p "); command.append(temp); command.append(" && "); quoted(command, gsxc); command.push(' '); quoted(command, entry_path); format(command, " --out "); quoted(command, temp); command.append(" --namespace app_model");
    consumer_gsx_profile(command);
    // The installed CLI uses the compiled gsxc binary, so mirror the binding
    // closure into the isolated check directory before Goose resolves imports.
    for name in ["browser.goose", "browser_runtime.goose", "browser-host.js", "bindings.js"] {
        let binding = str(binding_root, "/", name);
        if file_exists(binding) { command.append(" && cp "); quoted(command, binding); command.push(' '); quoted(command, str(temp, "/", name)); }
    }
    command.append(" && "); quoted(command, goose); command.append(" check --stdlib "); quoted(command, native_std); command.push(' '); quoted(command, str(temp, "/app_model.goose")); command.append(" && "); quoted(command, goose); command.append(" check --stdlib "); quoted(command, native_std); command.push(' '); quoted(command, str(temp, "/client.goose")); command_status(command);
    print("Gandr project is valid: ", root, " (entry: ", entry_path, ")");
}
fn cleanup_check(temp: const u8[:]) {
    var command: u8[>..] = []; command.append("rm -rf -- "); quoted(command, temp); gandr_exec(command, command.len);
}
fn native_log_detail(log: const u8[:]) -> u8[>..] {
    var detail: u8[>..] = []; read_file(log, 0, 16385, detail);
    if detail.len > 16384 {
        var end: i64 = 16384; while end > 0 && (detail[end] & 0xc0) == 0x80 { end--; }
        detail.resize(end); detail.append("\n[truncated]");
    }
    return detail;
}
fn check_project_json(root: const u8[:]) {
    let repo = required_env("GANDR_REPO_ROOT"); let gsxc = required_env("GANDR_GSXC"); let goose = required_env("GANDR_GOOSE"); let native_std = required_env("GANDR_NATIVE_STDLIB");
    var binding_root: u8[>..] = []; if !env("GANDR_BROWSER_BINDINGS", binding_root) || binding_root.len == 0 { binding_root = str(repo, "/build/browser-bindings"); }
    var temp_storage: u8[64]  = [0; 64]; let count = gandr_temp_dir(temp_storage);
    if count <= 0 || count >= temp_storage.len { fail("cannot create isolated check directory"); }
    let temp = temp_storage[..count]; if !starts_with(temp, "/tmp/gandr-check-") { fail("invalid isolated check path"); }
    var command: u8[>..] = []; quoted(command, gsxc); command.push(' '); quoted(command, entry_path); command.append(" --diagnostics json --namespace app_model --out "); quoted(command, temp);
    consumer_gsx_profile(command);
    if gandr_exec(command, command.len) != 0 { cleanup_check(temp); exit(1); }
    // GSX succeeded quietly. Capture the native checks so stdout remains a
    // single diagnostic record on failure and empty on success.
    command.clear(); command.append("(true");
    for name in ["browser.goose", "browser_runtime.goose", "browser-host.js", "bindings.js"] {
        let binding = str(binding_root, "/", name);
        if file_exists(binding) { command.append(" && cp "); quoted(command, binding); command.push(' '); quoted(command, str(temp, "/", name)); }
    }
    for name in ["app_model.goose", "client.goose"] {
        command.append(" && "); quoted(command, goose); command.append(" check --stdlib "); quoted(command, native_std); command.push(' '); quoted(command, str(temp, "/", name));
    }
    let log = str(temp, "/native-check.log"); command.append(") >"); quoted(command, log); command.append(" 2>&1");
    let status = gandr_exec(command, command.len);
    var detail: u8[>..] = []; if status != 0 { detail = native_log_detail(log); }
    if status != 0 {
        let source_record = native_diagnostics::record(log, root, "generated Goose check failed: ");
        cleanup_check(temp);
        if source_record.len > 0 { write_stdout(source_record); exit(1); }
        fail(str("generated Goose check failed: ", detail));
    }
    cleanup_check(temp);
}

// Emit the framework-owned, deterministic input plan for a starter project.
// This is an inspection artifact, not a second application configuration
// format: build.goose selects the project and the eventual build stages
// remain responsible for execution. Keeping this in Goose lets the consumer
// command validate the same paths before any Python/contributor orchestration
// is involved.
fn plan(root: const u8[:]) {
    plan_output = true;
    build_config(root); config(root);
    var build_path:  u8[>..] = []; format(build_path, root, "/build.goose");
    var build_bytes: u8[>..] = []; if default_config { build_bytes.append("builtin-resumable-v1\nentry=src/App.gsx\n"); }
    else if !read_file(build_path, build_bytes) { build_bytes.append("legacy-resumable-profile"); }
    if selected_site {
        print("version=1\nprofile=filesystem-site"); print("project=", root); print("config=", build_path);
        print("build_config_sha256=", build_hash::hex(build_bytes)); print("routes=", site_routes); print("shared=", site_shared);
        let all_static = site_prerender == "*\n";
        print("build_delivery=", if all_static { "all-static" } else if site_prerender.len > 0 { "selected-static" } else { "server" });
        print("export_delivery=", if site_prerender.len == 0 || all_static { "all-static" } else { "selected-static" });
        var at: i64 = 0;
        while at < site_prerender.len {
            let start = at; while at < site_prerender.len && site_prerender[at] != '\n' { at++; }
            print("prerender=", site_prerender[start..at]); at++;
        }
        print("export_output=build/gandr/static\nexport_manifest=build/gandr/static/hosting.json");
        print("stage=routes output=build/gandr/plan.json"); print("stage=pages output=per-route Goose and browser Wasm");
        print("stage=native output=build/gandr/native");
        if site_prerender.len > 0 { print("stage=prerender output=build/gandr/prerender"); }
        return;
    }
    var config_path:  u8[>..] = []; format(config_path, root, "/gandr.json");
    var entry_bytes:  u8[>..] = []; if !read_file(entry_path, entry_bytes) { fail("configured entry source is missing"); }
    var config_bytes: u8[>..] = [];
    if selected_entry { config_bytes.append(build_bytes); }
    else if !read_file(config_path, config_bytes) { fail("legacy project configuration is missing"); }
    print("version=1");
    print("profile=resumable");
    print("project=", root);
    print("config=", if default_config { "builtin" } else { build_path });
    if !selected_entry { print("compat_config=", config_path); }
    print("build_config_sha256=", build_hash::hex(build_bytes));
    print("config_sha256=", build_hash::hex(config_bytes));
    print("stage=validate input=", if default_config { "builtin" } else if selected_entry { "build.goose" } else { "gandr.json" }, " output=diagnostics");
    print("stage=gsx input=", entry_path, " output=build/gandr/generated/app_model.goose,build/gandr/generated/client.goose,build/gandr/generated/manifest.json",
          if private_colocated_css() { ",build/gandr/generated/colocated.css" } else if private_sync_owner() { ",build/gandr/generated/app_model_owner.goose" } else { "" });
    print("entry_sha256=", build_hash::hex(entry_bytes));
    print("stage=wasm input=build/gandr/generated/client.goose output=build/gandr/generated/app.wasm");
    print("stage=native input=build/gandr/generated/app_model.goose output=build/gandr/native");
    print("stage=assets input=", entry_path, " output=build/gandr");
}

fn required_env(name: const u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    if !env(name, result) || result.len == 0 { fail(str("missing build tool environment: ", name)); }
    return result;
}

fn quoted(out: u8[>..]&, value: const u8[:]) {
    // Keep spaces, apostrophes, substitutions and backticks literal.
    out.push('\'');
    for c in value { if c == '\'' { out.append("'\\''"); } else { out.push(c); } }
    out.push('\'');
}

fn replace_all(source: const u8[:], needle: const u8[:], replacement: const u8[:]) -> u8[>..] {
    var out: u8[>..] = []; var at: i64 = 0;
    loop {
        let offset = find(source[at..], needle);
        if offset < 0 { out.append(source[at..]); break; }
        let found = at + offset; out.append(source[at..found]); out.append(replacement); at = found + needle.len;
    }
    return out;
}

fn start_build_output(output: const u8[:], stages: i64) {
    build_output_log = str(output, "/build-output.log"); reject_symlink(build_output_log);
    if is_dir(build_output_log) { fail("build-output.log must be a file"); }
    build_output::begin(stages);
    if build_output::active() && !write_file_atomic(build_output_log, "") { fail("cannot create build output log"); }
}
fn progress_command(command: const u8[:], animate: bool = true) -> bool {
    var captured: u8[>..] = []; captured.append("("); captured.append(command); captured.append(") >>"); quoted(captured, build_output_log); captured.append(" 2>&1");
    var state:    i32     = 1000;
    if animate {
        let process = gandr_process_spawn(captured, captured.len);
        if process <= 0 { fail("cannot start build command"); }
        state = gandr_process_poll(process);
        while state == 0 { build_output::tick(); gandr_process_sleep(80); state = gandr_process_poll(process); }
    } else if gandr_exec(captured, captured.len) != 0 { state = 1001; }
    if state != 1000 {
        build_output::finish(false);
        let detail = native_log_detail(build_output_log); if detail.len > 0 { write_stderr(detail); }
        return false;
    }
    return true;
}
fn command_status(command: const u8[:], progress: bool = false) {
    if machine_check {
        var storage: u8[64] = [0; 64]; let size = gandr_temp_dir(storage);
        if size <= 0 || size >= storage.len { fail("cannot create isolated command diagnostic directory"); }
        let temp = storage[..size]; if !starts_with(temp, "/tmp/gandr-check-") { fail("invalid command diagnostic path"); }
        let log = str(temp, "/command.log"); var captured: u8[>..] = [];
        captured.append("("); captured.append(command); captured.append(") >"); quoted(captured, log); captured.append(" 2>&1");
        let status = gandr_exec(captured, captured.len); let detail = native_log_detail(log); cleanup_check(temp);
        if status != 0 { fail(str("consumer build command failed (status ", status, "): ", detail)); }
        if detail.len > 0 { write_stderr(detail); }
        return;
    }
    if build_output::active() {
        if !progress_command(command, progress) { fail(str("consumer build command failed; output retained in ", build_output_log)); }
        return;
    }
    var code: i32 = 0;
    if plan_output { let redirected = str("(", command, ") 1>&2"); code = gandr_exec(redirected, redirected.len); }
    else { code = gandr_exec(command, command.len); }
    if code != 0 { fail(str("consumer build command failed (status ", code, ")")); }
}
fn reject_symlink(path: const u8[:]) {
    if gandr_is_symlink(path, path.len) != 0 { fail(str("generated build directory must not contain symlinks: ", path)); }
}

// Content-addressed cache for the bounded consumer profile. Goose owns the
// keying and publication: a marker is written only after every command and
// output check succeeds. This deliberately uses a small text marker rather
// than a second configuration format.
fn digest_path(path: const u8[:], out: u8[>..]&, depth: i64 = 0) {
    if depth > 32 { fail("consumer cache input nesting exceeds 32 levels"); }
    if !is_dir(path) { var bytes: u8[>..] = []; if !read_file(path, bytes) { fail(str("missing cache input: ", path)); }; out.append(build_hash::hex(bytes)); return; }
    // Use an explicit breadth-first work queue rather than recursive Goose
    // frames: list_dir returns a grow-only slice, and this keeps dynamic
    // directory buffers out of a recursive call cycle. Each record is
    // depth:path\n; list_dir itself guarantees bytewise ordering.
    var queue:    u8[>..] = []; queue.push('0'); queue.push(':'); queue.append(path); queue.push('\n');
    var queue_at: i64     = 0;
    while queue_at < queue.len {
        let record_depth = queue[queue_at] - '0'; queue_at++;
        if queue_at < queue.len && queue[queue_at] == ':' { queue_at++; }
        let start = queue_at; while queue_at < queue.len && queue[queue_at] != '\n' { queue_at++; }
        let current = queue[start..queue_at]; queue_at++;
        var names:   u8[>..] = []; if !list_dir(current, names) { fail(str("cannot enumerate cache input: ", current)); }
        var name_at: i64     = 0;
        while name_at < names.len {
            let name_start = name_at; while name_at < names.len && names[name_at] != '\n' { name_at++; }
            let name = names[name_start..name_at]; if name.len > 0 && name[0] != '.' {
                var child: u8[>..] = []; format(child, current, "/", name); out.append(name); out.push(':');
                if is_dir(child) {
                    out.append("directory\n"); if record_depth >= 32 { fail("consumer cache input nesting exceeds 32 levels"); }
                    format(queue, record_depth + 1, ":", child, "\n");
                } else { var bytes: u8[>..] = []; if !read_file(child, bytes) { fail(str("missing cache input: ", child)); }; out.append(build_hash::hex(bytes)); out.push('\n'); }
            }
            name_at++;
        }
    }
}
// The compiler manifest is the source of truth for ordinary Goose package
// roots. Do not inspect generated model/client source to discover imports:
// that would make the consumer tool depend on emitter spelling. A missing
// manifest is valid only on the first GSX build, before the compiler has had a
// chance to publish it.
fn append_goose_packages(data: u8[>..]&, manifest: const u8[:]) {
    if !file_exists(manifest) { return; }
    var raw:   u8[>..]         = []; if !read_file(manifest, raw) { fail("cannot read generated compiler manifest"); }
    var nodes: json::Node[>..] = []; var scratch: u8[>..] = [];
    let document, parse_error = json::parse(raw, nodes, scratch); if parse_error.len > 0 { fail(str("invalid generated compiler manifest: ", parse_error)); }
    let packages = json::member(document, "goosePackages"); if !packages { return; }
    var item = packages.first;
    while item {
        let name, name_ok = json::as_string(json::member(item, "name"));
        let path, path_ok = json::as_string(json::member(item, "path"));
        if !name_ok || !path_ok || name.len == 0 || path.len == 0 || path[0] != '/' { fail("generated Goose package metadata requires an absolute name/path pair"); }
        if !is_dir(path) { fail(str("generated Goose package root is missing: ", path)); }
        data.append("package:"); data.append(name); data.push(':'); data.append(path); data.push(':'); digest_path(path, data); data.push('\n');
        item .= item.next;
    }
}

fn package_declarations(manifest: const u8[:], out: u8[>..]&) {
    if !file_exists(manifest) { return; }
    var raw:   u8[>..]         = []; if !read_file(manifest, raw) { fail("cannot read generated compiler manifest"); }
    var nodes: json::Node[>..] = []; var scratch: u8[>..] = [];
    let document, parse_error = json::parse(raw, nodes, scratch); if parse_error.len > 0 { fail(str("invalid generated compiler manifest: ", parse_error)); }
    let packages = json::member(document, "goosePackages"); if !packages { return; }
    var item = packages.first;
    while item {
        let name, name_ok = json::as_string(json::member(item, "name"));
        let path, path_ok = json::as_string(json::member(item, "path"));
        if !name_ok || !path_ok || name.len == 0 || path.len == 0 || path[0] != '/' { fail("generated Goose package metadata requires an absolute name/path pair"); }
        format(out, "import ", name, " from \"", path, "\";\n");
        item .= item.next;
    }
}

fn check_worker_packages(manifest: const u8[:], repo: const u8[:]) {
    if application_workers <= 1 { return; }
    var raw:   u8[>..]         = []; if !read_file(manifest, raw) { fail("application worker package manifest is missing"); }
    var nodes: json::Node[>..] = []; var scratch: u8[>..] = [];
    let doc, error = json::parse(raw, nodes, scratch); if error.len > 0 { fail("invalid application package manifest"); }
    let packages = json::member(doc, "goosePackages"); if !packages { return; }
    var item = packages.first;
    while item {
        let path, ok = json::as_string(json::member(item, "path")); if !ok { fail("invalid application package path"); }
        for service in ["db", "auth"] {
            let base = str(repo, "/extensions/", service);
            if path == base || starts_with(path, str(base, "/")) { fail("DB/auth integrations are not supported in multi-worker mode; use workers=1 until the shared-service bridge is available"); }
        }
        item .= item.next;
    }
}

fn append_worker_launcher(repo: const u8[:], source: u8[>..]&) {
    if application_workers <= 1 { return; }
    let renamed = replace_all(source, "fn main() {", "fn single_worker_main() {");
    if renamed == source { fail("canonical application entry is missing"); }
    let configured = replace_all(renamed, "const APPLICATION_WORKERS: i32 = 1;", str("const APPLICATION_WORKERS: i32 = ", application_workers, ";"));
    if configured == renamed { fail("canonical application worker configuration is missing"); }
    var launcher: u8[>..] = [];
    if !read_file(str(repo, "/packages/server/application_workers.goose"), launcher) { fail("application worker launcher source is missing"); }
    source.clear(); source.append(configured); source.push('\n'); source.append(launcher);
}

fn application_host_key(key: const u8[:], repo: const u8[:], framework: const u8[:]) -> u8[64] {
    let base = derived_key(key, "host-development-v2", str(repo, "/packages/server/development/application_dev.goose"), str(framework, "/native"), str(framework, "/third_party/picohttpparser"), str(framework, "/native-files.txt"), str(framework, "/transport.c"));
    return derived_key(base, "host-codecs", str(framework, "/third_party/goose_compress"), "", "", "", "");
}

// Use the compiler's resolved GSX dependency closure once it is available.
// Before the first successful compile (or when the manifest is stale or
// malformed), return false so the caller retains the conservative full-src
// fallback. A stale closure must never become a cache hit: an import added to
// the entry file is discovered by the following GSX build and the fresh
// manifest then supplies the narrower key.
fn append_gsx_dependencies(data: u8[>..]&, manifest: const u8[:]) -> bool {
    if !file_exists(manifest) { return false; }
    var raw:   u8[>..]         = []; if !read_file(manifest, raw) { return false; }
    var nodes: json::Node[>..] = []; var scratch: u8[>..] = [];
    let document, parse_error = json::parse(raw, nodes, scratch); if parse_error.len > 0 { return false; }
    let dependencies = json::member(document, "dependencies"); if !dependencies { return false; }
    match dependencies.val { Arr => {}, _ => { return false; } }
    var item = dependencies.first; var count: i64 = 0;
    while item {
        let path, path_ok = json::as_string(json::member(item, "path"));
        let expected, hash_ok = json::as_string(json::member(item, "sha256"));
        if !path_ok || !hash_ok || path.len == 0 || path[0] != '/' || !file_exists(path) || gandr_is_symlink(path, path.len) != 0 { return false; }
        var bytes: u8[>..] = []; if !read_file(path, bytes) { return false; }
        let actual = build_hash::hex(bytes); if actual != expected { return false; }
        data.append("gsx-dependency:"); data.append(path); data.push(':'); data.append(actual); data.push('\n');
        count++; item .= item.next;
    }
    return count > 0;
}

// Snapshot source and toolchain inputs that must remain stable while GSX runs.
// The manifest and package roots are excluded because dependency discovery is
// expected to change after an import edit; the fresh-manifest key and later
// stage guards validate those inputs after compilation.
fn browser_binding_key(repo: const u8[:]) -> u8[64] {
    var root:  u8[>..] = []; if !env("GANDR_BROWSER_BINDINGS", root) || root.len == 0 { root = str(repo, "/build/browser-bindings"); }
    var bytes: u8[>..] = []; bytes.append(root);
    for name in ["browser.goose", "browser_runtime.goose", "browser-host.js", "bindings.js", "manifest.json"] {
        let path = str(root, "/", name); bytes.push('\n'); bytes.append(name); bytes.push(':');
        if file_exists(path) { digest_path(path, bytes); } else { bytes.append("missing"); }
    }
    return build_hash::hex(bytes);
}
fn application_has_refs(manifest: const u8[:]) -> bool {
    var bytes: u8[>..]         = []; if !read_file(manifest, bytes) { fail("cannot read generated app manifest"); }
    var nodes: json::Node[>..] = []; var text: u8[>..] = []; let document, error = json::parse(bytes, nodes, text);
    if error.len > 0 { fail("invalid generated app manifest"); }
    let refs = json::member(document, "browserRefs"); return refs && refs.first;
}
fn compile_input_snapshot(root: const u8[:], repo: const u8[:], manifest: const u8[:], gsxc: const u8[:], goose: const u8[:], wasm: const u8[:], native_std: const u8[:], wasm_std: const u8[:], cc: const u8[:]) -> u8[64] {
    var data:        u8[>..] = []; data.append("gandr-compile-input-v1\n");
    var app_sources: u8[>..] = []; format(app_sources, root, "/src"); data.append("application-source:"); digest_path(app_sources, data); data.push('\n');
    for path in [gsxc, goose, wasm, native_std, wasm_std, cc] { data.append("tool:"); data.append(path); data.push(':'); digest_path(path, data); data.push('\n'); }
    var compiler:         u8[>..] = []; format(compiler, repo, "/packages/compiler"); var lib: u8[>..] = []; format(lib, repo, "/packages/formatting"); var runtime: u8[>..] = []; format(runtime, repo, "/packages/runtime/tasks/owned_text.goose");
    var upstream:         u8[>..] = []; format(upstream, repo, "/packages/runtime/tasks/third_party"); data.append("community-text:"); digest_path(upstream, data); data.push('\n');
    var cli_dependencies: u8[>..] = []; format(cli_dependencies, repo, "/packages/cli/third_party"); data.append("community-cli:"); digest_path(cli_dependencies, data); data.push('\n');
    var driver:           u8[>..] = []; format(driver, repo, "/scripts/goose"); var built: u8[>..] = []; format(built, repo, "/build/gsxc");
    var executor:         u8[>..] = []; format(executor, repo, "/packages/cli/gandr.goose"); var exec_c: u8[>..] = []; format(exec_c, repo, "/packages/cli/gandr_exec.c"); var exec_build: u8[>..] = []; format(exec_build, repo, "/packages/cli/gandr.build");
    data.append("compiler:"); digest_path(compiler, data); data.push('\n'); data.append("lib:"); digest_path(lib, data); data.push('\n'); data.append("runtime:"); digest_path(runtime, data); data.push('\n'); data.append("driver:"); digest_path(driver, data); data.push('\n'); data.append("gsxc-build:"); digest_path(built, data); data.push('\n'); data.append("executor:"); digest_path(executor, data); data.push('\n'); data.append("executor-c:"); digest_path(exec_c, data); data.push('\n'); data.append("executor-build:"); digest_path(exec_build, data); data.push('\n');
    data.append("\nbrowser-bindings:"); data.append(browser_binding_key(repo));
    return build_hash::hex(data);
}

fn input_key(root: const u8[:], entry: const u8[:], manifest: const u8[:], repo: const u8[:], gsxc: const u8[:], goose: const u8[:], wasm: const u8[:], native_std: const u8[:], wasm_std: const u8[:], cc: const u8[:], generated_model: const u8[:] = "") -> u8[64] {
    var data: u8[>..] = [];
    let generated = generated_model.len > 0;
    data.append(if generated { "gandr-consumer-render-v1\n" } else { "gandr-consumer-cache-v2\n" });
    for path in [entry, gsxc, goose, wasm, native_std, wasm_std, cc] { data.append(path); data.push(':'); digest_path(path, data); data.push('\n'); }
    if generated {
        data.append("model:"); digest_path(generated_model, data); data.push('\n');
        data.append(if application_has_refs(manifest) { "browser-refs:1\n" } else { "browser-refs:0\n" });
    } else {
        data.append("compiler-manifest:"); data.append(manifest); data.push(':');
        if file_exists(manifest) { digest_path(manifest, data); } else { data.append("missing"); }
        data.push('\n');
    }
    append_goose_packages(data, manifest);
    var compiler: u8[>..] = []; format(compiler, repo, "/packages/compiler"); var lib: u8[>..] = []; format(lib, repo, "/packages/formatting"); var runtime: u8[>..] = []; format(runtime, repo, "/packages/runtime/tasks/owned_text.goose");
    // The entry file alone is insufficient for GSX's transitive relative
    // imports. Prefer the compiler's verified dependency closure, but hash the
    // consumer's authored src tree as a conservative first-build/stale-
    // manifest fallback; build output lives under root/build and is excluded.
    var app_sources:      u8[>..] = []; format(app_sources, root, "/src");
    var upstream:         u8[>..] = []; format(upstream, repo, "/packages/runtime/tasks/third_party"); data.append("community-text:"); digest_path(upstream, data); data.push('\n');
    var cli_dependencies: u8[>..] = []; format(cli_dependencies, repo, "/packages/cli/third_party"); data.append("community-cli:"); digest_path(cli_dependencies, data); data.push('\n');
    var driver:           u8[>..] = []; format(driver, repo, "/scripts/goose"); var built: u8[>..] = []; format(built, repo, "/build/gsxc");
    var executor:         u8[>..] = []; format(executor, repo, "/packages/cli/gandr.goose"); var exec_c: u8[>..] = []; format(exec_c, repo, "/packages/cli/gandr_exec.c"); var exec_build: u8[>..] = []; format(exec_build, repo, "/packages/cli/gandr.build");
    data.append("compiler:"); digest_path(compiler, data); data.append("\nlib:"); digest_path(lib, data); data.append("\nruntime:"); digest_path(runtime, data); data.append("\ndriver:"); digest_path(driver, data); data.append("\ngsxc-build:"); digest_path(built, data); data.append("\nexecutor:"); digest_path(executor, data); data.append("\nexecutor-c:"); digest_path(exec_c, data); data.append("\nexecutor-build:"); digest_path(exec_build, data); if !generated { data.append("\napplication-source:"); if !append_gsx_dependencies(data, manifest) { digest_path(app_sources, data); } }
    data.push('\n');
    data.append("\nbrowser-bindings:"); data.append(browser_binding_key(repo));
    if private_colocated_css() { data.append("\nprivate-colocated-css"); }
    if private_sync_owner() { data.append("\nprivate-sync-owner"); }
    return build_hash::hex(data);
}
fn watch_trace_start() -> i64 {
    var flag: u8[>..] = []; return if env("GANDR_TRACE_BUILD", flag) && flag == "1" { gandr_clock_us() } else { 0 };
}
fn watch_trace(label: const u8[:], started: i64) {
    if started > 0 { print("Gandr watch timing: ", label, " start=", started, " elapsed=", gandr_clock_us() - started, " us"); }
}
// Exact content hashes are reused only within one observation pass. Paths
// live in owned storage; the SDK dictionary stores scalar indices, never views
// into a buffer that may grow. Path-hash collisions still compare full bytes.
struct WatchDigest { start: i64, length: i64, digest: u8[64], next: i64 }
var watch_digest_index: dictionary<u64, i64>;
var watch_digest_paths: u8[>..]          = [];
var watch_digests:      WatchDigest[>..] = [];
var watch_scan:         u8[>..]          = [];
var watch_scan_root:    u8[>..]          = [];
fn reset_watch_digests() { clear(watch_digest_index); watch_digest_paths.clear(); watch_digests.clear(); }
fn watch_digest_at(path: const u8[:]) -> i64 {
    var at: i64 = -1; { let found = get(watch_digest_index, hash(path)); if found { at = found; } }
    while at >= 0 {
        let entry = watch_digests[at];
        if watch_digest_paths[entry.start..entry.start + entry.length] == path { return at; }
        at = entry.next;
    }
    return -1;
}
fn watch_file_digest(path: const u8[:]) -> u8[64] {
    let key = hash(path); var first: i64 = -1;
    { let found = get(watch_digest_index, key); if found { first = found; } }
    var at = first;
    while at >= 0 {
        let entry = watch_digests[at];
        if watch_digest_paths[entry.start..entry.start + entry.length] == path { return entry.digest; }
        at = entry.next;
    }
    var bytes: u8[>..] = []; if !read_file(path, bytes) { return build_hash::hex("missing"); }
    let digest = build_hash::hex(bytes); let start = watch_digest_paths.len; watch_digest_paths.append(path);
    let index = watch_digests.len; watch_digests.push(WatchDigest { start: start, length: path.len, digest: digest, next: first });
    insert(watch_digest_index, key, index); return digest;
}
fn append_live_dependency_inputs(data: u8[>..]&, manifest: const u8[:]) -> bool {
    if !file_exists(manifest) { return false; } var raw: u8[>..] = []; if !read_file(manifest, raw) { return false; }
    var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let document, error = json::parse(raw, nodes, scratch); if error.len > 0 { return false; }
    let dependencies = json::member(document, "dependencies"); if !dependencies { return false; } match dependencies.val { Arr => {}, _ => { return false; } }
    var item = dependencies.first; var count: i64 = 0; while item { let path, ok = json::as_string(json::member(item, "path"));
        if ok && watch_digest_at(path) >= 0 { count++; item .= item.next; continue; }
        if ok && path.len > 0 && path[0] == '/' { notifications::parent(path); } if ok && path.len > 0 && path[0] == '/' && file_exists(path) && gandr_is_symlink(path, path.len) == 0 { data.append("live-dependency:"); data.append(path); data.push(':'); if is_dir(path) { digest_path(path, data); } else { data.append(watch_file_digest(path)); } data.push('\n'); count++; } else { data.append("live-dependency-missing:"); if ok { data.append(path); } data.push('\n'); } item .= item.next; }
    return count > 0;
}
// Watch authored files, never the compiler output tree. Known external imports
// are added from the last successful compiler manifests; generated metadata is
// discovery, not a reason to rebuild.
fn watch_sources(root: const u8[:], data: u8[>..]&) {
    let started = watch_trace_start(); let scan_start = data.len; reset_watch_digests();
    var queue: u8[>..] = []; format(queue, root, "\n"); var at: i64 = 0;
    while at < queue.len {
        let start = at; while at < queue.len && queue[at] != '\n' { at++; }
        var directory: u8[>..] = []; directory.append(queue[start..at]); at++;
        notifications::directory(directory);
        var names: u8[>..] = []; if !list_dir(directory, names) { data.append("unreadable:"); data.append(directory); continue; }
        var pos:   i64     = 0;
        while pos < names.len {
            let begin = pos; while pos < names.len && names[pos] != '\n' { pos++; } let name = names[begin..pos]; pos++;
            if name.len == 0 || name[0] == '.' || name == "build" || name == "node_modules" || name == "dist" { continue; }
            var path: u8[>..] = []; format(path, directory, "/", name);
            if gandr_is_symlink(path, path.len) != 0 { continue; }
            if is_dir(path) { queue.append(path); queue.push('\n'); continue; }
            data.append(path); data.push(':');
            if path == str(root, "/", if site_style.len > 0 { site_style } else { "app.css" }) { data.append("live-css\n"); continue; }
            if file_exists(path) { data.append(watch_file_digest(path)); } else { data.append("missing"); } data.push('\n');
        }
    }
    if site_inputs.len > 0 {
        var raw: u8[>..] = []; if read_file(str(root, "/", site_inputs), raw) {
            var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let doc, error = json::parse(raw, nodes, scratch);
            if error.len == 0 { let inputs = json::member(doc, "nativeInputs"); if inputs { var item = inputs.first; while item { let path, ok = json::as_string(item); if ok && starts_with(path, "build/") && !starts_with(path, "build/gandr/") && valid_entry(path) { notifications::parent(str(root, "/", path)); data.append(path); if file_exists(str(root, "/", path)) && !is_dir(str(root, "/", path)) { data.append(watch_file_digest(str(root, "/", path))); } else { data.append("missing"); } data.push('\n'); } item .= item.next; } } }
        }
    }
    watch_scan.clear(); watch_scan.append(data[scan_start..]); watch_scan_root.clear(); watch_scan_root.append(root);
    watch_trace("authored-scan", started);
}
// The source-key scan is already a fresh inventory boundary. Reuse it for the
// immediately following pre-build fence; a later after-build scan remains
// mandatory. Callers only use this after notifications report no pending edit.
fn reuse_watch_sources(root: const u8[:], out: u8[>..]&) -> bool {
    if watch_scan_root != root || watch_scan.len == 0 { return false; }
    out.append(watch_scan); return true;
}
var watch_observation:    u8[>..] = [];
var accepted_observation: u8[>..] = [];
fn accept_watch_observation() { accepted_observation.clear(); accepted_observation.append(watch_observation); }
fn page_only_observation(root: const u8[:]) -> bool {
    if accepted_observation.len == 0 { return false; }
    var raw:   u8[>..]         = []; if !read_file(str(root, "/build/gandr/plan.json"), raw) { return false; }
    var nodes: json::Node[>..] = []; var strings: u8[>..] = []; let plan, error = json::parse(raw, nodes, strings);
    if error.len > 0 { return false; } let routes = json::member(plan, "routes"); if !routes { return false; }
    var allowed: u8[>..] = []; allowed.push('\n'); var route = routes.first;
    while route {
        let file, valid = json::as_string(json::member(route, "file")); if !valid { return false; }
        if file.len > 0 && file[0] != '/' { allowed.append(root); allowed.push('/'); } allowed.append(file); allowed.push('\n'); route .= route.next;
    }
    var old_at: i64 = 0; var new_at: i64 = 0; var changed = false;
    while old_at < accepted_observation.len && new_at < watch_observation.len {
        let old_start = old_at; let new_start = new_at;
        while old_at < accepted_observation.len && accepted_observation[old_at] != '\n' { old_at++; }
        while new_at < watch_observation.len && watch_observation[new_at] != '\n' { new_at++; }
        let prior = accepted_observation[old_start..old_at]; let current = watch_observation[new_start..new_at];
        if prior != current {
            // New/deleted files, native-input rows, configuration and unknown
            // formats conservatively retain complete discovery/host checks.
            if prior.len != current.len || current.len < 65 { return false; }
            let colon = current.len - 65;
            if current[colon] != ':' || prior[..colon] != current[..colon] { return false; }
            var file = current[..colon]; let prefix = "live-dependency:";
            if starts_with(file, prefix) { file = file[prefix.len..]; }
            if !(ends_with(file, ".gsx") || ends_with(file, ".md")) || find(allowed, str("\n", file, "\n")) < 0 { return false; }
            changed = true;
        }
        old_at++; new_at++;
    }
    return changed && old_at == accepted_observation.len && new_at == watch_observation.len;
}
fn dev_source_key(root: const u8[:]) -> u8[64] {
    let started = watch_trace_start();
    var data: u8[>..] = []; data.append("gandr-dev-source-v2\n"); watch_sources(root, data);
    if selected_site {
        var plan: u8[>..] = []; if read_file(str(root, "/build/gandr/plan.json"), plan) {
            var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let document, error = json::parse(plan, nodes, scratch);
            if error.len == 0 { let routes = json::member(document, "routes"); if routes { var route = routes.first; while route { let module, ok = json::as_string(json::member(route, "module")); if ok && starts_with(module, "page_") && module.len == 69 { append_live_dependency_inputs(data, str(root, "/build/gandr/", module, "/manifest.json")); } route .= route.next; } } }
        }
    } else { append_live_dependency_inputs(data, str(root, "/build/gandr/generated/manifest.json")); }
    let key = build_hash::hex(data); watch_observation.clear(); watch_observation.append(data); watch_trace("source-key", started); return key;
}
fn dev_server_revision(root: const u8[:]) -> u8[64] {
    let out = str(root, "/build/gandr");
    var identity: u8[>..] = []; for name in ["native", "app.wasm", if development_modules() { "application-bridge.js" } else { "public" }, "dev-watch.js"] { var path = str(out, "/", name); if file_exists(path) { digest_path(path, identity); } }
    if site_inputs.len > 0 && !development_modules() { digest_path(str(root, "/", site_inputs), identity); }
    if !selected_site && private_colocated_css() { digest_path(str(out, "/dev-css.js"), identity); }
    return build_hash::hex(identity);
}
fn dev_server_command(root: const u8[:], revision: const u8[:], stylesheet: const u8[:] = "") -> u8[>..] {
    let out = str(root, "/build/gandr");
    var command: u8[>..] = []; command.append("cd "); quoted(command, if site_host.len > 0 { root } else { out }); command.append(" && GANDR_DEV_DEMAND="); command.append(if development_modules() { "1" } else { "0" }); command.append(" GANDR_WATCH_MODULES="); command.append(if development_modules() { "1" } else { "0" }); command.append(" GANDR_WATCH_ASSETS="); quoted(command, out); command.append(" GANDR_DEV_CSS="); quoted(command, str(root, "/", if site_style.len > 0 { site_style } else { "app.css" })); command.append(" GANDR_WATCH_REVISION="); quoted(command, revision);
    command.append(" GANDR_WATCH_COLOCATED_CSS="); quoted(command, stylesheet);
    command.push(' '); quoted(command, str(out, "/native")); command.push(' '); command.append(dev_port()); return command;
}
// Keep each live renderer on its own accepted stylesheet snapshot. A CSS
// edit can update that snapshot in place only when the renderer is unchanged.
fn publish_watch_stylesheet(root: const u8[:], revision: const u8[:], watching: bool) -> u8[>..] {
    if !watching || selected_site || !private_colocated_css() { return []; }
    let out = str(root, "/build/gandr");
    let directory = str(out, "/development");
    reject_symlink(directory); ensure_dir(directory);
    let destination = str(directory, "/colocated-", revision, ".css");
    stage_file(str(out, "/colocated.css"), destination);
    return destination;
}
fn dev_port() -> u8[>..] {
    var port:  u8[>..] = []; if !env("GANDR_DEV_PORT", port) { port.append("5590"); }
    var value: i64     = 0; if port.len != 4 { fail("GANDR_DEV_PORT must be in the reserved range 5575–5599"); }
    for byte in port { if byte < '0' || byte > '9' { fail("invalid GANDR_DEV_PORT"); } value = value * 10 + (byte - '0'); }
    if value < 5575 || value > 5599 { fail("GANDR_DEV_PORT must be in the reserved range 5575–5599"); }
    return port;
}
fn demand_record(path: const u8[:], version: const u8[:], state: const u8[:], revision: const u8[:], message: const u8[:]) {
    var data: u8[>..] = []; data.append("{\"version\":"); json::format_string(data, version); data.append(",\"state\":"); json::format_string(data, state);
    data.append(",\"revision\":"); json::format_string(data, revision); data.append(",\"message\":"); json::format_string(data, message); data.append("}\n");
    if !write_file_atomic(path, data) { fail("cannot publish development demand status"); }
}
fn demand_build(root: const u8[:], tool: const u8[:], route: const u8[:], log: const u8[:]) -> bool {
    let started = watch_trace_start();
    if !write_file(str(root, "/build/gandr/development/compiler.log"), "") { fail("cannot clear compiler diagnostics"); }
    var command: u8[>..] = []; command.append("cd "); quoted(command, root);
    command.append(" && GANDR_DEV_DEMAND=1 GANDR_COORDINATED=1 GANDR_DEMAND_ROUTE="); quoted(command, route); command.push(' '); quoted(command, tool);
    command.append(" build-goose > "); quoted(command, log); command.append(" 2>&1");
    let child = gandr_process_spawn(command, command.len); if child <= 0 { return false; }
    loop {
        let state = gandr_process_poll(child);
        if state != 0 { watch_trace(if route.len > 0 { "requested-build" } else { "prepare-build" }, started); return state == 1000; }
        // Keep collecting source notifications, but notice short builds and
        // failures without an extra fixed 50ms completion delay.
        notifications::wait(10);
    }
}
fn demand_log(path: const u8[:]) -> u8[>..] {
    var bytes: u8[>..] = []; read_file(path, 0, 8192, bytes);
    var end = path.len; while end > 0 && path[end - 1] != '/' { end--; }
    var compiler: u8[>..] = []; read_file(str(path[..end], "compiler.log"), 0, 8192, compiler);
    if compiler.len > 0 { compiler.append(bytes); bytes = copy(compiler); }
    // Bound the serialized browser reply even when every byte needs escaping;
    // keep a valid UTF-8 boundary and retain full diagnostics on disk.
    if bytes.len >= 8192 {
        var cut: i64 = 8191; while cut > 0 && (bytes[cut] & 192) == 128 { cut--; }
        bytes.resize(cut); bytes.append("\n[Diagnostics truncated; see the development logs.]\n");
    }
    return bytes;
}
fn demand_module(root: const u8[:], path: const u8[:]) -> u8[>..] {
    var raw:   u8[>..]         = []; if !read_file(str(root, "/build/gandr/plan.json"), raw) { return []; }
    var nodes: json::Node[>..] = []; var strings: u8[>..] = []; let doc, error = json::parse(raw, nodes, strings); if error.len > 0 { return []; }
    let list = json::member(doc, "routes"); if !list { return []; } var route = list.first;
    while route {
        let target, ok = json::as_string(json::member(route, "path")); let module, valid = json::as_string(json::member(route, "module"));
        if ok && valid && target == path && module.len == 69 && starts_with(module, "page_") {
            for c in module[5..] { if !((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')) { return []; } }
            var result: u8[>..] = []; result.append(module); return result;
        }
        route .= route.next;
    }
    return [];
}
fn demand_batch_ready(root: const u8[:]) -> bool {
    if site_inputs.len == 0 { return true; }
    var raw:   u8[>..]         = []; if !read_file(str(root, "/", site_inputs), raw) { return false; }
    var nodes: json::Node[>..] = []; var strings: u8[>..] = []; let doc, error = json::parse(raw, nodes, strings); if error.len > 0 { return false; }
    let file, supplied = json::as_string(json::member(doc, "generationFile")); if !supplied { return true; }
    let expected, ok = json::as_string(json::member(doc, "generation")); var value: u8[>..] = [];
    return ok && valid_entry(file) && read_file(str(root, "/", file), value) && value == str(expected, "\n");
}
// The producer's completed-batch token supplements the helper's exact source,
// tool and generated-plan fences. Ordinary projects retain full source guards.
fn demand_guard(root: const u8[:], out: u8[>..]&) {
    if site_inputs.len > 0 {
        var raw: u8[>..] = []; if read_file(str(root, "/", site_inputs), raw) {
            var nodes: json::Node[>..] = []; var strings: u8[>..] = []; let doc, error = json::parse(raw, nodes, strings);
            let marker, supplied = json::as_string(json::member(doc, "generationFile"));
            if error.len == 0 && supplied && valid_entry(marker) {
                var token: u8[>..] = []; if read_file(str(root, "/", marker), token) { out.append(build_hash::hex(raw)); out.append(token); return; }
            }
        }
    }
    watch_sources(root, out);
}
fn initial_demand_build(root: const u8[:], tool: const u8[:], log: const u8[:]) -> u8[64] {
    loop {
        var before: u8[>..] = [];
        if site_inputs.len > 0 {
            let deadline = gandr_clock_us() + 10000000;
            while !demand_batch_ready(root) {
                if gandr_clock_us() >= deadline { fail("generated source plan did not finish publishing during development startup"); }
                notifications::wait(25);
            }
            demand_guard(root, before);
        }
        let built = demand_build(root, tool, "", log);
        var key: u8[64] = [0; 64]; if built { key = dev_source_key(root); }
        if site_inputs.len > 0 {
            var after: u8[>..] = []; demand_guard(root, after);
            if before != after || !demand_batch_ready(root) {
                print("Gandr watch: source export changed during startup; retrying discovery");
                continue;
            }
        }
        if !built { write_stderr(demand_log(log)); fail("development discovery failed"); }
        accept_watch_observation();
        return key;
    }
}
fn dev_demand_coordinator(root: const u8[:], tool: const u8[:]) {
    let folder = str(root, "/build/gandr/development"); let inputs = str(folder, "/inputs.json");
    ensure_dir(str(folder, "/requests")); ensure_dir(str(folder, "/status"));
    let discovery_log = str(folder, "/discovery.log");
    if gandr_compiler_capture(str(folder, "/compiler.log")) != 1 { fail("cannot capture resident compiler diagnostics"); }
    ensure_resident_compiler();
    var last = initial_demand_build(root, tool, discovery_log);
    publish_development_modules(root);
    let session = str(gandr_clock_us()); var changes: i64 = 0; var attempted = last; var version = build_hash::hex(str(session, last, changes));
    demand_record(inputs, version, "ready", "", "");
    var server_command = dev_server_command(root, dev_server_revision(root)); var server = gandr_process_spawn(server_command, server_command.len); if server <= 0 { fail("cannot start development server"); }
    notifications::begin(); dev_source_key(root); notifications::transient_directory(str(folder, "/requests")); notifications::finish();
    var scanned = gandr_clock_us(); var prepared = true;
    print("Gandr development watch on http://127.0.0.1:", dev_port(), " (request-driven compilation)");
    loop {
        // Honor the existing 25ms quiet deadline rather than rounding it up
        // to another 100ms tick. Request notifications still wake immediately.
        notifications::wait(if notifications::pending() { min(100, notifications::remaining()) } else { 100 });
        if gandr_process_poll(server) != 0 { write_stderr("gandr: development server exited\n"); return; }
        if (notifications::pending() && notifications::remaining() == 0) || gandr_clock_us() - scanned >= 2000000 {
            notifications::begin(); let current = dev_source_key(root); notifications::transient_directory(str(folder, "/requests")); notifications::checked();
            let armed = notifications::finish(); scanned = gandr_clock_us(); if armed { continue; }
            if (current != last || !prepared) && current != attempted {
                if prepared && page_only_observation(root) && demand_batch_ready(root) {
                    changes++; last = current; attempted = current; version = build_hash::hex(str(session, current, changes)); accept_watch_observation();
                    demand_record(inputs, version, "ready", "", ""); watch_trace("inputs-ready", watch_trace_start());
                    print("Gandr watch: invalidating changed inputs (page-only; no host preparation)");
                } else {
                    changes++; version = build_hash::hex(str(session, current, changes)); prepared = false;
                    demand_record(inputs, version, "building", "", "Preparing changed inputs");
                    if !demand_batch_ready(root) { attempted = [0; 64]; continue; }
                    attempted = current; var before: u8[>..] = [];
                    if !reuse_watch_sources(root, before) { watch_sources(root, before); }
                    ensure_resident_compiler(); print("Gandr watch: invalidating changed inputs (no page compilation)");
                    if !demand_build(root, tool, "", discovery_log) { demand_record(inputs, version, "error", "", demand_log(discovery_log)); continue; }
                    var after: u8[>..] = []; watch_sources(root, after);
                    if before != after { attempted = [0; 64]; continue; }
                    load_build_selection(root); config(root);
                    if !selected_site {
                        if gandr_process_stop(server) != 0 { fail("cannot stop previous filesystem development server"); }
                        write_stderr("gandr: build profile changed; restart gandr dev --watch\n"); return;
                    }
                    publish_development_modules(root);
                    let next_command = dev_server_command(root, dev_server_revision(root));
                    if next_command != server_command {
                        if gandr_process_stop(server) != 0 { fail("cannot stop prior development server"); }
                        server_command.clear(); server_command.append(next_command); server = gandr_process_spawn(server_command, server_command.len);
                        if server <= 0 { fail("cannot restart development server"); }
                    }
                    last = dev_source_key(root); attempted = last; version = build_hash::hex(str(session, last, changes)); prepared = true; accept_watch_observation();
                    demand_record(inputs, version, "ready", "", ""); watch_trace("inputs-ready", watch_trace_start()); print("Gandr watch: inputs ready; waiting for browser demand");
                }
            }
        }
        // A queued browser request cannot bypass an unsettled source edit.
        // Select its generation after the quiet/recovery observation completes.
        if !prepared || notifications::pending() { continue; }
        var names: u8[>..] = []; if !list_dir(str(folder, "/requests"), names) { continue; }
        let files = split(names, '\n');
        for name in files {
            if notifications::pending() { break; }
            if name.len != 73 || !starts_with(name, "page_") || !ends_with(name, ".txt") { continue; }
            let request_file = str(folder, "/requests/", name); var request: u8[>..] = [];
            if gandr_is_symlink(request_file, request_file.len) != 0 || read_file(request_file, 0, 2049, request) < 0 || request.len > 2048 { continue; }
            let newline = find(request, "\n"); if newline != 64 { delete_file(request_file); continue; }
            var target: u8[>..] = []; target.append(request[newline + 1..]);
            let module = demand_module(root, target);
            if request[..newline] != version || module.len == 0 || str(module, ".txt") != name { delete_file(request_file); continue; }
            let status = str(folder, "/status/", module, ".json"); let log = str(folder, "/", module, ".log");
            demand_record(status, version, "building", "", "Building this page"); delete_file(request_file);
            var before: u8[>..] = []; demand_guard(root, before);
            print("Gandr watch: requested ", target);
            let success = demand_build(root, tool, target, log);
            var after: u8[>..] = []; demand_guard(root, after);
            if before != after { demand_record(status, version, "error", "", "Inputs changed during compilation; waiting for fresh inputs"); prepared = false; attempted = [0; 64]; scanned = 0; demand_record(inputs, version, "building", "", "Preparing changed inputs"); break; }
            if !success { demand_record(status, version, "error", "", demand_log(log)); write_stderr(str("gandr: requested build failed for ", target, "; retaining last-good page\n")); continue; }
            publish_development_modules(root);
            var metadata: u8[>..] = []; if !read_file(str(root, "/build/gandr/", module, "/native-module.json"), metadata) { fail("missing requested native module metadata"); }
            var identity: u8[64]  = [0; 64];
            {
                var nodes: json::Node[>..] = []; var strings: u8[>..] = []; let doc, error = json::parse(metadata, nodes, strings);
                let parsed, valid = json::as_string(json::member(doc, "identity")); if error.len > 0 || !valid || parsed.len != 64 { fail("invalid requested native module identity"); }
                for i in 64 { identity[i] = parsed[i]; }
            }
            // Never absorb a late authored edit into the accepted input key.
            // Newly discovered external paths are picked up by the next scan;
            // already-observed project paths do not add duplicate key rows.
            demand_record(status, version, "ready", identity, ""); watch_trace("route-ready", watch_trace_start()); print("Gandr watch: requested page published ", target);
        }
    }
}

fn dev_coordinator(root: const u8[:]) {
    var mode: u8[>..] = []; let watching = env("GANDR_WATCH", mode) && mode == "1";
    mode.clear(); if !watching && !(env("GANDR_DEV_STATE", mode) && mode == "1") { fail("development coordinator requires dev --watch"); }
    if watching { build_config(root); } else { load_build_selection(root); }
    config(root);
    let tool = required_env("GANDR_COORDINATOR_TOOL"); let native = str(root, "/build/gandr/native");
    if watching && selected_site { dev_demand_coordinator(root, tool); return; }
    // Initial and subsequent page batches share the coordinator-owned compiler.
    // The source launcher must not do a separate initial build for --watch.
    if watching {
        if selected_site { ensure_resident_compiler(); }
        var initial: u8[>..] = []; initial.append("cd "); quoted(initial, root); initial.append(" && "); quoted(initial, tool); initial.append(" build-goose"); command_status(initial);
    }
    if !file_exists(native) { fail("development coordinator requires an initial successful build"); }
    let revision = dev_server_revision(root);
    var stylesheet = publish_watch_stylesheet(root, revision, watching);
    var server_command = dev_server_command(root, revision, stylesheet); var server = gandr_process_spawn(server_command, server_command.len); if server <= 0 { fail("cannot start development server"); }
    notifications::begin();
    var last: u8[64] = dev_source_key(root); var attempted: u8[64] = last;
    notifications::finish(); var scanned = gandr_clock_us();
    print("Gandr development watch on http://127.0.0.1:", dev_port());
    loop {
        notifications::wait(notifications::remaining());
        if gandr_process_poll(server) != 0 { write_stderr("gandr: development server exited\n"); return; }
        if notifications::enabled() {
            if notifications::pending() && notifications::remaining() > 0 { continue; }
            if !notifications::pending() && gandr_clock_us() - scanned < 2000000 { continue; }
        }
        notifications::begin();
        let current = dev_source_key(root);
        notifications::checked(); scanned = gandr_clock_us();
        if notifications::finish() { continue; }
        if current == last || current == attempted { continue; }
        if !notifications::enabled() { gandr_process_sleep(25); if dev_source_key(root) != current { continue; } }
        // Retain the authored snapshot separately: discovery can add imported
        // paths during this build without meaning an edit happened mid-build.
        var before: u8[>..] = [];
        if !reuse_watch_sources(root, before) { watch_sources(root, before); }
        if selected_site { ensure_resident_compiler(); }
        attempted = current; var build_command: u8[>..] = []; format(build_command, "cd "); quoted(build_command, root); build_command.append(" && GANDR_COORDINATED=1 "); quoted(build_command, tool); build_command.append(" build-goose");
        print("Gandr watch: rebuilding changed inputs");
        let builder = gandr_process_spawn(build_command, build_command.len); if builder <= 0 { write_stderr("gandr: cannot start development rebuild\n"); continue; }
        var build_state: i32 = 0; loop { notifications::wait(100); build_state = gandr_process_poll(builder); if build_state != 0 { break; } }
        if build_state != 1000 { write_stderr(str("gandr: rebuild failed; retaining current server (status ", build_state, ")\n")); continue; }
        var after: u8[>..] = []; watch_sources(root, after);
        if before != after { write_stderr("gandr: sources changed during build; retrying before publication\n"); continue; }
        publish_development_modules(root);
        let next_revision = dev_server_revision(root);
        let next_stylesheet = publish_watch_stylesheet(root, next_revision, watching);
        let next_command = dev_server_command(root, next_revision, next_stylesheet);
        if next_command != server_command {
            if gandr_process_stop(server) != 0 { write_stderr("gandr: could not stop previous development server\n"); return; }
            server_command.clear(); server_command.append(next_command); server = gandr_process_spawn(server_command, server_command.len); if server <= 0 { fail("rebuilt development server could not start"); }
            if stylesheet.len > 0 && stylesheet != next_stylesheet { assert(delete_file(stylesheet)); }
            stylesheet.clear(); stylesheet.append(next_stylesheet);
        }
        load_build_selection(root); config(root); last = dev_source_key(root); attempted = last;
        print("Gandr watch: build published");
    }
}
fn output_digest(paths: const u8[:]) -> u8[64] {
    var data: u8[>..] = []; var at: i64 = 0;
    while at < paths.len { let start = at; while at < paths.len && paths[at] != '\n' { at++; } let path = paths[start..at]; if path.len > 0 { data.append(path); data.push(':'); if file_exists(path) { digest_path(path, data); } else { data.append("missing"); } data.push('\n'); } at++; }
    return build_hash::hex(data);
}
fn outputs_exist(paths: const u8[:]) -> bool {
    var at: i64 = 0;
    while at < paths.len { let start = at; while at < paths.len && paths[at] != '\n' { at++; } let path = paths[start..at]; if path.len > 0 && !file_exists(path) { return false; } at++; }
    return true;
}
fn append_environment_fingerprint(out: u8[>..]&, name: const u8[:], hash_paths: bool) {
    var value: u8[>..] = []; if !env(name, value) || value.len == 0 { return; }
    out.append(name); out.push('='); out.append(value); out.push('\n');
    if !hash_paths { return; }
    var at: i64 = 0;
    while at < value.len {
        let start = at; while at < value.len && value[at] != ':' { at++; }
        let path = value[start..at]; if path.len > 0 && (is_dir(path) || file_exists(path)) { out.append(path); out.push(':'); digest_path(path, out); out.push('\n'); }
        at++;
    }
}
fn cache_valid(marker: const u8[:], key: const u8[:], outputs: const u8[:]) -> bool {
    if !outputs_exist(outputs) { return false; }
    var raw: u8[>..] = []; if !read_file(marker, raw) { return false; }
    let first = find(raw, "\n"); if first < 0 || raw[..first] != key { return false; }
    var expected = raw[first + 1..]; if expected.len > 0 && expected[expected.len - 1] == '\n' { expected = expected[..expected.len - 1]; }
    var actual: u8[>..] = []; actual.append(output_digest(outputs)); return expected == actual;
}
fn cache_reason(marker: const u8[:], key: const u8[:], outputs: const u8[:]) -> u8[>..] {
    var reason: u8[>..] = [];
    if !outputs_exist(outputs) { reason.append("missing-output"); return reason; }
    var raw: u8[>..] = []; if !read_file(marker, raw) { reason.append("no-cache-marker"); return reason; }
    let first = find(raw, "\n"); if first < 0 || raw[..first] != key { reason.append("inputs-changed"); return reason; }
    let expected = raw[first + 1..]; var actual: u8[>..] = []; actual.append(output_digest(outputs));
    if expected != actual && !(expected.len > 0 && expected[..expected.len - 1] == actual) { reason.append("output-changed"); return reason; }
    reason.append("cache-hit"); return reason;
}
fn json_text(out: u8[>..]&, value: const u8[:]) { json::format_string(out, value); }
fn publish_cache(marker: const u8[:], key: const u8[:], outputs: const u8[:]) {
    if !outputs_exist(outputs) { fail(str("cannot publish consumer cache marker with missing output: ", marker)); }
    var body: u8[>..] = []; body.append(key); body.push('\n'); body.append(output_digest(outputs)); body.push('\n');
    if !write_file_atomic(marker, body) { fail(str("cannot publish consumer cache marker: ", marker)); }
}
fn derived_key(base: const u8[:], label: const u8[:], first: const u8[:], second: const u8[:], third: const u8[:], fourth: const u8[:], fifth: const u8[:]) -> u8[64] {
    var data: u8[>..] = []; data.append("gandr-consumer-stage-v1\n"); data.append(label); data.push('\n'); data.append(base); data.push('\n');
    for path in [first, second, third, fourth, fifth] { if path.len > 0 { data.append(path); data.push(':'); digest_path(path, data); data.push('\n'); } }
    if label == "native" {
        append_environment_fingerprint(data, "CPATH", true); append_environment_fingerprint(data, "C_INCLUDE_PATH", true);
        append_environment_fingerprint(data, "LIBRARY_PATH", true); append_environment_fingerprint(data, "LD_LIBRARY_PATH", true);
        append_environment_fingerprint(data, "GOOSE_CC", false); append_environment_fingerprint(data, "CFLAGS", false); append_environment_fingerprint(data, "LDFLAGS", false);
    }
    return build_hash::hex(data);
}

fn development_modules() -> bool { var flag: u8[>..] = []; return selected_site && env("GANDR_WATCH", flag) && flag == "1"; }
fn publish_development_modules(root: const u8[:]) {
    if !development_modules() { return; } let folder = str(root, "/build/gandr/development"); var pending: u8[>..] = [];
    if !read_file(str(folder, "/pending"), pending) || pending.len != 64 { fail("missing validated route-module publication"); }
    if !write_changed(str(folder, "/current"), pending) { fail("cannot publish route modules"); }
}
fn site_command(root: const u8[:], output: const u8[:], public: const u8[:], check: bool) -> u8[>..] {
    var c: u8[>..] = []; quoted(c, required_env("GANDR_SITE_BUILD"));
    if check { c.append(" --check"); }
    for argument in [root, site_routes, site_shared, output, public] { c.push(' '); quoted(c, argument); }
    if site_inputs.len > 0 { c.append(" --inputs "); quoted(c, str(root, "/", site_inputs)); }
    if site_host.len > 0 { c.append(" --host-root"); }
    return c;
}
fn check_site_project(root: const u8[:]) {
    var temp_storage: u8[64] = [0; 64]; let length = gandr_temp_dir(temp_storage);
    if length <= 0 || length >= temp_storage.len { fail("cannot create isolated site check directory"); }
    let temp = temp_storage[..length]; let prefix = "/tmp/gandr-check-";
    if !starts_with(temp, prefix) { fail("invalid isolated site check path"); }
    var relative: u8[>..] = []; format(relative, "build/gandr/site-check-", temp[prefix.len..]);
    let target = str(root, "/", relative); var public: u8[>..] = []; format(public, relative, "/public/pages");
    var cleanup: u8[>..] = []; cleanup.append("rm -rf -- "); quoted(cleanup, target);
    // JSON captures survive the shell trap until their records are read below.
    if !machine_check { cleanup.push(' '); quoted(cleanup, temp); }
    var c: u8[>..] = []; c.append("trap "); quoted(c, cleanup); c.append(" EXIT; ");
    if machine_check {
        let log = str(temp, "/site.stdout"); let errors = str(temp, "/site.stderr");
        c.append("GANDR_CHECK_CAPTURE="); quoted(c, temp); c.push(' '); c.append(site_command(root, relative, public, true));
        c.append(" >"); quoted(c, log); c.append(" 2>"); quoted(c, errors);
        let status = gandr_exec(c, c.len); var record: u8[>..] = []; read_file(log, record);
        var detail: u8[>..] = []; if status != 0 { detail = native_log_detail(errors); }
        if status != 0 {
            let source_record = native_diagnostics::record(errors, root, "filesystem-site check failed: ");
            cleanup_check(temp);
            if source_record.len > 0 { write_stdout(source_record); exit(1); }
            var nodes: json::Node[>..] = []; var scratch: u8[>..] = [];
            let doc, error = json::parse(record, nodes, scratch);
            let format, valid = json::as_i64(json::member(doc, "format"));
            let severity, severity_ok = json::as_string(json::member(doc, "severity"));
            if error.len == 0 && valid && format == 1 && severity_ok && severity == "error" {
                let located_record = native_diagnostics::from_text(record, root, "");
                if located_record.len > 0 { write_stdout(located_record); exit(1); }
                write_stdout(record); exit(1);
            }
            fail(str("filesystem-site check failed: ", detail));
        }
        cleanup_check(temp);
        if record.len > 0 { fail("filesystem-site check returned unexpected output"); }
        return;
    }
    c.append(site_command(root, relative, public, true)); command_status(c);
    print("Gandr filesystem project is valid: ", root);
}
fn write_changed(path: const u8[:], bytes: const u8[:]) -> bool {
    reject_symlink(path); var existing: u8[>..] = [];
    if read_file(path, existing) && existing == bytes { return true; }
    return write_file_atomic(path, bytes);
}
fn stage_file(source: const u8[:], destination: const u8[:]) {
    reject_symlink(destination); var bytes: u8[>..] = [];
    if !read_file(source, bytes) { fail(str("cannot read consumer file: ", source)); }
    if !write_changed(destination, bytes) { fail(str("cannot stage consumer file: ", source)); }
}
fn stage_native_manifest(repo: const u8[:], destination: const u8[:]) {
    let manifest = str(repo, "/packages/server/native-files.txt");
    if !file_exists(manifest) { fail("missing native file manifest"); }
    ensure_dir(destination);
    stage_file(manifest, str(destination, "/native-files.txt"));
    var raw: u8[>..] = []; if !read_file(manifest, raw) { fail("cannot read native file manifest"); }
    var at:  i64     = 0;
    while at < raw.len {
        let start = at; while at < raw.len && raw[at] != '\n' { at++; }
        let line = raw[start..at]; at++;
        if line.len == 0 || line[0] == '#' { continue; }
        if !valid_entry(line) { fail("native file manifest contains an unsafe path"); }
        if !starts_with(line, "packages/server/") { fail("native manifest entry is outside the server package"); }
        let relative = line[16..];
        let source = str(repo, "/", line); if !file_exists(source) { fail(str("native file manifest entry is missing: ", line)); }
        var slash: i64 = -1; var index: i64 = relative.len - 1;
        while index >= 0 { if relative[index] == '/' { slash = index; break; } index--; }
        if slash >= 0 { ensure_dir(str(destination, "/", relative[..slash])); }
        stage_file(source, str(destination, "/", relative));
    }
}
fn build_gzip_module(source: const u8[:], output: const u8[:], goose: const u8[:], native_std: const u8[:], cc: const u8[:]) {
    let module = str(source, "/gzip_module.goose");
    let binary = str(output, "/gandr-gzip.so"); let marker = str(output, "/cache/gzip");
    var data: u8[>..] = []; data.append("gandr-goose-gzip-v1/debug/shared\n");
    digest_path(module, data); digest_path(str(source, "/third_party/goose_compress"), data);
    for path in [goose, native_std, cc] { digest_path(path, data); }
    for name in ["CPATH", "C_INCLUDE_PATH", "LIBRARY_PATH", "LD_LIBRARY_PATH", "CFLAGS", "LDFLAGS"] { append_environment_fingerprint(data, name, false); }
    let key = build_hash::hex(data);
    ensure_dir(str(output, "/cache"));
    if cache_reason(marker, key, binary) == "cache-hit" { return; }
    let temporary = str(binary, ".candidate"); reject_symlink(binary); reject_symlink(temporary);
    var command: u8[>..] = []; quoted(command, goose); command.append(" build --debug --shared --stdlib "); quoted(command, native_std);
    command.append(" --cc "); quoted(command, cc); command.append(" -o "); quoted(command, temporary); command.push(' '); quoted(command, module); command_status(command, true);
    if !rename_file(temporary, binary) { fail("cannot publish gzip module"); }
    publish_cache(marker, key, binary);
}
fn append_site_package_imports(output: const u8[:], repo: const u8[:], imports: u8[>..]&) {
    var raw:   u8[>..]         = []; if !read_file(str(output, "/plan.json"), raw) { fail("missing filesystem route plan"); }
    var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let doc, error = json::parse(raw, nodes, scratch);
    if error.len > 0 { fail("invalid filesystem route plan"); } let routes = json::member(doc, "routes");
    if !routes || !routes.first { fail("filesystem route plan is empty"); } var route = routes.first;
    while route {
        let module, ok = json::as_string(json::member(route, "module")); if !ok || !starts_with(module, "page_") || module.len != 69 { fail("invalid generated route module"); }
        let manifest = str(output, "/", module, "/manifest.json");
        check_worker_packages(manifest, repo);
        var declarations: u8[>..] = []; package_declarations(manifest, declarations);
        var at:           i64     = 0; while at < declarations.len { let start = at; while at < declarations.len && declarations[at] != '\n' { at++; } let line = declarations[start..at]; at++; if line.len > 0 && find(imports, str(line, "\n")) < 0 { imports.append(line); imports.push('\n'); } }
        route .= route.next;
    }
}
// Hash the generated inputs that the filesystem host actually consumes.  The
// native host is assembled from every route's package declarations, so the
// route module directories and their resolved package roots must participate
// in the link key even when the authored host source is unchanged.
fn append_site_native_generated_inputs(output: const u8[:], data: u8[>..]&) {
    var plan: u8[>..] = []; if !read_file(str(output, "/plan.json"), plan) { fail("missing filesystem route plan for native cache"); }
    data.append("site-plan:"); data.append(build_hash::hex(plan)); data.push('\n');
    var public_module: u8[>..] = []; format(public_module, output, "/public_assets.goose"); if !file_exists(public_module) { fail("missing generated public asset table"); } data.append("public-assets-module:"); digest_path(public_module, data); data.push('\n');
    var public_tree:   u8[>..] = []; format(public_tree, output, "/public-assets"); if !is_dir(public_tree) { fail("missing generated public asset tree"); } data.append("public-assets-tree:"); digest_path(public_tree, data); data.push('\n');
    for name in ["manifest.json", "routes.goose"] { var central: u8[>..] = []; format(central, output, "/", name); if !file_exists(central) { fail(str("missing generated site host input: ", name)); } data.append("site-generated:"); data.append(name); data.push(':'); digest_path(central, data); data.push('\n'); }
    var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let doc, error = json::parse(plan, nodes, scratch);
    if error.len > 0 { fail("invalid filesystem route plan for native cache"); } let routes = json::member(doc, "routes");
    if !routes || !routes.first { fail("filesystem route plan is empty for native cache"); } var route = routes.first;
    while route {
        let module, ok = json::as_string(json::member(route, "module")); if !ok || !starts_with(module, "page_") || module.len != 69 { fail("invalid generated route module for native cache"); }
        var module_path: u8[>..] = []; format(module_path, output, "/", module);
        data.append("route-model:"); data.append(module); data.push(':'); digest_path(str(module_path, "/", module, ".goose"), data); data.push('\n');
        var forwarder: u8[>..] = []; format(forwarder, output, "/", module, ".goose"); if !file_exists(forwarder) { fail(str("missing generated route forwarder: ", module)); } data.append("route-forwarder:"); data.append(module); data.push(':'); digest_path(forwarder, data); data.push('\n');
        append_goose_packages(data, str(module_path, "/manifest.json"));
        route .= route.next;
    }
}
fn site_native_key(output: const u8[:], application: const u8[:], build_file: const u8[:], exec_c: const u8[:], transport: const u8[:], ports: const u8[:], routing: const u8[:], goose: const u8[:], native_std: const u8[:], cc: const u8[:]) -> u8[64] {
    var data: u8[>..] = []; data.append("gandr-filesystem-site-native-v2\n");
    if development_modules() {
        // Stable host ABI and static host assets; route membership/models,
        // source snapshots and versioned Wasm are loaded through data snapshots.
        for file in ["routes.goose", "public_assets.goose", "public-assets", "development/modules/module_loader.goose", "development/modules/module_loader.build", "development/modules/page_loader.c"] { digest_path(str(output, "/", file), data); }
    } else { append_site_native_generated_inputs(output, data); }
    if site_inputs.len > 0 { var raw: u8[>..] = []; if !read_file(str(output, "/native-inputs.json"), raw) { fail("missing declared native input list"); }
        var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let doc, error = json::parse(raw, nodes, scratch); if error.len > 0 { fail("invalid native input list"); }
        let entries = json::member(doc, "files"); if entries { var item = entries.first; while item { let path, ok = json::as_string(item); if !ok || !valid_entry(path) { fail("invalid native input path"); } digest_path(str(required_env("GANDR_PROJECT_ROOT"), "/", path), data); item .= item.next; } }
    }
    for file in ["rendering.goose", "development/application_dev.goose", "framework/native-files.txt", "framework/native", "framework/third_party/picohttpparser"] { digest_path(str(output, "/", file), data); }
    if site_host.len == 0 {
        digest_path(str(output, "/sha256.goose"), data);
        digest_path(str(output, "/framework/third_party/goose_compress"), data);
    }
    for path in [application, build_file, exec_c, transport, ports, routing, goose, native_std, cc] { data.append("host-input:"); data.append(path); data.push(':'); digest_path(path, data); data.push('\n'); }
    append_environment_fingerprint(data, "CPATH", true); append_environment_fingerprint(data, "C_INCLUDE_PATH", true);
    append_environment_fingerprint(data, "LIBRARY_PATH", true); append_environment_fingerprint(data, "LD_LIBRARY_PATH", true);
    append_environment_fingerprint(data, "GOOSE_CC", false); append_environment_fingerprint(data, "CFLAGS", false); append_environment_fingerprint(data, "LDFLAGS", false);
    return build_hash::hex(data);
}
fn build_site_consumer(root: const u8[:]) {
    var state_mode: u8[>..] = []; if env("GANDR_DEV_STATE", state_mode) && state_mode == "1" { fail("state-preserving replacement currently requires the single-root resumable profile"); }
    let repo = required_env("GANDR_REPO_ROOT"); let out = str(root, "/build/gandr");
    reject_symlink(str(root, "/build")); reject_symlink(out); ensure_dir(out);
    var source_plan: u8[>..] = []; if site_inputs.len > 0 && !read_file(str(root, "/", site_inputs), source_plan) { fail("cannot read source plan"); }
    start_build_output(out, 3); build_output::stage("Pages");
    command_status(site_command(root, "build/gandr", "build/gandr/public/pages", false), true); trace_phase("site-build");
    var demand_mode: u8[>..] = []; var demand_target: u8[>..] = []; var coordinated_demand: u8[>..] = [];
    if development_modules() && env("GANDR_DEV_DEMAND", demand_mode) && demand_mode == "1" && env("GANDR_DEMAND_ROUTE", demand_target) && demand_target.len > 0 && env("GANDR_COORDINATED", coordinated_demand) && coordinated_demand == "1" {
        // Discovery already prepared the stable host for this input generation.
        // The page helper closes exact source/tool/batch fences; the coordinator
        // alone promotes its pending snapshot after its outer guard succeeds.
        build_output::finish(true); return;
    }
    build_output::advance("Pages"); build_output::stage("Native host");
    var host:      u8[>..] = []; if !development_modules() { append_site_package_imports(out, repo, host); } else { host.append("import module_loader from \"./development/modules\";\n"); } host.append("import public_assets;\n");
    var canonical: u8[>..] = []; if !read_file(str(repo, "/packages/server/site_application.goose"), canonical) { fail("missing canonical filesystem host"); }
    append_worker_launcher(repo, canonical);
    let local_policy = replace_all(canonical, "import http_policy from \"./native\";", "import http_policy from \"./framework/native\";");
    let local_codec = replace_all(local_policy, "import gzip_response from \"./native/gzip_response\";", "import gzip_response from \"./framework/native/gzip_response\";");
    host.append(replace_all(local_codec, "import compress from \"./third_party/goose_compress\";", "import compress from \"./framework/third_party/goose_compress\";"));
    if !write_changed(str(out, "/site_application.goose"), host) { fail("cannot stage filesystem host"); }
    var host_rules: u8[>..] = []; if !read_file(str(repo, "/packages/server/site_application.build"), host_rules) { fail("missing filesystem host build rules"); }
    let exec_rules = replace_all(host_rules, "../cli/gandr_exec.c", "gandr_exec.c");
    let local_rules = replace_all(exec_rules, "\"transport.c\"", "\"framework/transport.c\"");
    if !write_changed(str(out, "/site_application.build"), local_rules) { fail("cannot stage filesystem host build rules"); }
    ensure_dir(str(out, "/development")); stage_file(str(repo, "/packages/server/development/application_dev.goose"), str(out, "/development/application_dev.goose"));
    if development_modules() {
        ensure_dir(str(out, "/development/modules"));
        for name in ["module_loader.goose", "module_loader.build"] { stage_file(str(repo, "/packages/server/development/modules/", name), str(out, "/development/modules/", name)); }
        stage_file(str(repo, "/packages/server/development/modules/page_loader.c"), str(out, "/development/modules/page_loader.c"));
    }
    stage_file(str(repo, "/packages/browser/dev-watch.js"), str(out, "/dev-watch.js"));
    stage_file(str(repo, "/packages/browser/dev-css.js"), str(out, "/dev-css.js"));
    stage_file(str(repo, "/packages/cli/gandr_exec.c"), str(out, "/gandr_exec.c"));
    // Server source owns a native/ header directory; out/native is the executable.
    let framework = str(out, "/framework"); reject_symlink(framework); ensure_dir(framework);
    stage_file(str(repo, "/packages/server/transport.c"), str(framework, "/transport.c"));
    stage_native_manifest(repo, framework);
    stage_file(str(repo, "/build/config/ports.goose"), str(out, "/ports.goose"));
    stage_file(str(repo, "/packages/routing/routing.goose"), str(out, "/routing.goose"));
    if site_host.len == 0 { stage_file(str(repo, "/packages/compiler/sha256.goose"), str(out, "/sha256.goose")); } else if file_exists(str(out, "/sha256.goose")) { assert(delete_file(str(out, "/sha256.goose"))); }
    stage_file(str(repo, "/packages/browser/solid-bridge.js"), str(out, "/application-bridge.js"));
    ensure_dir(str(out, "/vendor"));
    for name in ["runtime.js", "memory.js", "float.js", "math.js", "LICENSE"] { stage_file(str(repo, "/packages/browser/vendor/", name), str(out, "/vendor/", name)); }
    var cache: u8[>..] = []; format(cache, out, "/cache"); reject_symlink(cache); var mkdir: u8[>..] = []; format(mkdir, "mkdir -p "); quoted(mkdir, cache); command_status(mkdir);
    let goose = required_env("GANDR_GOOSE"); let native_std = required_env("GANDR_NATIVE_STDLIB"); let cc = required_env("GANDR_CC");
    var native:        u8[>..] = []; format(native, out, "/native"); reject_symlink(native);
    var native_marker: u8[>..] = []; format(native_marker, cache, "/site-native"); var native_outputs: u8[>..] = []; native_outputs.append(native);
    trace_phase("host-staging");
    let host_entry = if site_host.len > 0 { str(root, "/", site_host) } else { str(out, "/site_application.goose") };
    let host_rules_entry = if site_host.len > 0 { str(host_entry[..host_entry.len - 6], ".build") } else { str(out, "/site_application.build") };
    build_gzip_module(framework, out, goose, native_std, cc);
    let native_key = site_native_key(out, host_entry, host_rules_entry, str(out, "/gandr_exec.c"), str(framework, "/transport.c"), str(out, "/ports.goose"), str(out, "/routing.goose"), goose, native_std, cc);
    trace_phase("native-input-key");
    let native_reason = cache_reason(native_marker, native_key, native_outputs); let native_reused = native_reason == "cache-hit"; trace_phase("native-output-check");
    if !native_reused { var c: u8[>..] = []; quoted(c, goose); c.append(" build --debug --stdlib "); quoted(c, native_std); c.append(" --cc "); quoted(c, cc); c.append(" -o "); quoted(c, native); c.push(' '); quoted(c, host_entry); command_status(c, true); if site_native_key(out, host_entry, host_rules_entry, str(out, "/gandr_exec.c"), str(framework, "/transport.c"), str(out, "/ports.goose"), str(out, "/routing.goose"), goose, native_std, cc) != native_key { fail("filesystem native cache inputs changed during link"); } publish_cache(native_marker, native_key, native_outputs); }
    var report: u8[>..] = []; report.append("{\"profile\":\"filesystem-site\",\"routes\":\"manifest.json\",\"native\":\"native\",\"nativeHost\":\""); report.append(if native_reused { "reused" } else { "built" }); report.append("\",\"reason\":"); json_text(report, native_reason); report.append("}\n"); if !write_file_atomic(str(out, "/build-report.json"), report) { fail("cannot publish filesystem build report"); }
    if site_inputs.len > 0 { var current: u8[>..] = []; if !read_file(str(root, "/", site_inputs), current) || current != source_plan { fail("generated source plan changed during build"); }
        var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let doc, error = json::parse(current, nodes, scratch); if error.len > 0 { fail("invalid source plan"); }
        let marker, ok = json::as_string(json::member(doc, "generationFile")); if ok { let generation, valid = json::as_string(json::member(doc, "generation")); var bytes: u8[>..] = []; if !valid || !valid_entry(marker) || !read_file(str(root, "/", marker), bytes) || bytes != str(generation, "\n") { fail("source generation changed during native build"); } }
    }
    var coordinated: u8[>..] = []; if !(env("GANDR_COORDINATED", coordinated) && coordinated == "1") { publish_development_modules(root); }
    trace_phase("native-build-and-report");
    build_output::advance("Native host"); build_output::stage("Prerender");
    var watch_mode: u8[>..] = [];
    if site_host.len == 0 && !(env("GANDR_WATCH", watch_mode) && watch_mode == "1") {
        publish_site_files(root, "prerender", "--prerender");
    }
    build_output::advance("Prerender"); build_output::finish(true);
    print("Built Goose filesystem site: ", out);
    if site_host.len > 0 || (env("GANDR_WATCH", watch_mode) && watch_mode == "1") { print("Gandr watch: static rendering skipped (request-time development SSR)"); }
    trace_phase("prerender");
}

fn build_consumer(root: const u8[:]) {
    trace_phase("start"); build_config(root); config(root); trace_phase("configuration");
    if selected_site { build_site_consumer(root); return; }
    let repo = required_env("GANDR_REPO_ROOT");
    let gsxc = required_env("GANDR_GSXC");
    let goose = required_env("GANDR_GOOSE");
    let wasm = required_env("GANDR_WASM");
    let native_std = required_env("GANDR_NATIVE_STDLIB");
    let wasm_std = required_env("GANDR_WASM_STDLIB");
    let cc = required_env("GANDR_CC");
    var binding_root: u8[>..] = []; if !env("GANDR_BROWSER_BINDINGS", binding_root) || binding_root.len == 0 { binding_root = str(repo, "/build/browser-bindings"); }
    let bindings_before = browser_binding_key(repo);
    let with_colocated_css = private_colocated_css();
    let with_sync_owner = private_sync_owner();
    var dev_flag:   u8[>..] = []; let dev_mode = env("GANDR_DEV_MODE", dev_flag) && dev_flag == "1";
    var state_flag: u8[>..] = []; let dev_state_mode = dev_mode && env("GANDR_DEV_STATE", state_flag) && state_flag == "1";
    if application_workers > 1 && dev_mode { fail("application workers require a non-watch native build"); }
    if dev_mode { var dev_path: u8[>..] = []; if !env("GANDR_DEV_CSS", dev_path) || dev_path.len == 0 || dev_path[0] != '/' { fail("GANDR_DEV_CSS must be an absolute source path in dev mode"); } }
    var build_root:       u8[>..] = []; format(build_root, root, "/build"); reject_symlink(build_root);
    var output_root:      u8[>..] = []; format(output_root, root, "/build/gandr"); reject_symlink(output_root);
    var pre_generated:    u8[>..] = []; format(pre_generated, root, "/build/gandr/generated"); reject_symlink(pre_generated);
    var pre_framework:    u8[>..] = []; format(pre_framework, root, "/build/gandr/framework"); reject_symlink(pre_framework);
    var pre_config:       u8[>..] = []; format(pre_config, root, "/build/gandr/framework/config"); reject_symlink(pre_config);
    var pre_cache:        u8[>..] = []; format(pre_cache, root, "/build/gandr/cache"); reject_symlink(pre_cache);
    var cache:            u8[>..] = []; cache.append(pre_cache); var cache_command: u8[>..] = []; cache_command.append("mkdir -p "); quoted(cache_command, cache); command_status(cache_command);
    var compile_snapshot: u8[64]  = compile_input_snapshot(root, repo, str(root, "/build/gandr/generated/manifest.json"), gsxc, goose, wasm, native_std, wasm_std, cc);
    var key:              u8[64]  = input_key(root, entry_path, str(root, "/build/gandr/generated/manifest.json"), repo, gsxc, goose, wasm, native_std, wasm_std, cc);
    if dev_state_mode { key = derived_key(key, "dev-state", gsxc, "", "", "", ""); }
    var generated:  u8[>..] = []; format(generated, root, "/build/gandr/generated");
    var framework:  u8[>..] = []; format(framework, root, "/build/gandr/framework");
    var config_dir: u8[>..] = []; format(config_dir, framework, "/config");
    var out:        u8[>..] = []; format(out, root, "/build/gandr");
    reject_symlink(generated); reject_symlink(framework); reject_symlink(config_dir); reject_symlink(out); reject_symlink(cache);
    var command: u8[>..] = [];
    format(command, "mkdir -p "); quoted(command, generated); command.append(" "); quoted(command, config_dir); command.append(" "); quoted(command, out); command_status(command);

    start_build_output(out, 4); build_output::stage("GSX");
    var client:   u8[>..] = []; format(client, generated, "/client.goose");
    var model:    u8[>..] = []; format(model, generated, "/app_model.goose");
    var manifest: u8[>..] = []; format(manifest, generated, "/manifest.json");
    let generated_css = str(generated, "/colocated.css");
    let generated_owner = str(generated, "/app_model_owner.goose");
    var dev_state:  u8[>..] = []; format(dev_state, generated, "/dev-state.json");
    var gsx_marker: u8[>..] = []; format(gsx_marker, cache, "/gsx"); var gsx_outputs: u8[>..] = []; format(gsx_outputs, model, "\n", client, "\n", manifest); if dev_state_mode { gsx_outputs.push('\n'); gsx_outputs.append(dev_state); }
    if with_colocated_css { format(gsx_outputs, "\n", generated_css); }
    if with_sync_owner { reject_symlink(generated_owner); format(gsx_outputs, "\n", generated_owner); }
    let gsx_reason = cache_reason(gsx_marker, key, gsx_outputs); let gsx_reused = gsx_reason == "cache-hit";
    if !gsx_reused {
        command.clear(); quoted(command, gsxc); command.push(' '); quoted(command, entry_path); command.append(" --out "); quoted(command, generated); command.append(" --namespace app_model");
        consumer_gsx_profile(command);
        if dev_state_mode { command.append(" --dev-state"); }
        command_status(command, true);
        // The installed native CLI points at the compiled gsxc binary rather
        // than the contributor shell wrapper. Stage the generated browser
        // binding closure explicitly so ref-enabled clients resolve the same
        // Handle/Outcome modules in both launch paths.
        for name in ["browser.goose", "browser_runtime.goose", "browser-host.js", "bindings.js", "manifest.json"] {
            let binding = str(binding_root, "/", name);
            if file_exists(binding) { stage_file(binding, str(generated, "/", if name == "manifest.json" { "browser-bindings-manifest.json" } else { name })); }
        }
        if compile_input_snapshot(root, repo, manifest, gsxc, goose, wasm, native_std, wasm_std, cc) != compile_snapshot { fail("consumer compile input changed during GSX build"); } var fresh_dependencies: u8[>..] = []; if !append_gsx_dependencies(fresh_dependencies, manifest) { fail("GSX compiler did not publish a fresh verified dependency manifest"); } key = input_key(root, entry_path, manifest, repo, gsxc, goose, wasm, native_std, wasm_std, cc); if dev_state_mode { key = derived_key(key, "dev-state", gsxc, "", "", "", ""); } publish_cache(gsx_marker, key, gsx_outputs); }
    let uses_refs = application_has_refs(manifest);
    if uses_refs {
        // Verify/repair the matched compile closure even on a GSX cache hit.
        for name in ["browser.goose", "browser_runtime.goose", "browser-host.js", "bindings.js", "manifest.json"] {
            stage_file(str(binding_root, "/", name), str(generated, "/", if name == "manifest.json" { "browser-bindings-manifest.json" } else { name }));
        }
    }
    if browser_binding_key(repo) != bindings_before { fail("browser binding inputs changed during app build"); }
    // Styling edits invalidate authored GSX and published assets. The C and
    // Wasm stages consume the generated model/client and the same toolchain,
    // runtime, binding and package closure as the raw key.
    var render_key = key;
    if with_colocated_css {
        render_key = input_key(root, client, manifest, repo, gsxc, goose, wasm, native_std, wasm_std, cc, model);
        if dev_state_mode { render_key = derived_key(render_key, "dev-state", gsxc, "", "", "", ""); }
    }
    build_output::advance("GSX"); build_output::stage("Browser Wasm");
    var app_wasm:    u8[>..] = []; format(app_wasm, generated, "/app.wasm");
    var wasm_marker: u8[>..] = []; format(wasm_marker, cache, "/wasm"); var wasm_outputs: u8[>..] = []; wasm_outputs.append(app_wasm);
    let wasm_reason = cache_reason(wasm_marker, render_key, wasm_outputs); let wasm_reused = wasm_reason == "cache-hit";
    if !wasm_reused { command.clear(); quoted(command, wasm); command.append(" "); quoted(command, client); command.append(" --stdlib "); quoted(command, wasm_std); command.append(" -O2 --wasm-max-pages 256 -o "); quoted(command, app_wasm); command_status(command, true); let after_key_base = input_key(root, entry_path, manifest, repo, gsxc, goose, wasm, native_std, wasm_std, cc); let after_key = if dev_state_mode { derived_key(after_key_base, "dev-state", gsxc, "", "", "", "") } else { after_key_base }; if after_key != key && (!dev_state_mode || with_colocated_css) { fail("consumer cache input changed during Wasm build"); }
        if with_colocated_css {
            let after_render_base = input_key(root, client, manifest, repo, gsxc, goose, wasm, native_std, wasm_std, cc, model);
            let after_render_key = if dev_state_mode { derived_key(after_render_base, "dev-state", gsxc, "", "", "", "") } else { after_render_base };
            if after_render_key != render_key { fail("consumer generated inputs changed during Wasm build"); }
        }
        publish_cache(wasm_marker, render_key, wasm_outputs); }

    build_output::advance("Browser Wasm"); build_output::stage("Native host");
    var application: u8[>..] = []; format(application, framework, "/application.goose");
    reject_symlink(application);
    var source:      u8[>..] = []; format(source, repo, "/packages/server/application.goose");
    var transport:   u8[>..] = []; format(transport, repo, "/packages/server/transport.c");
    var ports:       u8[>..] = []; format(ports, repo, "/build/config/ports.goose");
    var host_source: u8[>..] = []; if !read_file(source, host_source) { fail("cannot read native host source"); }
    append_worker_launcher(repo, host_source);
    check_worker_packages(manifest, repo);
    var package_imports: u8[>..] = []; package_declarations(manifest, package_imports);
    var with_packages:   u8[>..] = []; with_packages.append(package_imports); with_packages.append(host_source); host_source.clear(); host_source.append(with_packages);
    let with_model = replace_all(host_source, "import app_model;", "import app_model from \"../generated\";");
    host_source.clear(); host_source.append(with_model);
    let with_ports = replace_all(host_source, "import ports;", "import ports from \"./config\";");
    host_source.clear(); host_source.append(with_ports);
    if !write_changed(application, host_source) { fail("cannot write staged native host"); }
    command.clear(); format(command, "cp "); quoted(command, transport); command.append(" "); quoted(command, framework); command.append("/transport.c"); command_status(command);
    var build_file: u8[>..] = []; format(build_file, framework, "/application.build");
    reject_symlink(build_file);
    var canonical_build: u8[>..] = []; format(canonical_build, repo, "/packages/server/application.build");
    var build_bytes:     u8[>..] = []; if !read_file(canonical_build, build_bytes) { fail("cannot read canonical application build file"); }
    if !write_changed(build_file, build_bytes) { fail("cannot stage consumer build file"); }
    command.clear(); format(command, "cp "); quoted(command, ports); command.append(" "); quoted(command, config_dir); command.append("/ports.goose"); command_status(command);
    var native: u8[>..] = []; format(native, out, "/native");
    reject_symlink(native);
    var native_marker: u8[>..] = []; format(native_marker, cache, "/native"); var native_outputs: u8[>..] = []; native_outputs.append(native);
    ensure_dir(str(framework, "/development")); stage_file(str(repo, "/packages/server/development/application_dev.goose"), str(framework, "/development/application_dev.goose"));
    stage_native_manifest(repo, framework);
    stage_file(str(repo, "/packages/browser/dev-watch.js"), str(out, "/dev-watch.js"));
    stage_file(str(repo, "/packages/browser/dev-css.js"), str(out, "/dev-css.js"));
    build_gzip_module(framework, out, goose, native_std, cc);
    let host_key = application_host_key(render_key, repo, framework);
    var native_key: u8[64] = derived_key(host_key, "native-v3", application, canonical_build, transport, ports, model);
    let native_reason = cache_reason(native_marker, native_key, native_outputs); let native_reused = native_reason == "cache-hit";
    if !native_reused { command.clear(); quoted(command, goose); command.append(" build --debug --stdlib "); quoted(command, native_std); command.append(" --cc "); quoted(command, cc); command.append(" -o "); quoted(command, native); command.append(" "); quoted(command, application); command_status(command, true); let after_key_base = input_key(root, entry_path, manifest, repo, gsxc, goose, wasm, native_std, wasm_std, cc); let after_key = if dev_state_mode { derived_key(after_key_base, "dev-state", gsxc, "", "", "", "") } else { after_key_base }; if after_key != key && (!dev_state_mode || with_colocated_css) { fail("consumer cache input changed during native build"); }
        if with_colocated_css {
            let after_render_base = input_key(root, client, manifest, repo, gsxc, goose, wasm, native_std, wasm_std, cc, model);
            let after_render_key = if dev_state_mode { derived_key(after_render_base, "dev-state", gsxc, "", "", "", "") } else { after_render_base };
            if after_render_key != render_key { fail("consumer generated inputs changed during native build"); }
        }
        if derived_key(application_host_key(render_key, repo, framework), "native-v3", application, canonical_build, transport, ports, model) != native_key { fail("native application inputs changed during link"); } publish_cache(native_marker, native_key, native_outputs); }

    build_output::advance("Native host"); build_output::stage("Assets");
    var source_out:     u8[>..] = []; format(source_out, out, "/App.gsx");
    var wasm_out:       u8[>..] = []; format(wasm_out, out, "/app.wasm");
    var bridge_out:     u8[>..] = []; format(bridge_out, out, "/application-bridge.js");
    var dev_state_out:  u8[>..] = []; format(dev_state_out, out, "/dev-state.json");
    var bridge:         u8[>..] = []; format(bridge, repo, "/packages/browser/solid-bridge.js");
    var dev_reload:     u8[>..] = []; format(dev_reload, repo, "/packages/browser/dev-reload.js");
    var dev_reload_out: u8[>..] = []; format(dev_reload_out, out, "/dev-reload.js");
    var dev_css_js:     u8[>..] = []; format(dev_css_js, repo, "/packages/browser/dev-css.js");
    var dev_css_js_out: u8[>..] = []; format(dev_css_js_out, out, "/dev-css.js");
    if !dev_mode && file_exists(dev_css_js_out) { assert(delete_file(dev_css_js_out)); }
    if !dev_state_mode && file_exists(dev_state_out) { assert(delete_file(dev_state_out)); }
    if !dev_state_mode && file_exists(dev_reload_out) { assert(delete_file(dev_reload_out)); }
    var css: u8[>..] = []; format(css, root, "/app.css"); var css_out: u8[>..] = []; format(css_out, out, "/app.css");
    let colocated_css_out = str(out, "/colocated.css");
    var vendor:        u8[>..] = []; format(vendor, out, "/vendor");
    var vendor_source: u8[>..] = []; format(vendor_source, repo, "/packages/browser/vendor");
    command.clear(); format(command, "mkdir -p "); quoted(command, vendor); command_status(command);
    reject_symlink(vendor);
    var asset_key: u8[64] = key;
    if file_exists(css) { asset_key = derived_key(key, "assets", bridge, css, entry_path, app_wasm, vendor_source); }
    else { asset_key = derived_key(key, "assets", bridge, entry_path, app_wasm, vendor_source, ""); }
    if dev_state_mode { asset_key = derived_key(asset_key, "dev-state", dev_state, dev_reload, "", "", ""); }
    if dev_mode { asset_key = derived_key(asset_key, "dev-css", dev_css_js, "", "", "", ""); }
    if with_colocated_css { asset_key = derived_key(asset_key, "colocated-css", generated_css, "", "", "", ""); }
    var assets_marker:  u8[>..] = []; format(assets_marker, cache, "/assets");
    var assets_outputs: u8[>..] = []; format(assets_outputs, source_out, "\n", wasm_out, "\n", bridge_out, "\n", css_out, "\n", vendor, "/runtime.js\n", vendor, "/memory.js\n", vendor, "/float.js\n", vendor, "/math.js\n", vendor, "/LICENSE"); if dev_state_mode { assets_outputs.push('\n'); assets_outputs.append(dev_state_out); assets_outputs.push('\n'); assets_outputs.append(dev_reload_out); }
    for name in ["bindings.js", "browser-host.js"] {
        let destination = str(out, "/", name); reject_symlink(destination);
        if uses_refs { assets_outputs.push('\n'); assets_outputs.append(destination); }
        else if file_exists(destination) && !delete_file(destination) { fail("cannot retire unused ref binding asset"); }
    }
    if dev_mode { assets_outputs.push('\n'); assets_outputs.append(dev_css_js_out); assets_outputs.push('\n'); }
    if with_colocated_css { format(assets_outputs, "\n", colocated_css_out); }
    let assets_reason = cache_reason(assets_marker, asset_key, assets_outputs); let assets_reused = assets_reason == "cache-hit";
    if !assets_reused {
        if uses_refs { for name in ["bindings.js", "browser-host.js"] { stage_file(str(binding_root, "/", name), str(out, "/", name)); } }
        command.clear(); format(command, "cp "); quoted(command, entry_path); command.append(" "); quoted(command, source_out); command_status(command);
        command.clear(); format(command, "cp "); quoted(command, app_wasm); command.append(" "); quoted(command, wasm_out); command_status(command);
        command.clear(); format(command, "cp "); quoted(command, bridge); command.append(" "); quoted(command, bridge_out); command_status(command);
        if dev_state_mode { command.clear(); format(command, "cp "); quoted(command, dev_state); command.append(" "); quoted(command, dev_state_out); command_status(command); }
        if dev_state_mode { command.clear(); format(command, "cp "); quoted(command, dev_reload); command.append(" "); quoted(command, dev_reload_out); command_status(command); }
        if dev_mode { command.clear(); format(command, "cp "); quoted(command, dev_css_js); command.append(" "); quoted(command, dev_css_js_out); command_status(command); }
        command.clear(); format(command, "if [ -f "); quoted(command, css); format(command, " ]; then cp "); quoted(command, css); format(command, " "); quoted(command, css_out); command.append("; else : > "); quoted(command, css_out); command.append("; fi"); command_status(command);
        if with_colocated_css { stage_file(generated_css, colocated_css_out); }
        for name in ["runtime.js", "memory.js", "float.js", "math.js", "LICENSE"] {
            var input:        u8[>..] = []; format(input, repo, "/packages/browser/vendor/", name);
            var destination:  u8[>..] = []; format(destination, vendor, "/", name);
            var copy_command: u8[>..] = []; format(copy_command, "cp "); quoted(copy_command, input); copy_command.append(" "); quoted(copy_command, destination); command_status(copy_command);
        }
        let after_asset_base = if file_exists(css) { derived_key(key, "assets", bridge, css, entry_path, app_wasm, vendor_source) } else { derived_key(key, "assets", bridge, entry_path, app_wasm, vendor_source, "") };
        let after_state_key = if dev_state_mode { derived_key(after_asset_base, "dev-state", dev_state, dev_reload, "", "", "") } else { after_asset_base };
        let after_dev_key = if dev_mode { derived_key(after_state_key, "dev-css", dev_css_js, "", "", "", "") } else { after_state_key };
        let after_asset_key = if with_colocated_css { derived_key(after_dev_key, "colocated-css", generated_css, "", "", "", "") } else { after_dev_key };
        if after_asset_key != asset_key || browser_binding_key(repo) != bindings_before { fail("consumer cache input changed during asset build"); }
        publish_cache(assets_marker, asset_key, assets_outputs);
    }
    if with_colocated_css {
        var fresh_dependencies: u8[>..] = [];
        if !append_gsx_dependencies(fresh_dependencies, manifest) { fail("consumer GSX dependencies changed during asset build"); }
    } else {
        for path in [generated_css[..], colocated_css_out[..]] {
            reject_symlink(path);
            if file_exists(path) && !delete_file(path) { fail("cannot retire generated colocated stylesheet"); }
        }
    }
    if !with_sync_owner && file_exists(generated_owner) {
        reject_symlink(generated_owner);
        if !delete_file(generated_owner) { fail("cannot retire generated synchronous owner"); }
    }
    var report: u8[>..] = []; report.append("{\"profile\":\"resumable\",\"stages\":[");
    report.append("{\"stage\":\"gsx\",\"status\":\""); report.append(if gsx_reused { "reused" } else { "built" }); report.append("\",\"reason\":"); json_text(report, gsx_reason); report.append("},");
    report.append("{\"stage\":\"wasm\",\"status\":\""); report.append(if wasm_reused { "reused" } else { "built" }); report.append("\",\"reason\":"); json_text(report, wasm_reason); report.append("},");
    report.append("{\"stage\":\"native-host\",\"status\":\""); report.append(if native_reused { "reused" } else { "built" }); report.append("\",\"reason\":"); json_text(report, native_reason); report.append("},");
    report.append("{\"stage\":\"assets\",\"status\":\""); report.append(if assets_reused { "reused" } else { "built" }); report.append("\",\"reason\":"); json_text(report, assets_reason); report.append("}]}"); report.push('\n');
    var report_path: u8[>..] = []; format(report_path, out, "/build-report.json"); if !write_file_atomic(report_path, report) { fail("cannot write consumer build report"); }
    build_output::advance("Assets"); build_output::finish(true);
    print("Built Goose consumer app: ", out);
}
fn new_project() {
    var root:        u8[>..] = []; env("GANDR_NEW_PATH", root);
    var selected:    u8[>..] = []; if !env("GANDR_NEW_TEMPLATE", selected) { selected.append("minimal"); }
    var extension:   u8[>..] = []; env("GANDR_NEW_WITH", extension);
    var interactive: u8[>..] = []; env("GANDR_NEW_INTERACTIVE", interactive);
    if interactive == "1" {
        var answers = scaffold_questions::Answers {};
        scaffold_questions::ask(answers, root, selected, extension);
        if !answers.accepted { return; }
        root.clear(); root.append(answers.path); selected.clear(); selected.append(answers.template); extension.clear(); extension.append(answers.extension);
        if root.len > 0 && root[0] != '/' { let cwd = required_env("GANDR_NEW_CWD"); let absolute = str(cwd, "/", root); root.clear(); root.append(absolute); }
    }
    if root.len == 0 { fail("new requires a target path"); }
    if !scaffolding::valid_selection(selected, extension) { fail("unsupported template/extension selection"); }
    var templates: u8[>..] = []; if !env("GANDR_TEMPLATE_ROOT", templates) { fail("template root is missing"); }
    let source = str(templates, "/", selected);
    if extension.len > 0 {
        let extension_root = str(templates, "/extensions/", extension);
        if !scaffolding::copy_template_with(selected, source, root, extension_root, extension) { fail("invalid template, extension, missing source or non-empty destination"); }
    } else if !scaffolding::copy_template(selected, source, root) { fail("invalid template, missing source or non-empty destination"); }
    var sdk_version: u8[>..] = [];
    if env("GANDR_SDK_VERSION", sdk_version) && sdk_version.len > 0 {
        if !write_file_atomic(str(root, "/.gandr-version"), str(sdk_version, "\n")) { fail("cannot pin the project's SDK version"); }
    }
    print("Created Gandr project at ", root);
    var next: u8[>..] = []; next.append("Next: cd "); quoted(next, root); next.append(" && gandr check && gandr build"); print(next);
}

fn value(name: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    if env(name, out) { return out; }
    return "missing";
}

fn status(label: const u8[:], value_text: const u8[:], optional: bool) -> bool {
    let available = value_text != "missing" && value_text != "" && value_text != "unknown";
    print(if available { "PASS" } else if optional { "OPTIONAL" } else { "FAIL" }, " ", label, ": ", value_text);
    return available || optional;
}

fn required_version(label: const u8[:], actual: const u8[:], expected: const u8[:], prefix: const u8[:]) -> bool {
    let token = str(prefix, expected);
    let valid = expected != "missing" && expected != "" && starts_with(actual, token) &&
        (actual.len == token.len || actual[token.len] == ' ' || actual[token.len] == '\n');
    var detail: u8[>..] = [];
    if actual == "missing" { detail.append("missing (run scripts/install-toolchain.sh)"); }
    else if !valid { detail.append(str(actual, " (expected ", expected, ")")); }
    else { detail.append(actual); }
    print(if valid { "PASS" } else { "FAIL" }, " ", label, ": ", detail);
    return valid;
}

fn help() {
    print("Gandr developer command (preview)"); print("");
    print("Usage: gandr new PATH [--template minimal|filesystem-site] [--with ui]"); print("       gandr new PATH --from EXAMPLE_DIR"); print("       gandr new [PATH] --interactive [--template NAME] [--with ui]"); print("       gandr check [PATH]"); print("       gandr plan [PATH]"); print("       gandr build [PATH]"); print("       gandr export [PATH]"); print("       gandr dev [PATH] [--watch]"); print("       gandr doctor"); print("       gandr lsp [compiler profile arguments]"); print("       gandr --help"); print("       gandr --version"); print("");
    print("Project commands use the current directory when PATH is omitted."); print("build.goose selects the project build; without configuration, src/App.gsx uses the resumable defaults."); print("");
    print("Offline compiler guidance: gandr guide [TOPIC|list] [--json]"); print("");
    print("Structured source feedback: gandr check [PATH] --diagnostics json|text"); print("");
    print("new/check/plan/build/dev form the resumable starter workflow; build uses the Goose-owned build entry for new projects; plan emits validated stage inputs; doctor reports prerequisites.");
    var installed_sdk: u8[>..] = [];
    if env("GANDR_SDK_VERSION", installed_sdk) && installed_sdk.len > 0 { print("Managed versions: gandr sdk install VERSION | use VERSION [DIRECTORY] | update [VERSION] | current | list"); }
    print("Checks do not install or download tools. First launch may compile build/gandr.");
}

fn version() {
    var sdk_version: u8[>..] = [];
    if env("GANDR_SDK_VERSION", sdk_version) && sdk_version.len > 0 { print("Gandr ", sdk_version); }
    else { print("Gandr developer preview (source checkout; no release version)"); }
    print("Pinned upstream Goose: ", value("GANDR_DOCTOR_GOOSE_EXPECTED")); print("Pinned goose-to-wasm: ", value("GANDR_DOCTOR_WASM_EXPECTED"));
}

fn doctor() -> bool {
    var failed = false;
    print("Gandr doctor — read-only developer preview diagnostics"); print("");
    print("Target"); if !status("operating system", value("GANDR_DOCTOR_OS"), false) { failed = true; }; if !status("architecture", value("GANDR_DOCTOR_ARCH"), false) { failed = true; }; if value("GANDR_DOCTOR_PLATFORM") != "Linux x86_64" { print("FAIL platform: this preview supports Linux x86_64 only"); failed = true; } else { print("PASS platform: Linux x86_64"); }; print("");
    print("Pinned toolchain"); if !required_version("Goose compiler", value("GANDR_DOCTOR_GOOSE"), value("GANDR_DOCTOR_GOOSE_EXPECTED"), "goose ") { failed = true; }; if !required_version("Goose Wasm compiler", value("GANDR_DOCTOR_WASM"), value("GANDR_DOCTOR_WASM_EXPECTED"), "goose-to-wasm ") { failed = true; }; print("");
    print("Native build prerequisites"); if !status("C compiler", value("GANDR_DOCTOR_CC"), false) { failed = true; }; if !status("pkg-config", value("GANDR_DOCTOR_PKG_CONFIG"), false) { failed = true; }; if !status("libuv", value("GANDR_DOCTOR_LIBUV"), false) { failed = true; }; if !status("Python 3", value("GANDR_DOCTOR_PYTHON"), false) { failed = true; }; print("");
    print("Optional test tooling"); status("Node.js", value("GANDR_DOCTOR_NODE"), true); status("Playwright package", value("GANDR_DOCTOR_PLAYWRIGHT_PACKAGE"), true); status("Playwright browsers", value("GANDR_DOCTOR_PLAYWRIGHT_BROWSERS"), true); print("");
    print("A FAIL means the current Linux x64 preview cannot complete that part of the build.");
    print("This command does not install dependencies or download files. The first launch may build build/gandr.");
    return !failed;
}

fn publish_site_files(root: const u8[:], name: const u8[:], mode: const u8[:]) {
    let output = str(root, "/build/gandr"); let destination = str(output, "/", name); reject_symlink(destination);
    if file_exists(destination) { fail("static export destination must be a directory"); }
    var temp_storage: u8[64] = [0; 64]; let length = gandr_temp_dir(temp_storage);
    if length <= 0 || length >= temp_storage.len { fail("cannot allocate export staging identity"); }
    let temporary = temp_storage[..length]; var slash: i64 = 0; for c, i in temporary { if c == '/' { slash = i + 1; } }
    let staging = str(output, "/", name, "-stage-", temporary[slash..]); let backup = str(output, "/", name, "-old-", temporary[slash..]);
    if file_exists(staging) || is_dir(staging) || file_exists(backup) || is_dir(backup) { fail("export staging identity already exists"); }
    reject_symlink(staging); reject_symlink(backup);
    var command: u8[>..] = []; command.append("cd "); quoted(command, output); command.append(" && ./native "); command.append(mode); command.push(' '); quoted(command, staging);
    let status = if build_output::active() { if progress_command(command) { 0 } else { 1 } } else { gandr_exec(command, command.len) };
    if status != 0 { command.clear(); command.append("rm -rf -- "); quoted(command, staging); gandr_exec(command, command.len); delete_dir(temporary); fail("static export failed; previous output is retained"); }
    let previous = is_dir(destination);
    if previous && !rename_file(destination, backup) { fail("cannot retain previous static export; staging is preserved"); }
    if !rename_file(staging, destination) {
        if previous && !rename_file(backup, destination) { fail("cannot promote static export or restore previous output; backup is preserved"); }
        fail("cannot promote static export; previous output is retained");
    }
    if previous { command.clear(); command.append("rm -rf -- "); quoted(command, backup); command_status(command); }
    delete_dir(temporary);
    if !build_output::active() { print("Generated ", name, ": ", destination); }
}

fn export_consumer(root: const u8[:]) {
    trace_phase("start"); build_config(root); config(root); trace_phase("configuration");
    if !selected_site { fail("static export currently requires the filesystem-site profile"); }
    build_site_consumer(root);
    publish_site_files(root, "static", "--export");
}

// The launcher asks Goose to parse the public argv before doing mechanical
// path/environment setup. Result entries borrow argv/spec for this invocation.
fn public_cli<T>(argv: T[:]) {
    if argv.len > 0 && argv[0] == "guide" {
        var output: u8[>..] = []; for argument in argv { output.append(argument); output.push(0); } write_stdout(output); return;
    }
    // LSP profile arguments are owned and validated by gsxc. Preserve the
    // normalized vector here so installed `gandr lsp ...` behaves like the
    // direct compiler launcher without shell interpolation.
    if argv.len > 0 && argv[0] == "lsp" {
        if argv.len > 33 { write_stderr("gandr: lsp accepts at most 32 profile arguments\n"); exit(2); }
        var output: u8[>..] = []; for argument in argv { if argument.len > 2048 { write_stderr("gandr: lsp argument exceeds 2048 bytes\n"); exit(2); } output.append(argument); output.push(0); } write_stdout(output); return;
    }
    var spec = [argparse::flag("help", 'h'), argparse::flag("version"), argparse::option("template", 0, "Starter template"), argparse::option("with", 0, "Optional scaffold extension"), argparse::option("from", 0, "Prepared Learn example directory"), argparse::option("diagnostics", 0, "Project check diagnostic format"), argparse::flag("interactive"), argparse::flag("watch")];
    var parsed = argparse::parse(spec, argv);
    if parsed.error != argparse::Error.None { write_stderr("gandr: "); write_stderr(parsed.message); write_stderr("\n"); exit(2); }
    var output: u8[>..] = [];
    if argparse::has(parsed, "help") || argparse::has(parsed, "version") {
        if parsed.entries.len != 1 || parsed.positionals.len != 0 { write_stderr("gandr: help/version take no arguments\n"); exit(2); }
        output.append(if argparse::has(parsed, "help") { "--help" } else { "--version" }); output.push(0);
    } else if parsed.positionals.len == 0 { if parsed.entries.len > 0 { write_stderr("gandr: scaffold options require new [PATH]\n"); exit(2); } output.append("--help"); output.push(0); }
    else {
        let command = parsed.positionals[0];
        let current_project = command == "check" || command == "plan" || command == "build" || command == "export" || command == "dev";
        let project = command == "new" || current_project;
        if !project && command != "doctor" && command != "lsp" { write_stderr("gandr: unknown command; use --help\n"); exit(2); }
        let watch = argparse::has(parsed, "watch");
        if watch && command != "dev" { write_stderr("gandr: --watch is supported with dev only\n"); exit(2); }
        let interactive = argparse::has(parsed, "interactive");
        if parsed.positionals.len != (if project { 2 } else { 1 }) && !(parsed.positionals.len == 1 && (current_project || (command == "new" && interactive))) { write_stderr("gandr: usage: gandr "); write_stderr(command); write_stderr(if current_project { " [PATH]\n" } else if project { " PATH\n" } else { "\n" }); exit(2); }
        if argparse::has(parsed, "diagnostics") {
            let mode = argparse::get(parsed, "diagnostics");
            if command != "check" || parsed.entries.len != 1 || (mode != "json" && mode != "text") { write_stderr("gandr: --diagnostics json|text is supported with check only\n"); exit(2); }
            output.append("check"); output.push(0); output.append(if parsed.positionals.len == 2 { parsed.positionals[1] } else { "." }); output.push(0);
            output.append("--diagnostics"); output.push(0); output.append(mode); output.push(0); write_stdout(output); return;
        }
        if argparse::has(parsed, "from") {
            let source = argparse::get(parsed, "from");
            if command != "new" || parsed.positionals.len != 2 || parsed.entries.len != 1 || source.len == 0 { write_stderr("gandr: use new PATH --from EXAMPLE_DIR without template, extension or interactive options\n"); exit(2); }
            output.append("new-from"); output.push(0); output.append(parsed.positionals[1]); output.push(0); output.append(source); output.push(0); write_stdout(output); return;
        }
        var templates: i64 = 0; var extensions: i64 = 0; var questionnaires: i64 = 0;
        for entry in parsed.entries { if entry.name == "template" { templates++; } else if entry.name == "with" { extensions++; } else if entry.name == "interactive" { questionnaires++; } }
        if templates > 1 || extensions > 1 || questionnaires > 1 { write_stderr("gandr: scaffold options may be supplied only once\n"); exit(2); }
        if parsed.entries.len > (if watch { 1 } else { 0 }) {
            if command != "new" || parsed.entries.len > 3 { write_stderr("gandr: scaffold options are only supported with new\n"); exit(2); }
            let selected = argparse::get(parsed, "template");
            if argparse::has(parsed, "template") && selected != "minimal" && selected != "filesystem-site" { write_stderr("gandr: unknown template; choose minimal or filesystem-site\n"); exit(2); }
            if argparse::has(parsed, "with") {
                let extension = argparse::get(parsed, "with");
                if !scaffolding::valid_selection(argparse::get(parsed, "template", "minimal"), extension) || extension.len == 0 { write_stderr("gandr: --with ui is supported only with the minimal template\n"); exit(2); }
            }
        }
        if interactive {
            output.append("new"); output.push(0);
            if parsed.positionals.len == 2 { output.append(parsed.positionals[1]); } output.push(0);
            output.append(argparse::get(parsed, "template", if argparse::has(parsed, "with") { "minimal" } else { "" })); output.push(0);
            output.append(argparse::get(parsed, "with")); output.push(0); output.append("interactive"); output.push(0);
        } else {
            for argument in parsed.positionals { output.append(argument); output.push(0); }
            if current_project && parsed.positionals.len == 1 { output.append("."); output.push(0); }
            if watch { output.append("--watch"); output.push(0); }
            if argparse::has(parsed, "template") || argparse::has(parsed, "with") { output.append(argparse::get(parsed, "template", "minimal")); output.push(0); }
            if argparse::has(parsed, "with") { output.append(argparse::get(parsed, "with")); output.push(0); }
        }
    }
    write_stdout(output);
}

fn main() {
    let raw = args();
    if raw.len == 3 && raw[1] == "--notify-directories" { notifications::serve(raw[2]); return; }
    if raw.len > 1 && raw[1] == "--parse-cli" { public_cli(raw[2..]); return; }
    var spec = [argparse::flag("help", 'h'), argparse::flag("version")];
    var parsed = argparse::parse(spec, raw[1..]);
    if parsed.error != argparse::Error.None { write_stderr("gandr: "); write_stderr(parsed.message); write_stderr("\n"); exit(2); }
    if parsed.entries.len > 0 {
        if parsed.entries.len != 1 || parsed.positionals.len != 0 { write_stderr("gandr: help/version take no arguments\n"); exit(2); }
        if argparse::has(parsed, "help") { help(); } else { version(); } return;
    }
    let argv = parsed.positionals;
    if argv.len == 0 { help(); return; }
    if argv[0] == "doctor" { if argv.len != 1 { write_stderr("gandr: doctor takes no arguments\n"); exit(2); }; if !doctor() { exit(1); }; return; }
    if argv[0] == "new" { if argv.len != 1 { write_stderr("gandr: new is handled by the launcher\n"); exit(2); }; new_project(); return; }
    if argv[0] == "new-from" { if argv.len != 1 { fail("new --from is handled by the launcher"); }; example_projects::create(required_env("GANDR_NEW_SOURCE"), required_env("GANDR_NEW_PATH")); return; }
    if argv[0] == "check" { if argv.len != 1 { write_stderr("gandr: check takes no arguments after project selection\n"); exit(2); }; var mode: u8[>..] = []; env("GANDR_CHECK_DIAGNOSTICS", mode); machine_check = mode == "json"; var root: u8[>..] = []; if !env("GANDR_PROJECT_ROOT", root) { fail("missing project root"); }; if !is_dir(root) { fail("project directory does not exist"); }; check_project(root); return; }
    if argv[0] == "plan" { if argv.len != 1 { write_stderr("gandr: plan takes no arguments after project selection\n"); exit(2); }; var root: u8[>..] = []; if !env("GANDR_PROJECT_ROOT", root) { fail("missing project root"); }; if !is_dir(root) { fail("project directory does not exist"); }; plan(root); return; }
    if argv[0] == "build-goose" { if argv.len != 1 { write_stderr("gandr: build-goose takes no arguments after project selection\n"); exit(2); }; var root: u8[>..] = []; if !env("GANDR_PROJECT_ROOT", root) { fail("missing project root"); }; if !is_dir(root) { fail("project directory does not exist"); }; build_consumer(root); return; }
    if argv[0] == "dev-coordinator" { if argv.len != 1 { write_stderr("gandr: dev-coordinator takes no arguments after project selection\n"); exit(2); }; var root: u8[>..] = []; if !env("GANDR_PROJECT_ROOT", root) { fail("missing project root"); }; if !is_dir(root) { fail("project directory does not exist"); }; dev_coordinator(root); return; }
    if argv[0] == "export-goose" { if argv.len != 1 { fail("export-goose takes no arguments after project selection"); }; let root = required_env("GANDR_PROJECT_ROOT"); if !is_dir(root) { fail("project directory does not exist"); }; export_consumer(root); return; }
    write_stderr("gandr: unknown command; use --help\n"); exit(2);
}
