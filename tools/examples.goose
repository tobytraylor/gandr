import text from "../packages/runtime/tasks/third_party/goose_text";
import doc_links from "../website/documentation";
// Materialize source-backed GSX display components. Application tabs remain GSX.
import std;
import os;
import json;
import common from "../packages/compiler";
import common.sha256;
import syntax from "../packages/highlight";
import example_evidence from "../tools/verification/example_evidence";
import profile_plan from "../tools/verification/profile_plan";
import catalog from "../website/examples";

struct VerifiedOutput { id: gs::Text, source: gs::Text, stdout: gs::Text, mode: gs::Text, native: gs::Text, wasm: gs::Text }
var verified: VerifiedOutput[>..] = [];

fn json_string(node: json::Node?, key: const u8[:], required: bool = false) -> gs::Text {
    let value = json::member(node, key);
    if !value { if required { gs::fail(str("documentation output registry missing ", key)); } return gs::Text {}; }
    let text, ok = json::as_string(value);
    if !ok { gs::fail(str("documentation output registry field is not a string: ", key)); }
    return gs::store(text);
}
fn receipt_path(directory: gs::Text, leaf: const u8[:]) -> gs::Text { return gs::cat(directory, gs::store("/"), gs::store(leaf)); }

fn load_verified_outputs() {
    var raw:           u8[>..]         = []; if !read_file("docs/examples.json", raw) { gs::fail("cannot read documentation output registry"); }
    var receipt:       u8[>..]         = []; if !read_file("build/doc-examples/snippets.json", receipt) { gs::fail("run the documentation checker before publishing example output"); }
    var receipt_nodes: json::Node[>..] = []; var receipt_text: u8[>..] = [];
    let publication, receipt_error = json::parse(receipt, receipt_nodes, receipt_text); if receipt_error.len > 0 { gs::fail(receipt_error); }
    if !gs::eq(json_string(publication, "registrySha256", true), sha256::hex(raw)) { gs::fail("verified documentation output registry has changed; rerun the documentation checker"); }
    let sources = json::member(publication, "sources");
    var display: u8[>..] = [];
    if !read_file("build/doc-examples/snippets.gsx", display) || !gs::eq(json_string(publication, "displaySha256", true), sha256::hex(display)) { gs::fail("verified documentation display has changed; rerun the documentation checker"); }
    var document: json::Node[>..] = []; var decoded: u8[>..] = [];
    let root, error = json::parse(raw, document, decoded); if error.len > 0 { gs::fail(error); }
    let snippets = json::member(root, "snippets"); if !snippets { gs::fail("documentation output registry has no snippets"); }
    match snippets.val { Arr => {}, _ => { gs::fail("documentation output registry snippets is not an array"); } }
    // The publication receipt proves that the display was generated from the
    // registry.  The run report separately proves that the selected source was
    // actually compiled/executed; do not turn a copied stdout field into an
    // explorer verification claim.
    var report_raw: u8[>..] = [];
    let report_path = json_string(publication, "report", true);
    if !read_file(gs::view(report_path), report_raw) { gs::fail("documentation receipt report is missing; rerun the documentation checker"); }
    var report_nodes: json::Node[>..] = []; var report_text: u8[>..] = [];
    let report, report_error = json::parse(report_raw, report_nodes, report_text); if report_error.len > 0 { gs::fail(report_error); }
    let report_cases = json::member(report, "cases"); if !report_cases { gs::fail("documentation run report has no cases"); }
    let report_plan = json_string(report, "planSha256", true);
    if !gs::same(report_plan, json_string(publication, "planSha256", true)) { gs::fail("documentation publication and run report plan differ"); }
    var plan_raw:   u8[>..]         = []; if !read_file(gs::view(json_string(publication, "plan", true)), plan_raw) { gs::fail("documentation plan is missing; rerun the documentation checker"); }
    var plan_nodes: json::Node[>..] = []; var plan_text: u8[>..] = []; let plan, plan_error = json::parse(plan_raw, plan_nodes, plan_text); if plan_error.len > 0 { gs::fail(plan_error); }
    let plan_cases = json::member(plan, "cases"); if !plan_cases { gs::fail("documentation plan has no cases"); }
    var item = snippets.first;
    while item {
        let id = json_string(item, "id", true); let source = json_string(item, "file", true);
        let mode = json_string(item, "mode", true); let stdout = json_string(item, "stdout");
        if stdout.len > 0 || json::member(item, "stdout") != null {
            if !gs::eq(mode, "run") { gs::fail(str("output registry entry is not runnable: ", gs::view(id))); }
            let observed = json::member(sources, gs::view(id));
            var program: u8[>..] = [];
            if !observed || !gs::same(json_string(observed, "file", true), source) || !read_file(gs::view(source), program) || !gs::eq(json_string(observed, "sha256", true), sha256::hex(program)) { gs::fail(str("verified output source has changed or is missing: ", gs::view(id))); }
            var case = report_cases.first; var matched = false; var native = gs::Text {}; var wasm = gs::Text {};
            while case {
                if gs::same(json_string(case, "id", true), id) {
                    if matched { gs::fail(str("ambiguous documentation run receipt: ", gs::view(id))); }
                    matched = true;
                    if !gs::eq(json_string(case, "status", true), "passed") || !gs::same(json_string(case, "file", true), source) || !gs::eq(json_string(case, "sourceSha256", true), sha256::hex(program)) { gs::fail(str("documentation run receipt is stale or failed: ", gs::view(id))); }
                    native = json_string(case, "nativeSha256", true); wasm = json_string(case, "wasmSha256");
                    if native.len == 0 { gs::fail(str("documentation run receipt has no native artifact: ", gs::view(id))); }
                    var planned = plan_cases.first; var plan_match = false;
                    while planned {
                        if gs::same(json_string(planned, "id", true), id) {
                            if plan_match { gs::fail(str("ambiguous documentation plan case: ", gs::view(id))); }
                            plan_match = true; let directory = json_string(planned, "directory", true); var artifact: u8[>..] = [];
                            if !read_file(gs::view(receipt_path(directory, "native")), artifact) || !gs::same(gs::store(sha256::hex(artifact)), native) { gs::fail(str("native artifact changed since receipt: ", gs::view(id))); }
                            if wasm.len > 0 { artifact.clear(); if !read_file(gs::view(receipt_path(directory, "client.wasm")), artifact) || !gs::same(gs::store(sha256::hex(artifact)), wasm) { gs::fail(str("Wasm artifact changed since receipt: ", gs::view(id))); } }
                        }
                        planned .= planned.next;
                    }
                    if !plan_match { gs::fail(str("documentation plan case is missing: ", gs::view(id))); }
                }
                case .= case.next;
            }
            if !matched { gs::fail(str("missing documentation run receipt: ", gs::view(id))); }
            for old in verified { if gs::same(old.id, id) { gs::fail("duplicate documentation output id"); } }
            verified.push(VerifiedOutput { id: id, source: source, stdout: stdout, mode: mode, native: native, wasm: wasm });
        }
        item .= item.next;
    }
}

