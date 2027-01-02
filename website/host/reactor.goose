import http_policy from "../../packages/server/native";
import module_loader from "../../packages/server/development/modules";
import application_dev from "../../packages/server/development";
import website_graphics from "./graphics";
import example_sources from "../../build/site-examples/source-map";
import text from "../../packages/runtime/tasks/third_party/goose_text";
// Application routing and continuation state stay in Goose. No C-to-Goose callbacks.
import std;
import metrics from "../../examples/modules/record-result/helpers";
import summaries from "../../examples/modules/record-args/helpers";
import people from "../../examples/modules/record-text/helpers";
import os;
import sha256 from "../../packages/compiler";
import syntax from "../../packages/highlight";
import docs_navigation from ".";
import docs_navigation.demo_sources;
import docs_navigation.learn_examples;
import docs_navigation.isolated_previews;
import dev_pages from "./development";
import ports from "../../build/config";
import demo_assets;
import solid_server from "../../examples/reactivity";
import stream_server from "../../packages/runtime/streams";
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.task_server;
import compiled_async_server from "../../build/compiled_async";
import async_signal_server from "../../build/async_signals";
import async_checkbox_server from "../../build/async_checkbox";
import async_choice_server from "../../build/async_choice";
import async_string_args_server from "../../build/async-string-args";
import compiled_stream_server from "../../build/stream_output";
import loading_stream_server from "../../build/async-core-batch/loading";
import static_async_server from "../../build/static_async_components";
import independent_children_server from "../../build/independent_children";
import conditional_server from "../../build/conditional_children";
import nested_children_server from "../../build/async-core-batch/children";
import errored_server from "../../build/errored";
import nested_error_server from "../../build/nested-errors";
import reveal_server from "../../build/reveal";
import nested_reveal_server from "../../build/nested-reveal";
import boundary_children_server from "../../build/boundary-children";
import loading_errored_server from "../../build/loading-errored";
import reveal_errored_server from "../../build/reveal-errored";
import server_loading_rpc from "../../build/server-loading";
import server_loading_rpc.server_loading_page;
import server_errored_rpc from "../../build/server-errored";
import server_errored_rpc.server_errored_page;
import server_reveal_rpc from "../../build/server-reveal";
import server_reveal_rpc.server_reveal_page;
import dashboard_model_rpc from "../../build/apps/dashboard";
import dashboard_model_rpc.dashboard_model_page;
import Backend from "../../examples/apps/dashboard";
import loading_server from "../../build/loading";
import nested_loading_server from "../../build/nested_loading";
import refresh_async_server from "../../build/refresh_async";
import editor_downloads from "../../build/vscode-downloads";
import sdk_downloads from "../../build/sdk-downloads";
import owned_text_model_page from "../../build/owned-text";
import text_inputs_model_page from "../../build/text-inputs";
import forms_model_page from "../../build/forms";
import focus_events_page from "../../build/focus-events";
import nested_draft_model_page from "../../build/nested-draft";
import nested_record_effect_model_page from "../../build/nested-record-effect";
import nested_record_callback_model_page from "../../build/nested-record-callback";
import imported_record_text_model_page from "../../build/imported-record-text";
import action_model_rpc from "../../build/actions";
import action_model_rpc.action_model_page;
import dashboard_downloads from "../../build/dashboard-downloads";
import filesystem_site_downloads from "../../build/filesystem-site-downloads";
import sample_downloads from "../../build/sample-downloads";
import server_function_model_rpc from "../../build/server_functions";
import server_function_model_rpc.server_function_page;
import record_function_model_rpc from "../../build/async_records";
import record_function_model_rpc.record_function_page;
import region_server from "../../packages/runtime/output";
import server from "../../website";
import project_readme from "./readme";
import markdown from "./third_party/goose-markdown";
import ui_example from "../../build/packages/ui/generated";
import ui_example_page from "../../build/packages/ui";
import children_model_page from "../../build/core-examples/children-slots";
import conditional_classes_model_page from "../../build/core-examples/conditional-classes";
import string_effects_model_page from "../../build/core-examples/string-effects";
import custom_attributes_model_page from "../../build/core-examples/custom-attributes";
import hidden_panel_model_page from "../../build/core-examples/hidden-panel";
import fragments_model_page from "../../build/core-examples/fragments";
import effect_cleanup_model_page from "../../build/core-examples/effect-cleanup";
import conditional_memo_model_page from "../../build/core-examples/conditional-memo";
import string_store_model_page from "../../build/core-examples/string-store";
import string_callbacks_model_page from "../../build/core-examples/string-callbacks";
import named_users_model_page from "../../build/core-examples/named-users";
import textarea_model_page from "../../build/core-examples/textarea";
import keyboard_model_page from "../../build/core-examples/keyboard";
import solid_model from "../../build/solid_app";
import shipping_model from "../../build/solid_examples/shipping";
import cart_model from "../../build/solid_examples/cart";
import props_model from "../../build/solid_examples/props";
import stores_model from "../../build/solid_examples/stores";
import callbacks_model from "../../build/solid_examples/callbacks";
import flush_model from "../../build/solid_examples/flush";
import checkbox_model from "../../build/solid_examples/checkbox";
import bool_callbacks_model from "../../build/solid_examples/bool-callbacks";
import keyed_model from "../../build/keyed_users";
import routes from "../../build/site_routes";
// Ordinary packages are declared in the native Goose composition root.
import math from "../../examples/modules/helpers";
import messages from "../../examples/server_enums";
import benchmark_assets from "../../build/benchmark-site";
import todo_server from "../../examples/apps/todo";
import auth from "../../extensions/auth/server";
import session_model from "../../extensions/auth/model";
import email_provider from "../../extensions/auth/providers/email";
import auth_http from "../../extensions/auth/http";
import auth_app_rpc from "../../build/auth-app/generated";
import auth_app_rpc.auth_app_page;
import registry from "../../build/benchmark-site/history-compiled";
import auth_reads_rpc from "../../build/auth-reads";
import auth_reads_rpc.auth_reads_page;
import branch_server from "../../build/branch-dependencies";
import branch_independent_server from "../../build/independent-branches";
import database_model_rpc from "../../build/database_reads";
import database_model_rpc.database_model_page;
import database_model_rpc.database_model_support;
import db from "../../build/packages/db";
import db_async from "../../extensions/db/async";
import db_reactor from "../../extensions/db/reactor";
import auth_app_dispatch from "../../examples/auth_app";

