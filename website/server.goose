import application_dev from "../packages/server/development";
import website_graphics from "./host/graphics";
// Native shell/assets. Page URLs and dispatch are generated from website/routes/.
namespace site_server;
import std;
import os;
import base64;
import syntax from "../packages/highlight";
import docs_navigation from "./host";
import docs_navigation.learn_examples;
import project_readme from "./host/readme";
import routes from "../build/site_routes";
import benchmark_assets from "../build/benchmark-site";
import registry from "../build/benchmark-site/history-compiled";
import feature_assets from "../build/site-capabilities";
import example_sources from "../build/site-examples/source-map";
import todo_server from "../examples/apps/todo";
import config;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
var css:                 u8[>..] = []; var logo: u8[>..] = []; var chrome: u8[>..] = [];
var components:          u8[>..] = [];
var components_revision: u8[>..] = [];
var components_loaded = false;
var server_source:          u8[>..] = []; var readme: u8[>..] = [];
var readme_html:            u8[>..] = [];
var documentation_examples: u8[>..] = [];
var preload_bridge:         u8[>..] = [];
var nav_fragment:           u8[>..] = [];
var document_clock:         u8[>..] = [];
var preview_layout_js:      u8[>..] = [];
var preview_layout_css:     u8[>..] = [];
var landing_brand_js:       u8[>..] = [];
var github_mark:            u8[>..] = [];
var discord_mark:           u8[>..] = [];
var sitemap:                u8[>..] = []; var robots: u8[>..] = [];
var docs_sidebar_js:        u8[>..] = [];
var word_reveal_js:         u8[>..] = [];
var async_graph_js:         u8[>..] = [];
var source_css:             u8[>..] = [];
var source_css_current = false;
var execution_css:       u8[>..] = [];
var typed_content:       u8[>..] = [];
var focus_async_demo:    u8[>..] = []; var focus_async_wasm: u8[>..] = [];
var constant_async_demo: u8[>..] = []; var constant_async_wasm: u8[>..] = [];
var text_helper_demo:    u8[>..] = []; var text_helper_wasm: u8[>..] = [];
var async_keyboard_demo: u8[>..] = []; var async_keyboard_wasm: u8[>..] = [];
var async_submit_demo:   u8[>..] = []; var async_submit_wasm: u8[>..] = [];
fn reply(id: i64, status: i32, mime: i32, body: const u8[:]) {
    if !r_reply_type(id, status, mime, body) {
        // A rejected site response must not leave a live request unanswered.
        r_reply_type(id, 500, 0, "response exceeds site capacity");
    }
}
fn presentation_asset(id: i64, mime: i32, source: const u8[:], captured: const u8[:]) {
    var watch: u8[>..] = []; var fresh: u8[>..] = [];
    if env("GANDR_WATCH", watch) && watch == "1" && read_file(source, fresh) {
        reply(id, 200, mime, fresh); return;
    }
    reply(id, 200, mime, captured);
}
fn capture_components(source_id: i64) -> bool {
    if source_id < 0 { return false; }
    for index in page_routes::source_count(source_id) {
        if page_routes::source_file(source_id, index) == "website/components.gsx" {
            let bytes = page_routes::source_bytes(source_id, index);
            if bytes.len == 0 { return false; }
            components.clear(); components.append(bytes); return true;
        }
    }
    return false;
}
fn refresh_components(preferred: i64 = -1) -> bool {
    let revision = page_routes::development_revision();
    if components_revision != revision {
        components.clear(); components_revision.clear(); components_revision.append(revision); components_loaded = false;
    }
    if components_loaded { return true; }
    if capture_components(preferred) || capture_components(page_routes::find("/")) {
        components_loaded = true; return true;
    }
    return false;
}
fn load_assets() {
    website_graphics::load_assets();
    page_routes::load_assets();
    dev_pages::load();
    assert(page_routes::has_site_css()); css.append(page_routes::site_css());
    assert(read_file("website/public/logo.png", logo));
    assert(read_file("website/public/github.svg", github_mark));
    assert(read_file("website/public/discord.svg", discord_mark));
    assert(read_file("build/public/sitemap.xml", sitemap));
    assert(read_file("build/public/robots.txt", robots));
    assert(read_file("website/public/docs-sidebar.js", docs_sidebar_js));
    assert(read_file("website/public/word-reveal.js", word_reveal_js));
    assert(read_file("website/public/async-graph.js", async_graph_js));
    assert(read_file("packages/browser/site-chrome.js", chrome));
    assert(read_file("packages/browser/route-preload.js", preload_bridge));
    assert(read_file("build/site-nav/navbar.html", nav_fragment));
    assert(read_file("website/public/document-clock.js", document_clock));
    assert(read_file("website/public/preview-layout.js", preview_layout_js));
    assert(read_file("website/public/preview-layout.css", preview_layout_css));
    assert(read_file("website/public/landing-brand.js", landing_brand_js));
    assert(read_file("website/visualizations/async-execution.css", execution_css));
    assert(read_file("build/public/typed-content.html", typed_content));
    assert(read_file("build/public/async-constants.html", constant_async_demo));
    assert(read_file("build/public/async-constants.wasm", constant_async_wasm));
    assert(read_file("build/public/async-focus.html", focus_async_demo));
    assert(read_file("build/public/async-focus.wasm", focus_async_wasm));
    assert(read_file("build/public/async-helpers.html", text_helper_demo));
    assert(read_file("build/public/async-helpers.wasm", text_helper_wasm));
    assert(read_file("build/public/async-keyboard.html", async_keyboard_demo));
    assert(read_file("build/public/async-keyboard.wasm", async_keyboard_wasm));
    assert(read_file("build/public/async-submit.html", async_submit_demo));
    assert(read_file("build/public/async-submit.wasm", async_submit_wasm));
    assert(read_file("website/server.goose", server_source));
    assert(read_file("README.md", readme));
    project_readme::render(readme_html, readme);
    assert(read_file("docs/executable-examples.md", documentation_examples));
    todo_server::load_assets();
}
fn head(out: u8[>..]&, title: const u8[:], page: i64 = -1, provided_head: const u8[:] = "") {
    out.append("""<!doctype html><html lang="en"><head><meta charset="utf-8"><base target="_top"><meta name="viewport" content="width=device-width, initial-scale=1"><link rel="icon" href="/logo.png" type="image/png"><link rel="stylesheet" href="/site.css" data-gandr-dev-css="true"><script src="/site-chrome.js" defer></script>""");
    application_dev::head(out);
    out.append("<script src=\"/preview-layout.js\" defer></script>");
    out.append("<script src=\"/landing-brand.js\" defer></script>");
    out.append("<script src=\"/docs-sidebar.js\" defer></script>");
    out.append("<script src=\"/word-reveal.js\" defer></script>");
    out.append("<script src=\"/async-graph.js\" defer></script>");
    out.append("<script type=\"module\" src=\"/site-graphics.js\"></script>");
    if dev_pages::enabled() { out.append("<script src=\"/__gandr/dev/client.js\" defer></script>"); }
    if site_config::PRELOAD_ENABLED { format(out, "<script type=\"module\" src=\"/route-preload.js\" data-intent-delay=\"", site_config::PRELOAD_INTENT_DELAY_MS, "\"></script>"); }
    if page >= 0 && (page == page_routes::find("/learn/concepts/async-dispatch") || page == page_routes::find("/learn/examples/async-animation")) { out.append("<script src=\"/document-clock.js\" defer></script>"); }
    if page >= 0 && page == page_routes::find("/learn/concepts/async-dispatch") { out.append("<link rel=\"stylesheet\" href=\"/async-execution.css\">"); }
    if provided_head.len > 0 { out.append(provided_head); }
    else if page >= 0 { page_routes::head(page, out); }
    else { out.append("<title>"); syntax::escaped(out, title); out.append("</title>"); }
    out.append("</head><body><div id=\"site-reactions\" class=\"site-reactions\" aria-hidden=\"true\"></div>");
    if page < 0 {
        // Ordinary page modules hot-swap without restarting this host. Keep
        // its non-route pages on the same current navigation in development.
        var watch: u8[>..] = []; var fresh: u8[>..] = [];
        if env("GANDR_WATCH", watch) && watch == "1" && read_file("build/site-nav/navbar.html", fresh) { out.append(fresh); }
        else { out.append(nav_fragment); }
    }
}
fn refresh_readme() {
    var watch: u8[>..] = []; var fresh: u8[>..] = [];
    if env("GANDR_WATCH", watch) && watch == "1" && read_file("README.md", fresh) && fresh != readme {
        readme.clear(); readme.append(fresh); readme_html.clear();
        project_readme::render(readme_html, readme);
    }
}
fn source_page(out: u8[>..]&, name: const u8[:], bytes: const u8[:], language: i32) {
    head(out, "Gandr / Source");
    out.append("""<main class="container source-content"><div class="source-links"><a href="/">← Landing page</a><a href="/learn">Documentation</a><a href="/source/site">Home page</a><a href="/source/docs">Docs page</a><a href="/source/components">Shared GSX</a><a href="/source/server">Native server</a><a href="/source/readme">README.md</a></div><h1>""");
    out.append("Source</h1><p class=\"source-intro\">The actual authored source and associated CSS, escaped for display.</p>");
    var source_map: u8[>..] = []; generated_map(source_map);
    source_input_with_map(out, name, bytes, "/source/components", "", source_map);
    for index in page_routes::stylesheet_count() {
        let file = page_routes::stylesheet_file(index); var split = file.len;
        while split > 0 && file[split - 1] != '/' { split--; }
        if file != name && split > 0 && starts_with(name, file[..split]) { source_input_with_map(out, file, page_routes::stylesheet_bytes(file), "/source/components", "", source_map); }
    }
    out.append("</main></body></html>");
}
fn source_definitions(out: u8[>..]&, file: const u8[:], bytes: const u8[:], prefix: const u8[:] = "") {
    if !(ends_with(file, ".gsx") || ends_with(file, ".goose")) { return; }
    var names: u8[>..] = []; syntax::declaration_names(names, bytes); if names.len == 0 { return; }
    out.append("<div class=\"source-definitions\"><span>Definitions:</span><ul>");
    var at: i64 = 0;
    while at < names.len { let start = at; while at < names.len && names[at] != '\n' { at++; }
        out.append("<li><a href=\"#component-"); syntax::escaped(out, prefix); syntax::escaped(out, names[start..at]); out.append("\">"); syntax::escaped(out, names[start..at]); out.append("</a></li>"); at++;
    }
    out.append("</ul></div>");
}
fn source_input_with_map(out: u8[>..]&, file: const u8[:], bytes: const u8[:], target: const u8[:], prefix: const u8[:], source_map: const u8[:]) {
    // CSS replacement can advance without relinking this host. Show the same
    // development stylesheet that /site.css serves; production keeps snapshots.
    let shown = if file == "website/site.css" && source_css_current { source_css } else { bytes };
    out.append("<section class=\"source-input\"><h2>"); syntax::escaped(out, if starts_with(file, "website/") { file[8..] } else { file }); out.append("</h2>");
    source_definitions(out, file, bytes, prefix); out.append("<pre><code>");
    let language = if ends_with(file, ".css") { syntax::CSS } else if ends_with(file, ".md") { syntax::MARKDOWN } else { syntax::GSX };
    if language == syntax::GSX { let definitions = if file == "website/components.gsx" { components } else { bytes }; syntax::code_links_with_sources(out, bytes, language, definitions, target, components, "/source/components", prefix, source_map); } else { syntax::code(out, shown, language); }
    out.append("</code></pre></section>");
}
fn source_input(out: u8[>..]&, file: const u8[:], bytes: const u8[:], target: const u8[:], prefix: const u8[:] = "") {
    source_input_with_map(out, file, bytes, target, prefix, []);
}
fn append_source_map(map: u8[>..]&, file: const u8[:], bytes: const u8[:], target: const u8[:], prefix: const u8[:]) {
    if !(ends_with(file, ".gsx") || ends_with(file, ".goose")) { return; }
    var names: u8[>..] = []; syntax::declaration_names(names, bytes); var at: i64 = 0;
    while at < names.len { let start = at; while at < names.len && names[at] != '\n' { at++; }
        map.append(names[start..at]); map.push('|'); map.append(target); map.push('|'); map.append(prefix); map.push('\n'); at++;
    }
}
fn generated_map(map: u8[>..]&) { example_sources::map(map); }
fn generated_example_source(out: u8[>..]&, name: const u8[:], source_map: const u8[:]) -> bool {
    var info: u8[>..] = []; var bytes: u8[>..] = []; var aliases: u8[>..] = [];
    if !example_sources::info(name, info) || !example_sources::source(name, bytes) || !example_sources::aliases(name, aliases) { return false; }
    let split = find(info, "|"); if split < 0 { return false; }
    let file = info[..split]; let hash = info[split + 1..];
    head(out, "Gandr / Example source");
    out.append("<main class=\"container source-content\"><a href=\"/source/components\">Shared components</a><h1>Generated example source</h1><p>This named generated wrapper is build-captured from the checked example catalog. The example files captured by this build are shown below; generated viewers are represented by explicit source anchors.</p><section class=\"source-input\"><h2>Generated wrappers</h2>");
    var line: i64 = 0; var at = 0; while at < aliases.len { let start = at; while at < aliases.len && aliases[at] != '\n' { at++; } if at > start { out.append("<a id=\"component-generated-"); syntax::escaped(out, aliases[start..at]); out.append("\"></a><code>"); syntax::escaped(out, aliases[start..at]); out.append("</code> "); } at++; line++; }
    out.append("</section>");
    var target:    u8[>..] = []; target.append("/source/example/"); target.append(name);
    var group_map: u8[>..] = []; group_map.append(source_map);
    var index:     i64     = 0; var path: u8[>..] = []; var file_bytes: u8[>..] = [];
    while example_sources::file(name, index, path, file_bytes) { var prefix: u8[>..] = []; format(prefix, "file", index, "-"); append_source_map(group_map, path, file_bytes, target, prefix); index++; path.clear(); file_bytes.clear(); }
    index = 0; path.clear(); file_bytes.clear();
    while example_sources::file(name, index, path, file_bytes) { if starts_with(path, "build/") { out.append("<p class=\"source-intro\">Generated build output, captured with this example.</p>"); } var prefix: u8[>..] = []; format(prefix, "file", index, "-"); source_input_with_map(out, path, file_bytes, target, prefix, group_map); index++; path.clear(); file_bytes.clear(); }
    out.append("</main></body></html>"); return true;
}
fn page_source_head(out: u8[>..]&) {
    head(out, "Gandr / Page sources");
    out.append("<main class=\"container source-content\"><a href=\"/learn\">Documentation</a> · <a href=\"/source/components\">Shared components and global CSS</a><h1>Page sources</h1><p>The exact authored page, layout and page-specific CSS files captured by this build. Shared components and global CSS are shown once in the linked shared Source view. CSS discovery does not imply automatic stylesheet application.</p>");
}
fn page_source_input(out: u8[>..]&, file: const u8[:], bytes: const u8[:], target: const u8[:], prefix: const u8[:], source_map: const u8[:]) {
    if file == "website/components.gsx" || file == "website/site.css" { return; }
    source_input_with_map(out, file, bytes, target, prefix, source_map);
}
fn page_source(out: u8[>..]&, source_id: i64, route: const u8[:]) {
    page_source_head(out);
    var target:     u8[>..] = []; target.append("/source/page"); target.append(route);
    var source_map: u8[>..] = []; generated_map(source_map);
    for index in page_routes::source_count(source_id) { let file = page_routes::source_file(source_id, index); let bytes = page_routes::source_bytes(source_id, index); var prefix: u8[>..] = []; format(prefix, "file", index, "-"); if file != "website/components.gsx" { append_source_map(source_map, file, bytes, target, prefix); } }
    for index in page_routes::source_count(source_id) { let file = page_routes::source_file(source_id, index); let bytes = page_routes::source_bytes(source_id, index); var prefix: u8[>..] = []; format(prefix, "file", index, "-"); page_source_input(out, file, bytes, target, prefix, source_map); }
    if page_routes::source_count(source_id) > 0 && page_routes::source_file(source_id, 0) == "website/routes/features.gsx" { var listing_source: u8[>..] = []; feature_assets::listing_source(listing_source); source_input(out, "website/features/catalog.goose", listing_source, target, "catalog-"); }
    if page_routes::source_count(source_id) > 0 && page_routes::source_file(source_id, 0) == "website/routes/roadmap.gsx" { var roadmap_source: u8[>..] = []; feature_assets::roadmap_source(roadmap_source); source_input(out, "website/roadmap/roadmap_catalog.goose", roadmap_source, target, "catalog-"); }
    out.append("</main></body></html>");
}
fn documentation_alias(path: u8[>..]&) {
    var next: u8[>..] = [];
    if path == "/docs/reference" || starts_with(path, "/docs/reference/") {
        next.append("/reference"); next.append(path[15..]);
    } else if path == "/docs" || starts_with(path, "/docs/") {
        next.append("/learn"); next.append(path[5..]);
    } else { return; }
    path.clear(); path.append(next);
}
fn extension_alias(path: u8[>..]&) {
    if path == "/tools/auth" || path == "/tools/auth/" { path.clear(); path.append("/extensions/auth"); return; }
    if path == "/tools/database" || path == "/tools/database/" { path.clear(); path.append("/extensions/database"); return; }
    if path == "/tools/i18n" || path == "/tools/i18n/" { path.clear(); path.append("/extensions/i18n"); return; }
    if path == "/tools/ui" || path == "/tools/ui/" { path.clear(); path.append("/extensions/ui"); return; }
    if path == "/tools/search" || path == "/tools/search/" { path.clear(); path.append("/extensions/search"); return; }
    if path == "/learn/building/authentication" || path == "/learn/building/authentication/" { path.clear(); path.append("/extensions/auth/guide"); return; }
    if path == "/learn/building/database-tasks" || path == "/learn/building/database-tasks/" { path.clear(); path.append("/extensions/database/async-tasks"); return; }
    if path == "/learn/building/internationalization" || path == "/learn/building/internationalization/" { path.clear(); path.append("/extensions/i18n/guide"); return; }
}
fn handle(id: i64, target: const u8[:]) -> bool {
    source_css.clear(); source_css_current = false;
    if target == "/source" || starts_with(target, "/source/") { source_css_current = application_dev::asset("/__gandr_dev/css", source_css) == 4; }
    var path: u8[>..] = [];
    if !page_routes::normalize(path, target) { return false; }
    refresh_components();
    documentation_alias(path);
    extension_alias(path);
    if path == "/samples" { path.clear(); path.append("/samples/todo"); }
    if path == "/examples" || starts_with(path, "/examples/") { var next: u8[>..] = []; next.append("/learn"); next.append(path); path.clear(); path.append(next); }
    if path == "/source/page/examples" || starts_with(path, "/source/page/examples/") { var next: u8[>..] = []; next.append("/source/page/learn"); next.append(path[12..]); path.clear(); path.append(next); }
    example_sources::canonical_example(path);
    // Aliases establish demand for their canonical filesystem route, too.
    let query = find(target, "?"); let original = if query >= 0 { target[..query] } else { target };
    if application_dev::enabled && path != original {
        var development: u8[>..] = []; let mime = application_dev::asset(path, development, page_routes::development_route_revision(path));
        if mime >= 0 { reply(id, 200, mime, development); return true; }
    }
    // A persistent development host must serve the current stylesheet on the
    // initial request too, before the browser's CSS replacement poll runs.
    if path == "/site.css" {
        var fresh: u8[>..] = [];
        if application_dev::asset("/__gandr_dev/css", fresh) == 4 { reply(id, 200, 4, fresh); return true; }
    }
    if dev_pages::enabled() {
        var dev_asset: u8[>..] = []; let mime = dev_pages::asset(path, dev_asset);
        if mime >= 0 { reply(id, 200, mime, dev_asset); return true; }
        if path == "/site.css" { var fresh: u8[>..] = []; if read_file("website/site.css", fresh) { reply(id, 200, 4, fresh); return true; } }
    }
    if todo_server::handle(id, path) { return true; }
    if website_graphics::handle(id, path) { return true; }
    // Compatibility entry after renaming the comparison page to Benchmarks.
    if path == "/performance" || path == "/performance/" { path.clear(); path.append("/benchmarks"); }
    if path == "/site-chrome.js" { reply(id, 200, 2, chrome); return true; }
    if path == "/sitemap.xml" { reply(id, 200, 13, sitemap); return true; }
    if path == "/robots.txt" { reply(id, 200, 0, robots); return true; }
    if path == "/discord.svg" { reply(id, 200, 9, discord_mark); return true; }
    if path == "/preview-layout.js" { presentation_asset(id, 2, "website/public/preview-layout.js", preview_layout_js); return true; }
    if path == "/preview-layout.css" { presentation_asset(id, 4, "website/public/preview-layout.css", preview_layout_css); return true; }
    if path == "/landing-brand.js" { presentation_asset(id, 2, "website/public/landing-brand.js", landing_brand_js); return true; }
    if path == "/document-clock.js" { reply(id, 200, 2, document_clock); return true; }
    if path == "/demos/async-submit" { reply(id, 200, 1, async_submit_demo); return true; }
    if path == "/async-submit.wasm" { reply(id, 200, 3, async_submit_wasm); return true; }
    if path == "/demos/async-keyboard" { reply(id, 200, 1, async_keyboard_demo); return true; }
    if path == "/async-keyboard.wasm" { reply(id, 200, 3, async_keyboard_wasm); return true; }
    if path == "/demos/async-helpers" { reply(id, 200, 1, text_helper_demo); return true; }
    if path == "/async-helpers.wasm" { reply(id, 200, 3, text_helper_wasm); return true; }
    if path == "/demos/async-focus" { reply(id, 200, 1, focus_async_demo); return true; }
    if path == "/async-focus.wasm" { reply(id, 200, 3, focus_async_wasm); return true; }
    if path == "/demos/async-constants" { reply(id, 200, 1, constant_async_demo); return true; }
    if path == "/async-constants.wasm" { reply(id, 200, 3, constant_async_wasm); return true; }
    if path == "/demos/typed-content" { reply(id, 200, 1, typed_content); return true; }
    if path == "/async-execution.css" { reply(id, 200, 4, execution_css); return true; }
    if path == "/route-preload.js" { reply(id, 200, 2, preload_bridge); return true; }
    if path == "/_gandr/route-assets.json" {
        var plan: u8[>..] = []; format(plan, "{\"version\":1,\"enabled\":", site_config::PRELOAD_ENABLED, ",\"intentDelayMs\":", site_config::PRELOAD_INTENT_DELAY_MS, ",\"routes\":");
        page_routes::preload_routes(plan); plan.append("}"); reply(id, 200, 6, plan); return true;
    }
    if path == "/logo.png" { reply(id, 200, 7, logo); return true; }
    if path == "/github.svg" { reply(id, 200, 9, github_mark); return true; }
    if path == "/docs-sidebar.js" { presentation_asset(id, 2, "website/public/docs-sidebar.js", docs_sidebar_js); return true; }
    if path == "/word-reveal.js" { presentation_asset(id, 2, "website/public/word-reveal.js", word_reveal_js); return true; }
    if path == "/async-graph.js" { presentation_asset(id, 2, "website/public/async-graph.js", async_graph_js); return true; }
    if path == "/site.css" { reply(id, 200, 4, css); return true; }
    // This website uses the normal compiler's per-route browser bindings.
    // The fixed generated names are served lazily so watch can add refs.
    if path == "/_pages/bindings.js" || path == "/_pages/browser-host.js" {
        let name = if path == "/_pages/bindings.js" { "bindings.js" } else { "browser-host.js" };
        var bytes: u8[>..] = [];
        if read_file(str("build/gandr/", name), bytes) { reply(id, 200, 2, bytes); return true; }
        reply(id, 404, 0, "browser binding asset unavailable"); return true;
    }
    var out: u8[>..] = [];
    if benchmark_assets::read(path, out) { reply(id, 200, 6, out); return true; }
    if page_routes::asset(path, out) { reply(id, 200, 3, out); return true; }
    if path == "/source/page" || starts_with(path, "/source/page/") {
        let source_target = if path.len == 12 { "/" } else { path[12..] };
        var source_path: u8[>..] = []; source_path.append(if source_target == "/performance" { "/benchmarks" } else { source_target }); documentation_alias(source_path); extension_alias(source_path);
        if source_path == "/samples" || source_path == "/samples/" { source_path.clear(); source_path.append("/samples/todo"); }
        if dev_pages::removed(source_path) { reply(id, 404, 0, "Not found"); return true; }
        if dev_source(out, source_path) { reply(id, 200, 1, out); return true; }
        let source_id = page_routes::find(source_path);
        if source_id < 0 { return false; }
        if !refresh_components(source_id) { reply(id, 503, 0, "Shared source is not available yet; open / and retry /source/page."); return true; }
        page_source(out, source_id, source_target); reply(id, 200, 1, out); return true;
    }
    if benchmark_history_routes::handle(path, out) { reply(id, 200, 1, out); return true; }
    var history_source: u8[>..] = [];
    if benchmark_history_routes::source(path, history_source) {
        head(out, "Gandr / Benchmark history source");
        out.append("<main class=\"container source-content\"><a href=\"/benchmarks/history\">Benchmark history</a> · <a href=\"/source/benchmark-history/template\">Authored page template</a><h1>Benchmark history source</h1><p>The generated page and authored template captured by this build.</p>");
        source_input(out, path, history_source, "/source/components");
        if path != "/source/benchmark-history/template" { var template: u8[>..] = []; if benchmark_history_routes::source("/source/benchmark-history/template", template) { source_input(out, "website/routes/benchmarks/history.gsx", template, "/source/components"); } }
        source_input(out, "website/site.css", css, "/source/components"); out.append("</main></body></html>"); reply(id, 200, 1, out); return true;
    }
    if dev_pages::removed(path) { reply(id, 404, 0, "Not found"); return true; }
    if dev_document(out, path) { reply(id, 200, 1, out); return true; }
    let page = page_routes::find(path);
    if page >= 0 {
        refresh_components(page);
        head(out, page_routes::title(page), page);
        let wasm = page_routes::wasm(page);
        if wasm.len > 0 { out.append("<div id=\"solid-view\">"); }
        var image: u8[>..] = []; page_routes::html(page, out, image);
        if wasm.len > 0 {
            out.append("</div><script id=\"solid-state\" type=\"application/octet-stream\" data-wasm=\"");
            syntax::escaped(out, wasm); out.append("\">"); base64::encode(out, image);
            out.append("</script><script type=\"module\" src=\"/solid-bridge.js\"></script>");
        }
        out.append("</body></html>");
        if path == "/benchmarks" || path == "/learn" || starts_with(path, "/learn/") || path == "/reference" || starts_with(path, "/reference/") || path == "/extensions" || starts_with(path, "/extensions/") {
            var enriched: u8[>..] = []; learn_examples::decorate(enriched, out, path);
            var document: u8[>..] = []; docs_navigation::decorate(document, enriched, path);
            out.clear(); out.append(document);
        }
        // Bind the existing navigation link to this matched route's source snapshot.
        var updated: u8[>..] = []; let marker = "class=\"nav-source\" href=\"/source\"";
        let at = find(out, marker);
        if at >= 0 {
            updated.append(out[..at]); updated.append("class=\"nav-source\" href=\"/source/page");
            var clean: u8[>..] = []; page_routes::normalize(clean, path);
            if clean.len > 1 && clean[clean.len - 1] == '/' { clean.resize(clean.len - 1); }
            updated.append(clean); updated.push('"'); updated.append(out[at + marker.len..]); out.clear(); out.append(updated);
        }
    } else if path == "/source" || path == "/source/site" {
        let home = page_routes::find("/");
        if !refresh_components(home) { reply(id, 503, 0, "Shared source is not available yet; open / and retry /source."); return true; }
        page_source(out, home, "/");
    }
    else if starts_with(path, "/source/example/") {
        let prefix = "/source/example/"; let name = path[prefix.len..]; var m: u8[>..] = []; generated_map(m);
        if name.len == 0 || !generated_example_source(out, name, m) { return false; }
    }
    else if path == "/source/components" {
        if !refresh_components(page_routes::find("/")) { reply(id, 503, 0, "Shared source is not available yet; open / and retry /source/components."); return true; }
        source_page(out, "website/components.gsx", components, syntax::GSX);
    }
    else if path == "/source/docs" { page_source(out, page_routes::find("/learn"), "/learn"); }
    else if path == "/source/styles" { source_page(out, "website/site.css", css, 0); }
    else if path == "/source/server" { source_page(out, "website/server.goose", server_source, syntax::GOOSE); }
    else if path == "/readme" {
        refresh_readme();
        head(out, "Gandr / Project README");
        out.append("<main class=\"container readme-content\"><p><a href=\"/source/readme\">View Markdown source</a></p><article class=\"docs-content\">");
        out.append(readme_html); out.append("</article></main></body></html>");
    }
    else if path == "/source/readme" { refresh_readme(); source_page(out, "README.md", readme, syntax::MARKDOWN); }
    else if path == "/source/documentation" { source_page(out, "docs/executable-examples.md", documentation_examples, syntax::MARKDOWN); }
    else { return false; }
    reply(id, 200, 1, out); return true;
}