fn verified_output(id: gs::Text, source: gs::Text) -> gs::Text {
    if id.len == 0 { return gs::Text {}; }
    var found = false; var result = gs::Text {};
    for item in verified {
        if gs::same(item.id, id) {
            if found { gs::fail(str("ambiguous documentation output id: ", gs::view(id))); }
            if !gs::same(item.source, source) { gs::fail(str("documentation output source mismatch for ", gs::view(id))); }
            found = true; result = item.stdout;
        }
    }
    if !found { gs::fail(str("missing verified documentation output: ", gs::view(id))); }
    return result;
}
fn receipt_text(node: json::Node?, key: const u8[:]) -> gs::Text {
    let value = json::member(node, key); if !value { gs::fail(str("example receipt missing ", key)); }
    let result, ok = json::as_string(value); if !ok { gs::fail(str("example receipt field is not text: ", key)); } return gs::store(result);
}
fn validate_example_receipt(path: gs::Text, target: gs::Text, profile: gs::Text, source: gs::Text) -> bool {
    var raw: u8[>..] = []; if !read_file(gs::view(path), raw) { return false; }
    example_evidence::validate(gs::view(path));
    var nodes: json::Node[>..] = []; var decoded: u8[>..] = [];
    let root, error = json::parse(raw, nodes, decoded); if error.len > 0 { gs::fail(error); }
    let version, version_ok = json::as_i64(json::member(root, "version"));
    if profile_plan::known(gs::view(target)) && (!version_ok || version != 2) { gs::fail("canonical profile publication requires a version 2 source-plan receipt"); }
    let examples = json::member(root, "examples"); if !examples { gs::fail("example receipt has no examples"); } var item = examples.first; var found = false;
    while item {
        if gs::same(receipt_text(item, "id"), target) { if found { gs::fail(str("duplicate example receipt target: ", gs::view(target))); } found = true;
            if !gs::same(receipt_text(item, "profile"), profile) { gs::fail(str("example receipt profile mismatch: ", gs::view(target))); }
            let source_item = json::member(item, "source"); if !source_item || !gs::same(receipt_text(source_item, "path"), source) { gs::fail(str("example receipt source mismatch: ", gs::view(target))); }
            var bytes: u8[>..] = []; if !read_file(gs::view(source), bytes) || !gs::same(gs::store(sha256::hex(bytes)), receipt_text(source_item, "sha256")) { gs::fail(str("example receipt source is stale: ", gs::view(target))); }
            let tests = json::member(item, "tests"); if !tests { gs::fail(str("example receipt has no tests: ", gs::view(target))); } var test = tests.first; var passed: i64 = 0;
            while test { if gs::eq(receipt_text(test, "status"), "passed") && gs::same(receipt_text(test, "target"), target) && gs::same(receipt_text(test, "profile"), profile) { passed++; } test .= test.next; }
            if passed < 1 { gs::fail(str("example receipt has no passed matching test: ", gs::view(target))); }
        }
        item .= item.next;
    }
    if !found { gs::fail(str("example receipt target is missing: ", gs::view(target))); }
    return true;
}