extern fn r_start(port: i32, capacity: i32, deadline_ms: i64, work_limit: i32) -> i32;
extern fn r_auth_attach() -> bool;
extern fn r_db_attach() -> bool;
extern fn r_id() -> i64;
extern fn r_token() -> i32;
extern fn r_status() -> i32;
extern fn r_data(out: u8[>..]&);
extern fn r_timer(id: i64, token: i32, delay_ms: i64) -> bool;
extern fn r_get(id: i64, token: i32, port: i32, path: const u8[:]) -> bool;
extern fn r_work(id: i64, token: i32, delay_ms: i64) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
extern fn r_reply(id: i64, status: i32, body: const u8[:]) -> bool;
extern fn r_stats(out: u8[>..]&);
extern fn r_finish() -> i32;

// The transport never reuses an ID. Slots are accessed only after identity checks.
struct Frame { id: i64 = 0, kind: i32 = 0, mask: i32 = 0, total: i64 = 0, failed: bool = false }
var frames: Frame[8192];

fn reply(id: i64, status: i32, body: const u8[:]) { r_reply(id, status, body); }

fn request(id: i64, port: i32, path: const u8[:]) {
    let query = find(path, "?"); let clean = if query >= 0 { path[..query] } else { path };
    if application_dev::wait_for_change(id, clean) { return; }
    var development: u8[>..] = []; var normalized_dev: u8[>..] = []; let normalized = page_routes::normalize(normalized_dev, clean);
    let development_target = if normalized { normalized_dev } else { clean };
    let mime = application_dev::asset(development_target, development, page_routes::development_route_revision(development_target));
    if mime >= 0 { r_reply_type(id, 200, mime, development); return; }
    let slot = id % 8192;
    frames[slot] = Frame { id: id };
    if compiled_stream_server::handle(id, port, path) { return; }
    if loading_stream_server::handle(id, port, path) { return; }
    if auth_app_dispatch::handle(id, port, path) { return; }
    if auth_app_rpc::handle(id, port, path) { return; }
    if auth_http::handle(id, port, path) { return; }
    if auth_app_page::handle(id, port, path) { return; }
    if branch_server::handle(id, port, path) { return; }
    if branch_independent_server::handle(id, port, path) { return; }
    if database_model_rpc::handle(id, port, path) { return; }
    if database_model_page::handle(id, port, path) { return; }
    if auth_reads_rpc::handle(id, port, path) { return; }
    if auth_reads_page::handle(id, port, path) { return; }
    if editor_downloads::handle(id, path) { return; }
    if sdk_downloads::handle(id, path) { return; }
    if learn_examples::handle(id, path) { return; }
    if isolated_previews::handle(id, path) { return; }
    if ui_example_page::handle(id, path) { return; }
    if children_model_page::handle(id, path) { return; }
    if conditional_classes_model_page::handle(id, path) { return; }
    if string_effects_model_page::handle(id, path) { return; }
    if custom_attributes_model_page::handle(id, path) { return; }
    if hidden_panel_model_page::handle(id, path) { return; }
    if fragments_model_page::handle(id, path) { return; }
    if effect_cleanup_model_page::handle(id, path) { return; }
    if conditional_memo_model_page::handle(id, path) { return; }
    if string_store_model_page::handle(id, path) { return; }
    if string_callbacks_model_page::handle(id, path) { return; }
    if named_users_model_page::handle(id, path) { return; }
    if textarea_model_page::handle(id, path) { return; }
    if keyboard_model_page::handle(id, path) { return; }
    if owned_text_model_page::handle(id, path) { return; }
    if text_inputs_model_page::handle(id, path) { return; }
    if forms_model_page::handle(id, path) { return; }
    if focus_events_page::handle(id, path) { return; }
    if nested_draft_model_page::handle(id, path) { return; }
    if nested_record_effect_model_page::handle(id, path) { return; }
    if nested_record_callback_model_page::handle(id, path) { return; }
    if imported_record_text_model_page::handle(id, path) { return; }
    if action_model_rpc::handle(id, port, path) { return; }
    if action_model_page::handle(id, port, path) { return; }
    if dashboard_downloads::handle(id, path) { return; }
    if filesystem_site_downloads::handle(id, path) { return; }
    if sample_downloads::handle(id, path) { return; }
    if site_server::handle(id, path) { return; }
    if solid_server::handle(id, path) { return; }
    if stream_server::handle(id, path) { return; }
    if region_server::handle(id, path) { return; }
    if task_server::handle(id, port, path) { return; }
    if compiled_async_server::handle(id, port, path) { return; }
    if async_signal_server::handle(id, port, path) { return; }
    if async_checkbox_server::handle(id, port, path) { return; }
    if async_choice_server::handle(id, port, path) { return; }
    if async_string_args_server::handle(id, port, path) { return; }
    if static_async_server::handle(id, port, path) { return; }
    if independent_children_server::handle(id, port, path) { return; }
    if conditional_server::handle(id, port, path) { return; }
    if nested_children_server::handle(id, port, path) { return; }
    if nested_loading_server::handle(id, port, path) { return; }
    if errored_server::handle(id, port, path) { return; }
    if nested_error_server::handle(id, port, path) { return; }
    if reveal_server::handle(id, port, path) { return; }
    if nested_reveal_server::handle(id, port, path) { return; }
    if boundary_children_server::handle(id, port, path) { return; }
    if loading_errored_server::handle(id, port, path) { return; }
    if reveal_errored_server::handle(id, port, path) { return; }
    if dashboard_backend::handle(id, path) { return; }
    if server_loading_rpc::handle(id, port, path) { return; }
    if server_loading_page::handle(id, port, path) { return; }
    if server_errored_rpc::handle(id, port, path) { return; }
    if server_errored_page::handle(id, port, path) { return; }
    if server_reveal_rpc::handle(id, port, path) { return; }
    if server_reveal_page::handle(id, port, path) { return; }
    if dashboard_model_rpc::handle(id, port, path) { return; }
    if dashboard_model_page::handle(id, port, path) { return; }
    if loading_server::handle(id, port, path) { return; }
    if refresh_async_server::handle(id, port, path) { return; }
    if record_function_model_rpc::handle(id, port, path) { return; }
    if record_function_page::handle(id, port, path) { return; }
    if server_function_model_rpc::handle(id, port, path) { return; }
    if server_function_page::handle(id, port, path) { return; }
    if demo_assets::handle(id, path) { return; }
    if path == "/health" { reply(id, 200, "ok"); return; }
    if path == "/stats" {
        var data: u8[>..] = [];
        r_stats(data);
        reply(id, 200, data);
        return;
    }
    if demo_sources::handle(id, path) { return; }
    if path == "/join" || path == "/join-fail" || path == "/join-timeout" {
        frames[slot].kind = 4;
        let second = if path == "/join-fail" { "/source/fail" } else if path == "/join-timeout" { "/source/hang" } else { "/source/b" };
        let a = r_get(id, 0, port, "/source/a");
        let b = r_get(id, 1, port, second);
        if !a || !b { reply(id, 503, "task capacity"); }
        return;
    }
    if path == "/blocking" {
        frames[slot].kind = 5;
        // Simulates a legacy blocking driver. The reactor never sleeps here.
        if !r_work(id, 0, 300) { reply(id, 503, "blocking pool full"); }
        return;
    }
    if path == "/large" {
        var data: u8[>..] = [];
        for i in 60000 { data.push('x'); }
        reply(id, 200, data);
        return;
    }
    reply(id, 404, "not found");
}