fn dev_document(out: u8[>..]&, path: const u8[:]) -> bool {
    var h: u8[>..] = []; var body: u8[>..] = []; var image: u8[>..] = []; var wasm: u8[>..] = []; var sources: u8[>..] = [];
    if !dev_pages::page(path, h, body, image, wasm, sources) { return false; }
    head(out, "Gandr", page_routes::find(path), h);
    if wasm.len > 0 { out.append("<div id=\"solid-view\">"); } out.append(body);
    if wasm.len > 0 { out.append("</div><script id=\"solid-state\" type=\"application/octet-stream\" data-wasm=\""); syntax::escaped(out, wasm); out.append("\">"); out.append(image); out.append("</script><script type=\"module\" src=\"/solid-bridge.js\"></script>"); }
    out.append("</body></html>"); var enriched: u8[>..] = []; learn_examples::decorate(enriched, out, path);
    var decorated: u8[>..] = []; docs_navigation::decorate(decorated, enriched, path); out.clear(); out.append(decorated);
    let marker = "class=\"nav-source\" href=\"/source\""; let at = find(out, marker);
    if at >= 0 { var updated: u8[>..] = []; updated.append(out[..at]); updated.append("class=\"nav-source\" href=\"/source/page"); updated.append(path); updated.push('"'); updated.append(out[at + marker.len..]); out.clear(); out.append(updated); }
    return true;
}
fn dev_source(out: u8[>..]&, path: const u8[:]) -> bool {
    var h: u8[>..] = []; var body: u8[>..] = []; var image: u8[>..] = []; var wasm: u8[>..] = []; var sources: u8[>..] = [];
    if !dev_pages::page(path, h, body, image, wasm, sources) { return false; }
    var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let items, error = json::parse(sources, nodes, scratch); if error.len > 0 { return false; }
    guard items else { return false; }
    var target: u8[>..] = []; format(target, "/source/page", path); var map: u8[>..] = []; generated_map(map);
    var item = items.first; var index: i64 = 0;
    while item { let file, ok = json::as_string(json::member(item, "file")); let bytes, good = json::as_string(json::member(item, "bytes")); if !ok || !good { return false; } var prefix: u8[>..] = []; format(prefix, "file", index, "-"); if file != "website/components.gsx" { append_source_map(map, file, bytes, target, prefix); } index++; item .= item.next; }
    page_source_head(out); item .= items.first; index = 0;
    while item { let file, _ = json::as_string(json::member(item, "file")); let bytes, _ = json::as_string(json::member(item, "bytes")); var prefix: u8[>..] = []; format(prefix, "file", index, "-"); page_source_input(out, file, bytes, target, prefix, map); index++; item .= item.next; }
    out.append("</main></body></html>"); return true;
}