fn evidence_coverage(path: gs::Text) -> gs::Text {
    var raw:   u8[>..]         = []; if !read_file(gs::view(path), raw) { gs::fail("missing validated receipt"); }
    var nodes: json::Node[>..] = []; var decoded: u8[>..] = [];
    let root, error = json::parse(raw, nodes, decoded); if error.len > 0 { gs::fail(error); }
    let version, ok = json::as_i64(json::member(root, "version"));
    return gs::store(if ok && version == 2 { "declared-source-inputs" } else { "primary-source-and-listed-artifacts" });
}
fn write_changed(path: const u8[:], bytes: const u8[:]) {
    var previous: u8[>..] = [];
    if read_file(path, previous) && previous == bytes { return; }
    if !write_file_atomic(path, bytes) { gs::fail("cannot write example catalog output"); }
}
fn text(out: u8[>..]&, bytes: const u8[:]) {
    out.push('{'); json::format_string(out, bytes); out.push('}');
}
fn member(out: u8[>..]&, name: const u8[:], value: gs::Text) {
    out.push(','); json::format_string(out, name); out.push(':'); json::format_string(out, gs::view(value));
}
fn page_path(out: u8[>..]&, section: gs::Text, slug: gs::Text) {
    out.push('/'); out.append(if gs::eq(section, "examples") { "learn/examples" } else { gs::view(section) });
    if slug.len > 0 { out.push('/'); out.append(gs::view(slug)); }
}
fn valid_name(name: gs::Text, slug: bool) -> bool {
    for c, i in gs::view(name) {
        if slug { if !gs::name_char(c) && c != '-' { return false; } }
        else if (i == 0 && !gs::name_start(c)) || !gs::name_char(c) { return false; }
    }
    return slug || name.len > 0;
}
fn source_language(file: const u8[:]) -> const u8[:] {
    if ends_with(file, ".gsx") { return "language-gsx"; }
    if ends_with(file, ".md") { return "language-markdown"; }
    if ends_with(file, ".css") { return "language-css"; }
    if ends_with(file, ".json") { return "language-json"; }
    if ends_with(file, ".js") || ends_with(file, ".mjs") { return "language-javascript"; }
    if ends_with(file, ".py") { return "language-python"; }
    if ends_with(file, ".goose") { return "language-goose"; }
    return "language-text";
}
// Multi-directory examples offer a List/Tree choice. A single directory uses
// only the file list, without redundant controls or reactive tree state.
fn parent_folder(path: const u8[:]) -> const u8[:] {
    var slash: i64 = -1; var cursor = path.len;
    while cursor > 0 { cursor--; if path[cursor] == '/' { slash = cursor; break; } }
    if slash < 0 { return path[..0]; }
    return path[..slash];
}
fn file_tree_available(files: const gs::Text[:]) -> bool {
    if files.len < 2 { return false; }
    let first = parent_folder(gs::view(files[0]));
    for file in files { if parent_folder(gs::view(file)) != first { return true; } }
    return false;
}
fn file_state(out: u8[>..]&, files: const gs::Text[:], default_file: i64) {
    format(out, "signal sourceFile=", default_file, ";");
    if file_tree_available(files) { out.append("signal fileTree=true;"); }
}
fn project_file(out: u8[>..]&, root: gs::Text, relative: const u8[:], index: i64) -> bool {
    var path:  u8[>..] = []; format(path, gs::view(root), "/", relative);
    var bytes: u8[>..] = []; if !read_file(path, bytes) { gs::fail(str("missing project example file: ", path)); return false; }
    format(out, "<section id=\"example-file-panel-", index, "\" aria-label=");
    var label: u8[>..] = []; format(label, "Source: ", relative); text(out, label);
    format(out, " class={sourceFile == ", index, " ? \"example-file-panel\" : \"example-file-panel is-hidden\"}><p class=\"example-filename\">");
    text(out, relative); out.append("</p><pre><code class=\"");
    out.append(source_language(relative));
    out.append("\">");
    text(out, bytes);
    out.append("</code></pre></section>"); return true;
}
fn file_button(out: u8[>..]&, file: gs::Text, index: i64, label: const u8[:], list: bool = false) {
    out.append("<button type=\"button\"");
    if list { format(out, " id=\"example-file-", index, "\""); }
    out.append(" aria-label="); var accessible: u8[>..] = [];
    if !list { accessible.append("Open "); } accessible.append(gs::view(file)); text(out, accessible);
    format(out, " class={sourceFile == ", index, " ? \"example-file-link selected\" : \"example-file-link\"} aria-pressed={sourceFile == ", index, "} onClick={() => sourceFile = ", index, "}>"); text(out, label); out.append("</button>");
}
recursive fn file_tree(out: u8[>..]&, files: const gs::Text[:], prefix: gs::Text) {
    for file, index in files {
        let path = gs::view(file); if !starts_with(path, gs::view(prefix)) { continue; } let rest = path[prefix.len..]; let slash = find(rest, "/");
        if slash >= 0 {
            let folder = gs::cat(prefix, gs::store(rest[..slash + 1])); var seen = false; for old, j in files { if j < index && starts_with(gs::view(old), gs::view(folder)) { seen = true; } }
            if seen { continue; } out.append("<li><details><summary>"); text(out, rest[..slash]); out.append("</summary><ul>"); file_tree(out, files, folder); out.append("</ul></details></li>");
        } else { out.append("<li>"); file_button(out, file, index, rest); out.append("</li>"); }
    }
}
fn file_explorer(out: u8[>..]&, files: const gs::Text[:]) {
    let tree = file_tree_available(files);
    out.append("<div class=\"example-file-explorer\" aria-label=\"Project files\">");
    if tree { out.append("<div class=\"example-file-view\" role=\"group\" aria-label=\"File display\"><button type=\"button\" aria-pressed={!fileTree} class={fileTree ? \"\" : \"selected\"} onClick={() => fileTree=false}>List</button><button type=\"button\" aria-pressed={fileTree} class={fileTree ? \"selected\" : \"\"} onClick={() => fileTree=true}>Tree</button></div>"); }
    out.append("<div role=\"group\" aria-label=\"Project source files\" class=");
    out.append(if tree { "{fileTree ? \"is-hidden\" : \"example-file-list\"}" } else { "\"example-file-list\"" }); out.append(">");
    for file, index in files { file_button(out, file, index, gs::view(file), true); }
    out.append("</div>");
    if tree { out.append("<ul class={fileTree ? \"example-file-tree\" : \"is-hidden\"}>"); file_tree(out, files, gs::Text {}); out.append("</ul>"); }
    out.append("</div>");
}
fn project_paths(root: gs::Text) -> gs::Text[>..] {
    var path: u8[>..] = []; format(path, gs::view(root), "/app.json"); var raw: u8[>..] = [];
    if !read_file(path, raw) { gs::fail(str("missing project metadata: ", path)); }
    var nodes: json::Node[>..] = []; var decoded: u8[>..] = []; let doc, error = json::parse(raw, nodes, decoded); if error.len > 0 { gs::fail(error); }
    let files = json::member(doc, "exampleFiles"); if !files { gs::fail("project metadata must declare exampleFiles"); }
    match files.val { Arr => {}, _ => { gs::fail("project exampleFiles must be an array"); } }
    var result: gs::Text[>..] = []; var item = files.first;
    while item { let name, ok = json::as_string(item); if !ok || name.len == 0 { gs::fail("project exampleFiles must contain strings"); }
        let stored = gs::store(name); for old in result { if gs::same(old, stored) { gs::fail("duplicate project example file"); } }
        result.push(stored); item .= item.next; }
    return result;
}
fn entry_files(entry: const example_catalog::Entry&) -> gs::Text[>..] {
    if entry.file_count == 0 { return project_paths(entry.project); }
    var files: gs::Text[>..] = [];
    for i in entry.file_count { files.push(entry.files[i]); }
    return files;
}
fn project_manifest(out: u8[>..]&, root: gs::Text, files: gs::Text[:]) {
    out.append(",\"projectFiles\":[");
    var first = true;
    for relative in files {
        var path: u8[>..] = []; format(path, gs::view(root), "/", gs::view(relative)); var bytes: u8[>..] = [];
        if !read_file(path, bytes) { gs::fail(str("missing project example file: ", path)); }
        if !first { out.push(','); } first = false;
        out.push('{'); json::format_string(out, "path"); out.push(':'); json::format_string(out, gs::view(relative));
        out.append(",\"sha256\":"); json::format_string(out, sha256::hex(bytes)); out.push('}');
    }
    out.push(']');
}
// A compact player for complete source-backed documentation examples. State
// and tab switching use the same GSX/Wasm model as the explorer.
fn documentation_player(out: u8[>..]&, entry: example_catalog::Entry, files: const gs::Text[:], default_file: i64) {
    format(out, "fn ", gs::view(entry.component), "Player() { signal preview=false;signal started=false;");
    if files.len > 0 { file_state(out, files, default_file); }
    format(out, "return(<div class=\"docs-example-player\" data-example-player=\"", gs::view(entry.component), "Source\">");
    out.append("<div class=\"example-tabs\" role=\"group\" aria-label=\"Example view\"><button type=\"button\" class={preview ? \"example-tab\" : \"example-tab selected\"} aria-pressed={!preview} onClick={() => preview=false}>Code</button><button type=\"button\" class={preview ? \"example-tab selected\" : \"example-tab\"} aria-pressed={preview} onClick={() => {started=true;preview=true;}}>Preview</button><a href={"); json::format_string(out, gs::view(entry.preview)); out.append("}>Open demo ↗</a></div>");
    out.append("<section class={preview ? \"example-code-panel is-hidden\" : \"example-code-panel\"}>");
    if files.len > 0 {
        out.append("<div class=\"example-project-files\">"); file_explorer(out, files);
        out.append("<div class=\"example-source-files\">");
        for file, index in files { project_file(out, entry.project, gs::view(file), index); }
        out.append("</div></div>");
    } else {
        out.append("<p class=\"example-filename\">"); text(out, gs::view(entry.source));
        out.append("</p><pre><"); out.append(gs::view(entry.component)); out.append("Source /></pre>");
    }
    out.append("</section>");
    out.append("<section class={preview ? \"example-preview-panel\" : \"example-preview-panel is-hidden\"}><iframe data-gandr-capture-output=\"true\" loading={started ? \"eager\" : \"lazy\"} title={"); var title: u8[>..] = []; format(title, gs::view(entry.title), " live preview"); json::format_string(out, title); out.append("} src={"); json::format_string(out, gs::view(entry.preview)); out.append("}></iframe></section></div>); }\n");
}
// Code-only compiler walkthroughs use the same file controls without implying
// that an unrelated preview is executing the displayed generated modules.
fn documentation_code_player(out: u8[>..]&, entry: example_catalog::Entry, files: const gs::Text[:], default_file: i64) {
    format(out, "fn ", gs::view(entry.component), "Player() { ");
    if files.len > 0 { file_state(out, files, default_file); }
    format(out, "return(<div class=\"docs-example-player\" data-example-player=\"", gs::view(entry.component), "Source\"><section class=\"example-code-panel\">");
    if files.len > 0 {
        out.append("<div class=\"example-project-files\">"); file_explorer(out, files);
        out.append("<div class=\"example-source-files\">");
        for file, index in files { project_file(out, entry.project, gs::view(file), index); }
        out.append("</div></div>");
    } else {
        out.append("<p class=\"example-filename\">"); text(out, gs::view(entry.source));
        out.append("</p><pre><"); out.append(gs::view(entry.component)); out.append("Source /></pre>");
    }
    out.append("</section></div>); }\n");
}
// A supporting case is a source section, not another application or iframe.
fn chapter_sections(out: u8[>..]&, owner: example_catalog::Entry) {
    var children: example_catalog::Entry[>..] = [];
    for entry in example_catalog::entries { if gs::same(entry.chapter, owner.slug) && entry.chapter.len > 0 { children.push(entry); } }
    sort(children) { a, b => a.chapter_order < b.chapter_order };
    for child in children {
        out.append("<section class=\"example-chapter-section\" id=\""); out.append(gs::view(child.slug));
        out.append("\"><h2>"); text(out, gs::view(child.title)); out.append("</h2><p>"); text(out, gs::view(child.summary));
        out.append("</p><details><summary>Source and supported profile</summary><p>"); text(out, gs::view(child.limits)); out.append("</p>");
        if child.project.len > 0 {
            let files = entry_files(child);
            for file, index in files {
                out.append("<p class=\"example-filename\">"); text(out, gs::view(child.project)); out.push('/'); text(out, gs::view(file));
                format(out, "</p><pre><", gs::view(child.component), "File", index, "Source /></pre>");
            }
        } else {
            out.append("<p class=\"example-filename\">"); text(out, gs::view(child.source));
            format(out, "</p><pre><", gs::view(child.component), "Source /></pre>");
        }
        if child.preview.len > 0 { out.append("<p><a href="); json::format_string(out, gs::view(child.preview)); out.append(">Run this source variant →</a></p>"); }
        out.append("</details></section>");
    }
}
fn module_requires(symbols: const gs::Text[:], primary: gs::Text, children: const gs::Text[:]) -> gs::Text {
    var out: u8[>..] = []; out.push('{');
    for symbol, i in symbols {
        if i > 0 { out.push(','); }
        json::format_string(out, gs::view(symbol)); out.append(": [");
        if gs::same(symbol, primary) {
            json::format_string(out, "build/site-examples/modules/navigation.gsx");
            for child in children { out.push(','); json::format_string(out, gs::view(child)); }
        }
        out.push(']');
    }
    out.push('}'); return gs::store(out);
}
fn output_module(index: u8[>..]&, path: const u8[:], body: const u8[:], symbols: const gs::Text[:], requires: gs::Text) {
    if index.len > 0 { index.push(','); }
    write_changed(path, body);
    index.append("{\"file\":"); json::format_string(index, path);
    index.append(",\"sha256\":"); json::format_string(index, sha256::hex(body));
    index.append(",\"symbols\":[");
    for symbol, i in symbols { if i > 0 { index.push(','); } json::format_string(index, gs::view(symbol)); }
    index.append("]"); index.append(",\"requires\":"); index.append(gs::view(requires)); index.push('}');
}
fn main() {
    let argv = args();
    var bootstrap = false;
    if argv.len > 1 {
        if argv[1] == "--bootstrap" && argv.len == 2 { bootstrap = true; }
        else if argv[1] == "--help" { print("usage: gsexamples [--verification-plan PROFILE | --bootstrap]"); return; }
        else if argv[1] == "--verification-plan" {
            if argv.len != 3 { gs::fail("--verification-plan requires exactly one profile id"); }
            let plan = profile_plan::emit(".", argv[2]);
            write_stdout(gs::view(plan));
            return;
        }
        else { gs::fail("unknown option (use --help)"); }
    }
    example_catalog::load();
    load_verified_outputs();
    if !is_dir("build/site-examples") && !make_dir("build/site-examples") { gs::fail("cannot create example output directory"); }
    if !is_dir("build/site-examples/modules") && !make_dir("build/site-examples/modules") { gs::fail("cannot create example module directory"); }
    var module_index: u8[>..] = [];

    var out:      u8[>..] = [];
    var manifest: u8[>..] = []; manifest.append("{\"version\":1,\"publicationMode\":"); json::format_string(manifest, if bootstrap { "bootstrap" } else { "verified" }); manifest.append(",\"examples\":[");
    out.append("// Generated by tools/examples.goose from website/examples/catalog.goose and actual sources.\n");
    out.append("fn ExamplesTree(active: i64) { return (<aside class=\"examples-sidebar\"><nav aria-label=\"Example tree\"><p class=\"eyebrow\">EXAMPLES</p><ul class=\"example-tree\">");
    var group = gs::Text {};
    var sample_component_index: i64 = 0;
    for entry, i in example_catalog::entries {
        if !gs::eq(entry.section, "examples") && !gs::eq(entry.section, "samples") { gs::fail("unknown catalog section"); }
        if !valid_name(entry.slug, true) || !valid_name(entry.component, false) { gs::fail("invalid example slug/component"); }
        for earlier, j in example_catalog::entries { if j < i && ((gs::same(entry.section, earlier.section) && gs::same(entry.slug, earlier.slug)) || gs::same(entry.component, earlier.component)) { gs::fail("duplicate example slug/component"); } }
        var route:   u8[>..] = []; format(route, "website/routes/", if gs::eq(entry.section, "examples") { "learn/examples" } else { gs::view(entry.section) }, "/", if entry.slug.len == 0 { "index" } else { gs::view(entry.slug) }, ".gsx");
        var wrapper: u8[>..] = [];
        // Consolidated supporting cases retain their catalog/source identity
        // and runtime alias, but no longer need a route wrapper.  The owner
        // walkthrough renders them as sections; the server canonicalizes the
        // historical child URL before route dispatch.
        if entry.chapter.len == 0 {
            if !read_file(route, wrapper) || find(wrapper, gs::view(entry.component)) < 0 { gs::fail("example needs a matching authored website/routes page wrapper"); }
        }
        if gs::eq(entry.section, "samples") || entry.chapter.len > 0 { continue; }
        if !gs::same(entry.group, group) {
            if group.len > 0 { out.append("</ul></li>"); }
            out.append("<li><strong>"); text(out, gs::view(entry.group)); out.append("</strong><ul>"); group = entry.group;
        }
        out.append("<li><a href=\""); page_path(out, entry.section, entry.slug);
        format(out, "\" aria-current={active == ", i, " ? \"page\" : \"false\"}>"); text(out, gs::view(entry.title)); out.append("</a></li>");
    }
    out.append("</ul></li></ul></nav><p class=\"example-tree-note\">Examples grow with the language. Each page labels its implemented scope.</p><a href=\"/roadmap\">Release checklist →</a></aside>); }\n");
    out.append("fn DocsExampleLinks() {return(<details class=\"docs-nav-group docs-example-links\"><summary>Examples</summary><div class=\"docs-nav-content\"><a href=\"/learn/examples\">All examples</a>");
    var last_group = gs::Text {};
    for entry in example_catalog::entries { if !gs::eq(entry.section, "examples") || entry.chapter.len > 0 { continue; } if !gs::same(last_group, entry.group) { if last_group.len > 0 { out.append("</ul></details>"); } out.append("<details><summary>"); text(out, gs::view(entry.group)); out.append("</summary><ul>"); last_group = entry.group; } out.append("<li><a href=\""); page_path(out, entry.section, entry.slug); out.append("\">"); text(out, gs::view(entry.title)); out.append("</a></li>"); }
    out.append("</ul></details></div></details>); }\n");
    out.append("fn DocsExamplesIndex() {return(<div class=\"site\"><Title>Examples / Learn / Gandr</Title><SiteNav /><main id=\"content\" class=\"container docs-layout\"><DocsSidebar /><article class=\"docs-content\"><p class=\"eyebrow\">LEARN / EXAMPLES</p><h1>Examples</h1><p class=\"docs-lead\">Working examples use the same source and Code/Preview players as the guides.</p>");
    last_group = gs::Text {};
    for entry in example_catalog::entries { if !gs::eq(entry.section, "examples") || entry.chapter.len > 0 { continue; } if !gs::same(last_group, entry.group) { if last_group.len > 0 { out.append("</ul>"); } out.append("<h2>"); text(out, gs::view(entry.group)); out.append("</h2><ul>"); last_group = entry.group; } out.append("<li><a href=\""); page_path(out, entry.section, entry.slug); out.append("\">"); text(out, gs::view(entry.title)); out.append("</a><p>"); text(out, gs::view(entry.summary)); out.append("</p></li>"); }
    out.append("</ul><p><a href=\"/samples\">Complete application samples →</a></p></article><DocsOnThisPage /></main><SiteFooter /></div>); }\n");
    out.append("fn SamplesTree(active: i64) { return (<aside class=\"examples-sidebar\"><nav aria-label=\"Sample applications\"><p class=\"eyebrow\">SAMPLES</p><ul class=\"example-tree\"><li><strong>Applications</strong><ul>");
    var sample_tree_index: i64 = 0;
    for entry in example_catalog::entries {
        if !gs::same(entry.section, gs::store("samples")) { continue; }
        out.append("<li><a href=\""); page_path(out, entry.section, entry.slug);
        format(out, "\" aria-current={active == ", sample_tree_index, " ? \"page\" : \"false\"}>"); text(out, gs::view(entry.title)); out.append("</a></li>");
        sample_tree_index++;
    }
    out.append("</ul></li></ul></nav><p class=\"example-tree-note\">Complete applications keep their source, configuration and styling together.</p><a href=\"/learn/examples\">Teaching examples →</a></aside>); }\n");
    let shared_symbols = [gs::store("ExamplesTree"), gs::store("DocsExampleLinks"), gs::store("DocsExamplesIndex"), gs::store("SamplesTree")];
    output_module(module_index, "build/site-examples/modules/navigation.gsx", out, shared_symbols,
                  module_requires(shared_symbols, gs::Text {}, []));
    for entry, i in example_catalog::entries {
        let module_start = out.len;
        var source: u8[>..] = [];
        if !read_file(gs::view(entry.source), source) { gs::fail("missing catalog example source"); }
        // Documentation embeds the same canonical file as the explorer.
        format(out, "fn ", gs::view(entry.component), "Source() { return (<code class=\"", source_language(gs::view(entry.source)), "\">");
        text(out, source); out.append("</code>); }\n");
        let live = entry.preview.len > 0;
        var has_receipt = false;
        if !bootstrap && entry.receipt.len > 0 && entry.target.len > 0 && entry.profile.len > 0 { has_receipt = validate_example_receipt(entry.receipt, entry.target, entry.profile, entry.source); }
        let coverage = if has_receipt { evidence_coverage(entry.receipt) } else { gs::Text {} };
        let output = verified_output(entry.output, entry.source);
        if live && entry.output.len > 0 { gs::fail("live examples cannot declare terminal output"); }
        if live {
            let path = gs::view(entry.preview);
            if path.len < 2 || path[0] != '/' || path[1] == '/' { gs::fail("example preview must be same-origin"); }
        }
        var files: gs::Text[>..] = []; var default_file: i64 = -1;
        if entry.project.len > 0 {
            files = entry_files(entry);
            for file, index in files { var full: u8[>..] = []; format(full, gs::view(entry.project), "/", gs::view(file));
                if gs::eq(entry.source, full) { default_file = index; }
            }
            if default_file < 0 { gs::fail(str("project exampleFiles must include the primary example source for ", gs::view(entry.slug), ": ", gs::view(entry.source), " (project ", gs::view(entry.project), ")")); }
            for file, index in files {
                var full: u8[>..] = []; format(full, gs::view(entry.project), "/", gs::view(file)); var bytes: u8[>..] = [];
                if !read_file(full, bytes) { gs::fail(str("missing project source for documentation: ", full, " (", gs::view(entry.slug), ")")); }
                format(out, "fn ", gs::view(entry.component), "File", index, "Source() { return (<code class=\"", source_language(gs::view(file)), "\">"); text(out, bytes); out.append("</code>); }\n");
            }
        }
        if live { documentation_player(out, entry, files, default_file); }
        if !live { documentation_code_player(out, entry, files, default_file); }
        if entry.chapter.len > 0 {
            format(out, "fn ", gs::view(entry.component), "() { return(<main><Title>Example moved / Gandr</Title><h1>");
            text(out, gs::view(entry.title)); out.append("</h1><p>This source is now part of a fuller walkthrough.</p><a href=");
            let destination = gs::cat(gs::store("/learn/examples/"), entry.chapter, gs::store("#"), entry.slug);
            json::format_string(out, gs::view(destination));
            out.append(">Continue to the walkthrough →</a></main>); }\n");
        } else {
            format(out, "fn ", gs::view(entry.component), "() {\n");
            if live { out.append("    signal preview = false;\n    signal previewStarted = false;\n"); }
            if files.len > 0 { file_state(out, files, default_file); }
            out.append("    return (<div class=\"site\"><Title>");
            var title: u8[>..] = []; format(title, gs::view(entry.title), if gs::same(entry.section, gs::store("samples")) { " / Samples / Gandr" } else { " / Examples / Gandr" }); text(out, title);
            if gs::eq(entry.section, "samples") { format(out, "</Title><SiteNav /><main id=\"content\" class=\"container examples-layout\"><SamplesTree active={", sample_component_index, "} /><article class=\"example-content\">"); }
            else { out.append("</Title><SiteNav /><main id=\"content\" class=\"container docs-layout\"><DocsSidebar /><article class=\"docs-content\">"); }
            out.append("<p class=\"eyebrow\">"); out.append(if gs::same(entry.section, gs::store("samples")) { "COMPLETE APPLICATION" } else { "LEARN BY RUNNING" }); out.append("</p><h1>"); text(out, gs::view(entry.title));
            out.append("</h1><p class=\"example-lead\">"); text(out, gs::view(entry.summary)); out.append("</p><p class=\"example-scope\">"); text(out, gs::view(entry.limits));
            out.append("</p><p class=\"example-verification\">Verification: "); out.append(if entry.output.len > 0 { "verified (profile: native-output)" } else if has_receipt { "verified (profile: " } else if entry.preview.len > 0 { "receipt not linked (profile: browser-preview)" } else { "source-only (profile: source-only)" }); if has_receipt && entry.output.len == 0 { text(out, gs::view(entry.profile)); out.append(")"); } out.append("</p>");
            if gs::same(entry.section, gs::store("samples")) && entry.download.len > 0 { out.append("<p class=\"sample-download\"><a href=\""); out.append(gs::view(entry.download)); out.append("\">Download exact sample source (.zip) ↗</a></p>"); }
            if entry.credit.len > 0 { out.append("<p class=\"docs-attribution\">Adapted from the Goose authors’ <a href={"); json::format_string(out, gs::view(entry.credit)); out.append("}>Goose by example tutorial</a>. We took these examples from there and adapted them for Gandr readers.</p>"); }
            if has_receipt { out.append("<p class=\"example-verification\">Evidence scope: "); text(out, gs::view(coverage)); out.append(".</p>"); }
            if live {
                out.append("<div class=\"example-tabs\" role=\"group\" aria-label=\"Example view\"><button id=\"example-code\" type=\"button\" class={preview ? \"example-tab\" : \"example-tab selected\"} aria-pressed={!preview} onClick={() => preview = false}>Code</button><button id=\"example-preview\" type=\"button\" class={preview ? \"example-tab selected\" : \"example-tab\"} aria-pressed={preview} onClick={() => { previewStarted = true; preview = true; }}>Preview</button><a href=\""); out.append(gs::view(entry.preview)); out.append("\">Open demo ↗</a></div>");
                out.append("<section id=\"example-code-panel\" aria-label=\"Example source\" class={preview ? \"example-code-panel is-hidden\" : \"example-code-panel\"}>");
            } else { out.append("<div class=\"example-tabs\"><strong>Code</strong><span>Preview not available here</span></div><section id=\"example-code-panel\" class=\"example-code-panel\" aria-label=\"Example source\">"); }
            if files.len > 0 {
                out.append("<div class=\"example-project-files\">"); file_explorer(out, files); out.append("<div class=\"example-source-files\">");
                for file, index in files { project_file(out, entry.project, gs::view(file), index); }
                out.append("</div></div>");
            } else {
                out.append("<p class=\"example-filename\">"); text(out, gs::view(entry.source));
                out.append("</p><pre><code class=\""); out.append(if ends_with(gs::view(entry.source), ".gsx") { "language-gsx" } else if ends_with(gs::view(entry.source), ".md") { "language-markdown" } else if ends_with(gs::view(entry.source), ".py") { "language-python" } else { "language-goose" }); out.append("\">"); text(out, source); out.append("</code></pre>");
            }
            if !live && entry.output.len > 0 {
                out.append("<div class=\"example-output\"><h2>Output</h2><pre><code>"); text(out, gs::view(output)); out.append("</code></pre><p class=\"example-output-note\">Verified native stdout from the documentation build.</p></div>");
            }
            out.append("</section>");
            if live {
                out.append("<section id=\"example-preview-panel\" aria-label=\"Executing example\" class={preview ? \"example-preview-panel\" : \"example-preview-panel is-hidden\"}><p>This is the running native page or Wasm demo. Available controls belong to the example. Switching tabs keeps its state. A reload or another example starts a fresh page.</p><iframe data-gandr-capture-output=\"true\" loading={previewStarted ? \"eager\" : \"lazy\"} title=\""); out.append(gs::view(entry.title)); out.append(" live preview\" src=\""); out.append(gs::view(entry.preview)); out.append("\"></iframe></section><p class=\"example-no-script\">Code is server rendered. Switching views needs WebAssembly and JavaScript; you can also <a href=\""); out.append(gs::view(entry.preview)); out.append("\">open the running demo directly</a>.</p>");
            }
            chapter_sections(out, entry);
            out.append("</article>"); if gs::eq(entry.section, "examples") { out.append("<DocsOnThisPage />"); } out.append("</main><SiteFooter /></div>);\n}\n");
        }
        var symbols: gs::Text[>..] = [entry.component, gs::cat(entry.component, gs::store("Source"))];
        symbols.push(gs::cat(entry.component, gs::store("Player")));
        for file, index in files { symbols.push(gs::cat(entry.component, gs::store("File"), gs::number(index), gs::store("Source"))); }
        var child_modules: gs::Text[>..] = [];
        for child in example_catalog::entries {
            if gs::same(child.chapter, entry.slug) { child_modules.push(gs::cat(gs::store("build/site-examples/modules/"), child.component, gs::store(".gsx"))); }
        }
        var module_file: u8[>..] = []; format(module_file, "build/site-examples/modules/", gs::view(entry.component), ".gsx");
        output_module(module_index, module_file, out[module_start..], symbols,
                      module_requires(symbols, entry.component, child_modules));
        if i > 0 { manifest.push(','); }
        manifest.append("{\"path\":"); var path: u8[>..] = []; page_path(path, entry.section, entry.slug); json::format_string(manifest, path);
        member(manifest, "chapter", entry.chapter);
        member(manifest, "title", entry.title); member(manifest, "group", entry.group); member(manifest, "section", entry.section); member(manifest, "download", entry.download);
        member(manifest, "verificationCoverage", coverage);
        member(manifest, "source", entry.source); member(manifest, "component", entry.component); member(manifest, "preview", entry.preview); member(manifest, "capability", entry.capability); member(manifest, "output", output); member(manifest, "outputId", entry.output); member(manifest, "project", entry.project); member(manifest, "verificationSuite", entry.suite); member(manifest, "verificationReceipt", entry.receipt); member(manifest, "verificationTarget", entry.target); member(manifest, "verificationProfile", entry.profile);
        member(manifest, "verificationMode", if has_receipt { entry.profile } else { gs::store(if entry.output.len > 0 { "native-output" } else if entry.preview.len > 0 { "browser-preview" } else { "source-only" }) }); member(manifest, "verificationStatus", gs::store(if entry.output.len > 0 { "verified" } else if has_receipt { "verified" } else if entry.preview.len > 0 { "not-recorded" } else { "source-only" }));
        if entry.project.len > 0 { let files = entry_files(entry); project_manifest(manifest, entry.project, files); }
        manifest.push('}');
        if gs::same(entry.section, gs::store("samples")) { sample_component_index++; }
    }
    manifest.append("],\"links\":["); doc_links::load();
    for link, index in doc_links::links { if index > 0 { manifest.push(','); } manifest.append("{\"file\":"); json::format_string(manifest, gs::view(link.file)); manifest.append(",\"path\":"); json::format_string(manifest, gs::view(link.path)); manifest.push('}'); }
    manifest.append("]}\n");
    if !is_dir("build/site-examples") && !make_dir("build/site-examples") { gs::fail("cannot create example output directory"); }
    write_changed("build/site-examples/examples.gsx", out);
    write_changed("build/site-examples/manifest.json", manifest);
    var source_map: u8[>..] = [];
    source_map.append("// Generated source aliases from checked catalog inputs.\nnamespace example_sources;\nimport std;\nfn map(out:u8[>..]&) {\n");
    // The landing page's generated display names are backed by the checked
    // documentation snippet, not by the generated aggregate wrapper.
    var counter_source: u8[>..] = []; if !read_file("website/snippets/Counter.gsx", counter_source) { gs::fail("missing Counter documentation snippet"); }
    for name in ["Counter", "DocCounterSource"] {
        var line = gs::cat(gs::store(name), gs::store("|/source/example/Counter|generated-\n"));
        format(source_map, "    out.append(", gs::view(gs::quoted(line)), ");\n");
    }
    for entry in example_catalog::entries {
        var authored: u8[>..]       = []; if !read_file(gs::view(entry.source), authored) { gs::fail("missing catalog alias source"); }
        var names:    gs::Text[>..] = [entry.component, gs::cat(entry.component, gs::store("Source"))];
        if entry.project.len > 0 { names.push(gs::cat(entry.component, gs::store("Player"))); }
        if entry.project.len > 0 { let files = entry_files(entry); for file, index in files { names.push(gs::cat(entry.component, gs::store("File"), gs::number(index), gs::store("Source"))); } }
        for name in names { var line = gs::cat(name, gs::store("|/source/example/")); line = gs::cat(line, entry.component); line = gs::cat(line, gs::store("|generated-\n")); format(source_map, "    out.append(", gs::view(gs::quoted(line)), ");\n"); }
    }
    source_map.append("}\n");
    source_map.append("fn canonical_example(path:u8[>..]&) {\n");
    for entry in example_catalog::entries {
        if entry.chapter.len == 0 { continue; }
        for prefix in ["/learn/examples/", "/source/page/learn/examples/"] {
            let old = gs::cat(gs::store(prefix), entry.slug);
            let next = gs::cat(gs::store(prefix), entry.chapter);
            format(source_map, "    if path==", gs::view(gs::quoted(old)), " || path==", gs::view(gs::quoted(gs::cat(old, gs::store("/")))), " { path.clear(); path.append(", gs::view(gs::quoted(next)), "); return; }\n");
        }
    }
    source_map.append("}\n");

    source_map.append("fn source(name:const u8[:], out:u8[>..]&) -> bool {\n");
    for name in ["Counter", "DocCounterSource"] {
        format(source_map, "    if name==", gs::view(gs::quoted(gs::store(name))), " { out.append(", gs::view(gs::quoted(gs::store(counter_source))), "); return true; }\n");
    }
    for entry in example_catalog::entries {
        var authored: u8[>..] = []; if !read_file(gs::view(entry.source), authored) { gs::fail("missing catalog alias source"); }
        format(source_map, "    if name==", gs::view(gs::quoted(entry.component)), " { out.append(", gs::view(gs::quoted(gs::store(authored))), "); return true; }\n");
    }
    source_map.append("    return false;\n}\n");
    source_map.append("fn file(name:const u8[:], index:i64, path:u8[>..]&, out:u8[>..]&) -> bool {\n");
    var counter_files: gs::Text[>..] = [gs::store("website/snippets/Counter.gsx")];
    for file, index in counter_files { var bytes: u8[>..] = []; if !read_file(gs::view(file), bytes) { gs::fail("missing Counter documentation snippet"); } format(source_map, "    if name==\"Counter\" && index==", index, " { path.append(", gs::view(gs::quoted(file)), "); out.append(", gs::view(gs::quoted(gs::store(bytes))), "); return true; }\n"); }
    for entry in example_catalog::entries {
        var files: gs::Text[>..] = []; if entry.project.len > 0 { files = entry_files(entry); } else { files.push(entry.source); }
        for file, index in files { var full: u8[>..] = []; if entry.project.len > 0 { format(full, gs::view(entry.project), "/", gs::view(file)); } else { full.append(gs::view(file)); } var bytes: u8[>..] = []; if !read_file(full, bytes) { gs::fail("missing catalog group source"); } format(source_map, "    if name==", gs::view(gs::quoted(entry.component)), " && index==", index, " { path.append(", gs::view(gs::quoted(gs::store(full))), "); out.append(", gs::view(gs::quoted(gs::store(bytes))), "); return true; }\n"); }
    }
    source_map.append("    return false;\n}\n");
    source_map.append("fn aliases(name:const u8[:], out:u8[>..]&) -> bool {\n");
    source_map.append("    if name==\"Counter\" { out.append(\"Counter\\nDocCounterSource\\n\"); return true; }\n");
    for entry in example_catalog::entries {
        format(source_map, "    if name==", gs::view(gs::quoted(entry.component)), " { out.append(");
        var names:   gs::Text[>..] = [entry.component, gs::cat(entry.component, gs::store("Source"))]; if entry.project.len > 0 { names.push(gs::cat(entry.component, gs::store("Player"))); let files = entry_files(entry); for file, index in files { names.push(gs::cat(entry.component, gs::store("File"), gs::number(index), gs::store("Source"))); } }
        var aliases: u8[>..]       = []; for alias, index in names { if index > 0 { aliases.push('\n'); } aliases.append(gs::view(alias)); } aliases.push('\n'); format(source_map, gs::view(gs::quoted(gs::store(aliases))), "); return true; }\n");
    }
    source_map.append("    return false;\n}\n");
    source_map.append("fn info(name:const u8[:], out:u8[>..]&) -> bool {\n");
    let counter_digest = gs::store(sha256::hex(counter_source));
    for name in ["Counter", "DocCounterSource"] {
        format(source_map, "    if name==", gs::view(gs::quoted(gs::store(name))), " { out.append(\"website/snippets/Counter.gsx|", gs::view(counter_digest), "\"); return true; }\n");
    }
    for entry in example_catalog::entries {
        var authored: u8[>..] = []; if !read_file(gs::view(entry.source), authored) { gs::fail("missing catalog alias source"); }
        let digest = gs::store(sha256::hex(authored));
        format(source_map, "    if name==", gs::view(gs::quoted(entry.component)), " { out.append(", gs::view(gs::quoted(entry.source)), "); out.push('|'); out.append(", gs::view(gs::quoted(digest)), "); return true; }\n");
    }
    source_map.append("    return false;\n}\n");
    if !is_dir("build/site-examples/source-map") && !make_dir("build/site-examples/source-map") { gs::fail("cannot create source alias directory"); }
    write_changed("build/site-examples/source-map/example_sources.goose", source_map);
    var modules: u8[>..] = []; modules.append("{\"version\":1,\"aggregate\":\"build/site-examples/examples.gsx\",\"aggregateSha256\":");
    json::format_string(modules, sha256::hex(out)); modules.append(",\"modules\":["); modules.append(module_index); modules.append("]}\n");
    write_changed("build/site-examples/modules.json", modules);

    print(example_catalog::entries.len, " source-backed website examples generated");
}