fn complete(id: i64, token: i32, status: i32, data: const u8[:]) {
    if demo_sources::complete(id, token, status, data) { return; }
    if compiled_stream_server::complete(id, token, status, data) { return; }
    if loading_stream_server::complete(id, token, status, data) { return; }
    if auth_app_rpc::complete(id, token, status, data) { return; }
    if branch_server::complete(id, token, status, data) { return; }
    if branch_independent_server::complete(id, token, status, data) { return; }
    if database_model_rpc::complete(id, token, status, data) { return; }
    if database_model_page::complete(id, token, status, data) { return; }
    if auth_reads_rpc::complete(id, token, status, data) { return; }
    if auth_reads_page::complete(id, token, status, data) { return; }
    if compiled_async_server::complete(id, token, status, data) { return; }
    if async_signal_server::complete(id, token, status, data) { return; }
    if async_checkbox_server::complete(id, token, status, data) { return; }
    if async_choice_server::complete(id, token, status, data) { return; }
    if async_string_args_server::complete(id, token, status, data) { return; }
    if static_async_server::complete(id, token, status, data) { return; }
    if independent_children_server::complete(id, token, status, data) { return; }
    if conditional_server::complete(id, token, status, data) { return; }
    if nested_children_server::complete(id, token, status, data) { return; }
    if nested_loading_server::complete(id, token, status, data) { return; }
    if errored_server::complete(id, token, status, data) { return; }
    if nested_error_server::complete(id, token, status, data) { return; }
    if reveal_server::complete(id, token, status, data) { return; }
    if nested_reveal_server::complete(id, token, status, data) { return; }
    if boundary_children_server::complete(id, token, status, data) { return; }
    if loading_errored_server::complete(id, token, status, data) { return; }
    if reveal_errored_server::complete(id, token, status, data) { return; }
    if dashboard_backend::complete(id, token, status, data) { return; }
    if action_model_rpc::complete(id, token, status, data) { return; }
    if server_loading_rpc::complete(id, token, status, data) { return; }
    if server_loading_page::complete(id, token, status, data) { return; }
    if server_errored_rpc::complete(id, token, status, data) { return; }
    if server_errored_page::complete(id, token, status, data) { return; }
    if server_reveal_rpc::complete(id, token, status, data) { return; }
    if server_reveal_page::complete(id, token, status, data) { return; }
    if dashboard_model_rpc::complete(id, token, status, data) { return; }
    if dashboard_model_page::complete(id, token, status, data) { return; }
    if loading_server::complete(id, token, status, data) { return; }
    if refresh_async_server::complete(id, token, status, data) { return; }
    if record_function_model_rpc::complete(id, token, status, data) { return; }
    if record_function_page::complete(id, token, status, data) { return; }
    if server_function_model_rpc::complete(id, token, status, data) { return; }
    if server_function_page::complete(id, token, status, data) { return; }
    if task_server::complete(id, token, status, data) { return; }
    let slot = id % 8192;
    if frames[slot].id != id { return; }
    let kind = frames[slot].kind;
    if kind == 5 {
        reply(id, 200, "blocking work completed");
    } else if kind == 4 {
        if token < 0 || token > 1 { return; }
        let bit: i32 = if token == 0 { 1 } else { 2 };
        if (frames[slot].mask & bit) != 0 { return; }
        frames[slot].mask |= bit;
        let value, valid = parse_int(data);
        if status != 200 || !valid { frames[slot].failed = true; }
        else { frames[slot].total += value; }
        if frames[slot].mask == 3 {
            if frames[slot].failed { reply(id, 502, "backend failed"); }
            else {
                var body: u8[>..] = [];
                format(body, "{\"total\":", frames[slot].total, "}");
                reply(id, 200, body);
            }
        }
    }
}

fn main() {
    application_dev::load();
    let argv = args();
    var port:     i64 = local_ports::REACTOR;
    var capacity: i64 = 8192;
    if argv.len > 1 { let n, ok = parse_int(argv[1]); assert(ok); port = n; }
    if argv.len > 2 { let n, ok = parse_int(argv[2]); assert(ok); capacity = n; }
    assert(local_ports::valid(port) && capacity > 0 && capacity <= 8192);
    auth_app_page::load_assets();
    auth_reads_page::load_assets();
    database_model_page::load_assets();
    branch_server::load_assets();
    branch_independent_server::load_assets();
    auth_app_dispatch::load_assets();
    demo_assets::load_assets();
    solid_server::load_assets();
    stream_server::load_assets();
    task_server::load_assets();
    compiled_async_server::load_assets();
    async_signal_server::load_assets();
    async_checkbox_server::load_assets();
    async_choice_server::load_assets();
    async_string_args_server::load_assets();
    compiled_stream_server::load_assets();
    loading_stream_server::load_assets();
    static_async_server::load_assets();
    independent_children_server::load_assets();
    conditional_server::load_assets();
    nested_children_server::load_assets();
    errored_server::load_assets();
    nested_error_server::load_assets();
    reveal_server::load_assets();
    nested_reveal_server::load_assets();
    boundary_children_server::load_assets();
    loading_errored_server::load_assets();
    reveal_errored_server::load_assets();
    server_loading_page::load_assets();
    server_errored_page::load_assets();
    server_reveal_page::load_assets();
    dashboard_model_page::load_assets();
    loading_server::load_assets();
    nested_loading_server::load_assets();
    refresh_async_server::load_assets();
    editor_downloads::load_assets();
    sdk_downloads::load_assets();
    learn_examples::load_assets();
    isolated_previews::load_assets();
    sample_downloads::load_assets();
    dashboard_downloads::load_assets();
    filesystem_site_downloads::load_assets();
    ui_example_page::load_assets();
    children_model_page::load_assets();
    conditional_classes_model_page::load_assets();
    string_effects_model_page::load_assets();
    custom_attributes_model_page::load_assets();
    hidden_panel_model_page::load_assets();
    fragments_model_page::load_assets();
    effect_cleanup_model_page::load_assets();
    conditional_memo_model_page::load_assets();
    string_store_model_page::load_assets();
    string_callbacks_model_page::load_assets();
    named_users_model_page::load_assets();
    textarea_model_page::load_assets();
    keyboard_model_page::load_assets();
    owned_text_model_page::load_assets();
    text_inputs_model_page::load_assets();
    forms_model_page::load_assets();
    focus_events_page::load_assets();
    nested_draft_model_page::load_assets();
    nested_record_effect_model_page::load_assets();
    nested_record_callback_model_page::load_assets();
    imported_record_text_model_page::load_assets();
    action_model_page::load_assets();
    server_function_page::load_assets();
    record_function_page::load_assets();
    region_server::load_assets();
    site_server::load_assets();
    let started = r_start(port as i32, capacity as i32, 1500, 16);
    if started != 0 { abort(str("Cannot start HTTP server on 127.0.0.1:", port, " (libuv error ", started, ")")); }
    assert(r_auth_attach());
    assert(r_db_attach());
    database_model_support::initialize();
    auth_http::initialize();
    print("Goose reactor on http://127.0.0.1:", port);
    var data: u8[>..] = [];
    loop {
        let event = http_policy::next();
        if event == 0 { break; }
        let id = r_id();
        data.clear();
        r_data(data);
        if event == 1 { page_routes::begin_request(); application_dev::begin_request(page_routes::development_revision()); request(id, port as i32, data); }
        else if event == 2 { if !application_dev::change_finished(id, true) { complete(id, r_token(), r_status(), data); } }
        else if event == application_dev::CHANGE_NOTIFICATION { application_dev::changes_ready(); }
        else if event == 5 { compiled_stream_server::writable(id); loading_stream_server::writable(id); sdk_downloads::writable(id); }
        else if event == 3 {
            if application_dev::change_finished(id) { continue; }
            sdk_downloads::closed(id);
            compiled_stream_server::closed(id);
            loading_stream_server::closed(id);
            auth_app_rpc::closed(id);
            branch_server::closed(id);
            branch_independent_server::closed(id);
            database_model_support::closed(id);
            database_model_rpc::closed(id);
            database_model_page::closed(id);
            auth_reads_rpc::closed(id);
            auth_reads_page::closed(id);
            auth_http::closed(id);
            compiled_async_server::closed(id);
            async_signal_server::closed(id);
            async_checkbox_server::closed(id);
            async_choice_server::closed(id);
            async_string_args_server::closed(id);
            static_async_server::closed(id);
            independent_children_server::closed(id);
            conditional_server::closed(id);
            nested_children_server::closed(id);
            errored_server::closed(id);
            nested_error_server::closed(id);
            reveal_server::closed(id);
            nested_reveal_server::closed(id);
            boundary_children_server::closed(id);
            loading_errored_server::closed(id);
            reveal_errored_server::closed(id);
            dashboard_backend::closed(id);
            action_model_rpc::closed(id);
            server_loading_rpc::closed(id);
            server_loading_page::closed(id);
            server_errored_rpc::closed(id);
            server_errored_page::closed(id);
            server_reveal_rpc::closed(id);
            server_reveal_page::closed(id);
            dashboard_model_rpc::closed(id);
            dashboard_model_page::closed(id);
            loading_server::closed(id);
            nested_loading_server::closed(id);
            refresh_async_server::closed(id);
            server_function_model_rpc::closed(id);
            record_function_model_rpc::closed(id);
            record_function_page::closed(id);
            server_function_page::closed(id);
            task_server::closed(id);
            demo_sources::closed(id);
            if frames[id % 8192].id == id { frames[id % 8192] = Frame {}; }
        }
        // Includes synthetic worker wakeups (kind 4); the transport alone pumps libuv.
        auth_http::poll();
        database_model_support::poll();
    }
    auth_http::shutdown();
    database_model_support::shutdown();
    page_routes::shutdown(); assert(r_finish() == 0);
}
