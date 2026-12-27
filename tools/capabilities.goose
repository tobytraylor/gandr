import text from "../packages/runtime/tasks/third_party/goose_text";
// Generate the public capabilities/backlog display from the canonical Markdown backlog.
// Parsing and page generation live in Goose; Python only invokes this tool.
import std;
import os;
import json;
import common from "../packages/compiler";
import catalog from "../website/features";
import roadmap_catalog from "../website/roadmap";
import common.sha256;
namespace g = gs;

struct Entry { id: g::Text, title: g::Text, detail: g::Text, status: g::Text, category: g::Text = g::Text {}, fragment: g::Text = g::Text {}, feature: bool = false }
var entries:       Entry[>..] = [];
var source:        g::Text    = g::Text {};
var deferred:      bool       = false;
var output_dir:    g::Text    = g::Text {};
var item_docs_dir: g::Text    = g::store("docs/roadmap");
struct RoadmapDoc { id: g::Text, title: g::Text, description: g::Text, eyebrow: g::Text, source: g::Text, rendered: g::Text, output: g::Text, url: g::Text }
var roadmap_docs: RoadmapDoc[>..] = [];
struct RoadmapAsset { url: g::Text, path: g::Text, bytes: g::Text, hash: g::Text }
var roadmap_assets: RoadmapAsset[>..] = [];
struct BenchmarkHistoryRow { id: g::Text, description: g::Text, source_href: g::Text, evidence_href: g::Text }
var benchmark_history_rows: BenchmarkHistoryRow[>..] = [];

fn trim_bytes(bytes: const u8[:]) -> g::Text { var a: i64 = 0; var b = bytes.len; while a < b && (bytes[a] == ' ' || bytes[a] == '\t' || bytes[a] == '\r' || bytes[a] == '\n') { a++; } while b > a && (bytes[b - 1] == ' ' || bytes[b - 1] == '\t' || bytes[b - 1] == '\r' || bytes[b - 1] == '\n') { b--; } return g::store(bytes[a..b]); }
fn lower_contains(bytes: const u8[:], needle: const u8[:]) -> bool {
    if needle.len == 0 { return true; } if bytes.len < needle.len { return false; }
    for i in bytes.len - needle.len + 1 { var ok = true; for j in needle.len { let c = bytes[i + j]; let n = needle[j]; if c >= 'A' && c <= 'Z' { if c + 32 != n { ok = false; break; } } else if c != n { ok = false; break; } } if ok { return true; } } return false;
}
fn lines(text: g::Text) -> g::Text[>..] { var out: g::Text[>..] = []; let b = g::view(text); var start: i64 = 0; for c, i in b { if c == '\n' { var e = i; if e > start && b[e - 1] == '\r' { e--; } out.push(g::store(b[start..e])); start = i + 1; } } if start < b.len { out.push(g::store(b[start..])); } return out; }
fn category_for(id: g::Text) -> g::Text {
    for name in ["B180", "B182", "B109", "B155", "B162", "B163", "B164", "B165", "B166", "B167", "B168", "B169", "B170", "B171", "B172", "B174", "B175"] { if g::eq(id, name) { return g::store("Optional extensions"); } }
    for name in ["B293", "B294", "B137", "B138", "B038", "B042", "B043", "B046", "B049"] { if g::eq(id, name) { return g::store("Language and reactivity"); } }
    for name in ["B184", "B181", "B003", "B041", "B048", "B054"] { if g::eq(id, name) { return g::store("Async and runtime"); } }
    for name in ["B157", "B158", "B151", "B152", "B145", "B146", "B139", "B140", "B039", "B055", "B060", "B102", "B122", "B123", "B124", "B125", "B126", "B127", "B128", "B129", "B130", "B131", "B133", "B134", "B135", "B136"] { if g::eq(id, name) { return g::store("Rendering and full stack"); } }
    for name in ["B040", "B061"] { if g::eq(id, name) { return g::store("Server and deployment"); } }
    for name in ["B057", "B058", "B059", "B080"] { if g::eq(id, name) { return g::store("Tooling and editor"); } }
    for name in ["B141", "B062", "B064", "B065", "B067", "B068", "B070", "B071", "B072", "B073", "B074", "B076", "B077", "B078", "B079", "B103"] { if g::eq(id, name) { return g::store("Benchmarks and optimization"); } }
    return g::store("Documentation and project");
}
fn parse(line: g::Text) {
    let b = g::view(line); if b.len < 12 || b[0] != '-' || b[1] != ' ' || b[2] != '[' || b[4] != ']' || b[5] != ' ' || b[6] != '*' || b[7] != '*' || b[8] != 'B' { return; }
    if b[3] != 'x' && b[3] != ' ' { g::fail("burndown entry has an invalid checkbox"); }
    let dash = find(b[8..], " — "); if dash < 1 { g::fail("burndown entry is missing its title delimiter"); } let id_end = 8 + dash; let close = find(b[id_end..], "**"); if close < 2 { g::fail("burndown entry is missing its title terminator"); } let title_end = id_end + close; let id = g::store(b[8..id_end]);
    if id.len != 4 || g::view(id)[0] != 'B' { g::fail(str("burndown entry has malformed B id: ", g::view(id))); }
    for c in g::view(id)[1..] { if !(c >= '0' && c <= '9') { g::fail(str("burndown entry has malformed B id: ", g::view(id))); } }
    for old in entries { if g::same(old.id, id) { g::fail("burndown contains duplicate B id"); } }
    // The delimiter is space + UTF-8 em dash + space (five bytes).
    let title = g::store(b[id_end + 5..title_end]); let rest = trim_bytes(b[title_end + 2..]);
    if title.len == 0 { g::fail("burndown entry has an empty title"); }
    // A detail mentioning partial row edits or cancellation does not change status.
    let partial = lower_contains(g::view(title), "partial");
    let cancelled = lower_contains(g::view(title), "cancelled");
    let active = lower_contains(g::view(title), "in progress") || lower_contains(g::view(title), "in-progress");
    let postponed = deferred || lower_contains(g::view(title), "deferred");
    let status = if cancelled { g::store("cancelled") } else if active { g::store("in-progress") } else if postponed { g::store("deferred") } else if partial { g::store("partial") } else if b[3] == 'x' { g::store("implemented") } else { g::store("queued") };
    let feature = g::eq(status, "implemented");
    entries.push(Entry { id: id, title: title, detail: rest, status: status, category: category_for(id), feature: feature });
}
fn curated(id: g::Text, fallback: g::Text) -> g::Text {
    if g::eq(id, "B157") { return g::store("Explicit server action declarations compile to event-triggered owned tasks. A scalar result assignment and isPending(result) use staged signal publication; rendering and reactive invalidation never trigger the write."); }
    if g::eq(id, "B158") { return g::store("A controlled form sends typed same-origin RPC to a native Goose process-memory backend. Fields stay local until submit; pending disables controls, confirmed completion publishes a revision and transport failure retains the previous result. No auth, database or rollback claim."); }
    if g::eq(id, "B159") { return g::store("One source-backed form, server declaration and native backend appear in the explorer's source tabs. Learn/Reference use the actual compiled component and matching live preview, with bounded-profile evidence."); }
    if g::eq(id, "B151") { return g::store("Controlled single selects and radio groups read typed string change values into signals. Native HTML renders selected/checked state; ordinary signal writes update live DOM properties in the default static profile."); }
    if g::eq(id, "B152") { return g::store("Native submit buttons and Enter dispatch local signal-writing form handlers without navigation. Boolean required uses native constraint validation. Server mutations and general FormData remain separate."); }
    if g::eq(id, "B153") { return g::store("A source-backed preferences form combines text, select, radio and submission in the explorer and Learn player. Displayed source, native/Wasm build and browser checks share the same file."); }

    if g::eq(id, "B148") { return g::store("Complete runnable documentation examples use source-backed Code/Preview tabs, with one lazily started iframe retained across view changes. Fragments, design sketches and native-only examples keep code/output instead."); }
    if g::eq(id, "B149") { return g::store("Copy controls use exact code text for documentation, example players and individual sample source files. Syntax colors and UI text are excluded, with explicit success/failure feedback."); }
    if g::eq(id, "B145") { return g::store("Up to eight static Errored scopes handle failures at the nearest owner, with independent safe records, cancellation and generation-checked retry. Parent input changes preserve independent child failures; parent reset retries failed or unfinished descendants."); }
    if g::eq(id, "B146") { return g::store("Nested errors compose with Loading/Reveal visibility and retained recovery. Ancestor failure revokes hidden reset authority; completed success/error images resume without refetch. Fallback-thrown escalation and dynamic error membership remain open."); }
    if g::eq(id, "B147") { return g::store("The source-backed nested recovery example exposes inner, outer and sibling failure/retry. Learn/Reference, live preview and checked native/Wasm/browser receipts share the actual source; broader documentation coverage remains open."); }
    if g::eq(id, "B137") { return g::store("Owned UTF-8 text signals support staged writes, derived values, live read-only props and validated native/Wasm resumption. Each value is bounded to 256 bytes; invalid values reject without truncation."); }
    if g::eq(id, "B138") { return g::store("Text/search inputs and textarea use value properties and typed onInput events. Checked UTF-8, selection preservation, equal-write suppression, IME composition and lifetime guards share the existing reactive model."); }
    if g::eq(id, "B139") { return g::store("Async functions and server calls own bounded string arguments across suspension. Generated v5 RPC validates byte-counted UTF-8 and a 384-byte request bound; scalar-only profiles keep v4. Auth and general rich parameters remain open."); }
    if g::eq(id, "B140") { return g::store("The complete dashboard includes an editable server-backed metric lookup with cancellation and stale-result rejection. Actual source tabs, download, native host and checked browser receipts match the application."); }
    if g::eq(id, "B003") { return g::store("Typed tasks start independent I/O together and support owned results, joins, cancellation and deadlines across native and Wasm."); }
    if g::eq(id, "B046") { return g::store("One signal declaration form covers writable state and read-only derivations, with bare reads and explicit untracked seeds."); }
    if g::eq(id, "B049") { return g::store("Scalar writes stage until a microtask commit, then dependent values, DOM bindings and effects publish together."); }
    if g::eq(id, "B054") { return g::store("Owned output producers support nested streams, deferred HTML placeholders, bounded buffers and fair I/O admission in the runtime prototype."); }
    if g::eq(id, "B048") { return g::store("The Goose event-stream library includes intervals, debounce, per-event delay, sampling, latest-value joins, bounded zip and cancellation."); }
    if g::eq(id, "B059") { return g::store("A Goose-written GSX formatter supports files, stdin, check mode and VS Code Format Document while preserving rendered text."); }
    if g::eq(id, "B058") { return g::store("The private VS Code extension highlights Goose, GSX and Markdown code fences using TextMate grammars."); }
    if g::eq(id, "B057") { return g::store("Source views and embedded code receive build-time Goose/GSX syntax colors with exact text preservation."); }
    if g::eq(id, "B080") { return g::store("A Goose-written WebIDL binding generator produces typed browser calls, checked results and scope-owned host handles for its selected API slice."); }
    if g::eq(id, "B060") { return g::store("Static Title and Meta declarations in GSX populate the native document head, with escaping and deterministic overrides."); }
    if g::eq(id, "B133") { return g::store("Loading composes with native server calls and generated browser RPC. Independent reads start together; completed SSR resumes without refetch and refresh retains coherent data and local state."); }
    if g::eq(id, "B134") { return g::store("Backend/RPC failures select safe typed Errored output. Scoped retry preserves the fallback, failed retries renew authority, and source repair retains sibling DOM. Cancellation stays a lifetime event."); }
    if g::eq(id, "B135") { return g::store("Server-function calls stay eager while sequential, together or natural Reveal controls first visibility. Handled errors follow the same slot readiness and retry retention rules as local async work."); }
    if g::eq(id, "B136") { return g::store("A complete operations dashboard includes native SSR, browser Wasm/RPC, standalone Goose host, source tabs, ordinary CSS and exact source download. Checked receipts bind actual builds and tests; its deterministic HTTP data is not a database or authenticated production service."); }
    if g::eq(id, "B129") { return g::store("Loading accepts direct Loading or Reveal children without helper components. Nearest readiness, eager work and retained refresh use the same generated owner machinery."); }
    if g::eq(id, "B130") { return g::store("A handled Errored fallback lets enclosing Loading reveal while unrelated data still gates readiness. Hidden retry buttons reject events; recovery retains sibling state and DOM."); }
    if g::eq(id, "B131") { return g::store("Handled error output follows sequential, together and natural Reveal ordering. One error scope can guard a slot or a whole group; retry retains output and completed error images resume without refetch."); }
    if g::eq(id, "B132") { return g::store("Three boundary examples carry checked canonical-source, native/Wasm artifact and Chromium/Firefox test receipts. Missing, stale or failed required evidence cannot publish verified status; broader documentation coverage remains open."); }
    if g::eq(id, "B128") { return g::store("Nested Reveal groups act as one outer slot while work stays eager. Together uses first-content readiness; sequential waits for full inner completion before advancing. Local order, collapsed fallbacks and scoped resets compose."); }
    if g::eq(id, "B127") { return g::store("Three four-item groups compare identical delays under together, sequential and natural Reveal. Each Reset renews only its own keyed lifetime, cancels old work and preserves sibling DOM; Reset all starts twelve requests."); }
    if g::eq(id, "B126") { return g::store("Reveal starts sibling work eagerly and coordinates first visibility with sequential, together or natural order. Collapsed tails, retained refresh and conditional remount reset work in the bounded profile."); }
    if g::eq(id, "B125") { return g::store("Typed Errored fallbacks and scoped retries preserve sibling progress and local state. Completed error images resume without refetch; general recovery remains pending; B145–B146 add multiple static error scopes."); }
    if g::eq(id, "B124") { return g::store("Generated async jobs retain owned safe failure records and generation-checked reset authority. Native/Wasm recovery works as internal lifecycle machinery; B125 adds the bounded Errored UI."); }
    if g::eq(id, "B123") { return g::store("Nested async work starts eagerly; outer content can reveal with an inner fallback. Hidden inner results wait safely, while shared refresh remains coherent."); }
    if g::eq(id, "B122") { return g::store("A nonnested Loading boundary shows a static fallback for a new async child, then keeps ready content during coherent refresh. Removing and remounting the child resets first readiness."); }
    if g::eq(id, "B005") { return g::store("Nested nearest-boundary Loading readiness and retained refresh work in a bounded profile. B125 adds bounded Errored recovery; B128 adds direct nested Reveal groups; B129–B131 add direct built-in and single-error composition. Richer fallbacks, external async props, Loading on/reset, fallback-thrown escalation and streaming remain open; B145–B146 add nested static errors."); }
    if g::eq(id, "B040") { return g::store("The native libuv reactor prototype overlaps socket I/O and timers with bounded work admission, deadlines, cancellation and shutdown."); }
    if g::eq(id, "B038") { return g::store("Local native and browser Wasm experiments establish Goose compilation and overlapping I/O feasibility."); }
    if g::eq(id, "B039") { return g::store("A bounded binary state image transfers between native Goose and browser Wasm with validation before activation."); }
    if g::eq(id, "B042") { return g::store("Initial GSX components demonstrate signals, derived values and live read-only props using real Solid-inspired examples."); }
    if g::eq(id, "B043") { return g::store("Gandr's compiler is written in Goose and emits Goose models for native and browser targets."); }

    if g::eq(id, "B001") { return g::store("Selected documentation and website examples have checked source, output and target-specific test receipts. Publication rejects stale artifacts and failed required tests; broader coverage remains open."); }
    if g::eq(id, "B004") { return g::store("Async functions and static child lifetimes compile to native and Wasm, with independent updates, coherent shared changes, cancellation and stale-result guards. Dynamic children, nested values, collections and general async UI boundaries remain open."); }
    if g::eq(id, "B009") { return g::store("Scalar records, bounded collections and owned async strings/flat records are supported in bounded profiles. General rich values, nested collections and a unified store model remain open."); }
    if g::eq(id, "B010") { return g::store("Keyed bounded records retain row identity, local state and DOM across reorder and changed-item updates. Nested lists, dynamic mounting and general keyed stores remain open."); }
    if g::eq(id, "B011") { return g::store("Live read-only integer/bool props, static typed owner callbacks and forwarding, named keyed child blocks and static Markdown slots work. Keyed/async callbacks, general children, inherited context and refs remain open."); }
    if g::eq(id, "B045") { return g::store("Four content-verified starter build stages reuse unchanged GSX, Wasm, native-host and asset outputs. CSS-only edits rebuild assets; general import-precise dependency discovery remains open."); }
    if g::eq(id, "B082") { return g::store("Goose-owned new/check/build/dev commands create an external native-SSR and browser-Wasm starter, with real browser resumption checks. Installation, watching, broader profiles and deployment remain open."); }
    if g::eq(id, "B002") { return g::store("Staged writes and Goose trailing flush blocks publish coherent scalar state, with nested drains and DOM-before-effect ordering. General async boundaries and return-valued callbacks remain open."); }
    if g::eq(id, "B012") { return g::store("Static checkboxes use typed boolean change payloads and checked property bindings in the default profile. B138 adds text/search inputs and textarea; general forms and keyed/async checkbox events remain open."); }
    if g::eq(id, "B051") { return g::store("Async call cycles report deterministic function paths and source locations. Runtime wait-graph cycles and general scheduling safety remain open."); }
    if g::eq(id, "B013") { return g::store("Owner-controlled flat-record draft edits stage through the default resumable backend. A separate client-only profile supplies bounded collection drafts. General stores, nested data, field-level tracking and recovery remain open."); }
    if g::eq(id, "B016") { return g::store("Generated server functions accept zero to four integer/boolean/bounded-string arguments and return scalars, bounded strings or flat records with strict codecs. Nested/collection arguments, auth, database context, mutations, streams and production transport remain open."); }
    if g::eq(id, "B017") { return g::store("Discovered GSX routes, named indexes, static Markdown layouts and page-level Wasm builds drive the site. Dynamic parameters, client navigation and full route data APIs remain open."); }
    if g::eq(id, "B018") { return g::store("Page-level Wasm artifacts are generated and cached per route. Island-level splitting and shared Wasm modules remain deferred investigations."); }
    if g::eq(id, "B098") { return g::store("Static Markdown pages can use matching GSX layouts, required frontmatter and source-backed examples. General content catalogs, async children and SSG remain open."); }
    if g::eq(id, "B047") { return g::store("An owned Goose event-stream library supplies interval, debounce, sampling, latest-value joins and bounded zip across native/Wasm, with browser clocks. General Stream<T> and GSX stream lowering remain open."); }
    if g::eq(id, "B088") { return g::store("Learn/Reference navigation, grouped documentation pages and a native-generated on-page outline work on the site. Broader topic coverage and the proposed landing redesign remain open."); }
    if g::eq(id, "B090") { return g::store("Gandr is the selected project name and the supplied starter logo is integrated into the website. A final visual identity and companion mascot remain open."); }
    if g::eq(id, "B091") { return g::store("Three ordinary Goose introduction programs are compiled and run with verified output in the site. A broader Gandr by Example language progression remains open."); }
    if g::eq(id, "B096") { return g::store("Route-specific Source views show exact authored GSX, Markdown and static template snapshots. Clickable component definitions and transitive shared-module navigation remain open."); }
    return fallback;
}
// Emit a GSX expression literal; the compiler/renderer performs text escaping.
fn esc(out: u8[>..]&, text: g::Text) { out.push('{'); json::format_string(out, g::view(text)); out.push('}'); }
fn short(text: g::Text) -> g::Text {
    let bytes = g::view(text); let stop = find(bytes, ". ");
    if stop > 0 && stop < 220 { return g::store(bytes[..stop + 1]); }
    if bytes.len <= 220 { return text; }
    var cut: i64 = 220;
    while cut > 0 && (bytes[cut] & 0xc0) == 0x80 { cut--; }
    var word = cut; while word > 0 && bytes[word] != ' ' { word--; }
    if word > 0 { cut = word; }
    return g::cat(g::store(bytes[..cut]), g::store("…"));
}
fn example(id: g::Text) -> g::Text {
    for name in ["B157", "B158", "B159"] { if g::eq(id, name) { return g::store("/examples/server-actions"); } }
    for name in ["B151", "B152", "B153"] { if g::eq(id, name) { return g::store("/examples/forms"); } }

    if g::eq(id, "B148") || g::eq(id, "B149") { return g::store("/learn/concepts/reactivity"); }
    for name in ["B145", "B146", "B147"] { if g::eq(id, name) { return g::store("/examples/nested-errored"); } }
    if g::eq(id, "B137") { return g::store("/examples/owned-text"); }
    if g::eq(id, "B138") { return g::store("/examples/text-inputs"); }
    if g::eq(id, "B139") { return g::store("/reference/text"); }
    if g::eq(id, "B140") { return g::store("/samples/dashboard"); }
    if g::eq(id, "B128") { return g::store("/examples/nested-reveal"); }
    if g::eq(id, "B133") { return g::store("/examples/server-loading"); }
    if g::eq(id, "B134") { return g::store("/examples/server-errored"); }
    if g::eq(id, "B135") { return g::store("/examples/server-reveal"); }
    if g::eq(id, "B136") { return g::store("/samples/dashboard"); }
    if g::eq(id, "B129") { return g::store("/examples/boundary-children"); }
    if g::eq(id, "B130") { return g::store("/examples/loading-errored"); }
    if g::eq(id, "B131") { return g::store("/examples/reveal-errored"); }
    if g::eq(id, "B132") { return g::store("/learn/concepts/boundary-composition"); }
    if g::eq(id, "B127") { return g::store("/examples/reveal"); }
    if g::eq(id, "B126") { return g::store("/examples/reveal"); }
    if g::eq(id, "B125") { return g::store("/examples/errored"); }
    if g::eq(id, "B124") { return g::store("/examples/failure-runtime"); }
    if g::eq(id, "B123") { return g::store("/examples/nested-loading"); }
    if g::eq(id, "B005") || g::eq(id, "B122") { return g::store("/examples/loading"); }
    if g::eq(id, "B004") { return g::store("/examples/async-signals"); }
    if g::eq(id, "B009") { return g::store("/examples/async-records"); }
    if g::eq(id, "B010") { return g::store("/examples/keyed"); }
    if g::eq(id, "B011") { return g::store("/examples/props"); }
    if g::eq(id, "B013") { return g::store("/examples/stores"); }
    if g::eq(id, "B016") { return g::store("/examples/server-functions"); }
    if g::eq(id, "B017") || g::eq(id, "B018") || g::eq(id, "B098") { return g::store("/learn/routing"); }
    if g::eq(id, "B001") || g::eq(id, "B091") { return g::store("/examples/goose-basics"); }
    if g::eq(id, "B046") || g::eq(id, "B049") { return g::store("/examples"); }
    if g::eq(id, "B003") { return g::store("/examples/tasks"); }
    if g::eq(id, "B047") || g::eq(id, "B048") { return g::store("/examples/streams"); }
    if g::eq(id, "B054") { return g::store("/examples/output"); }
    if g::eq(id, "B059") { return g::store("/examples/formatting"); }
    if g::eq(id, "B080") { return g::store("/examples/bindings"); }
    return g::Text {};
}
fn frontmatter_value(ls: g::Text[>..], key: const u8[:], end: i64) -> g::Text {
    for line, i in ls { if i >= end { break; } let b = g::view(line); if b.len > key.len + 1 && b[..key.len] == key && b[key.len] == ':' { return trim_bytes(b[key.len + 1..]); } }
    return g::Text {};
}
fn roadmap_doc(id: g::Text) -> RoadmapDoc {
    let path = g::cat(item_docs_dir, g::cat(g::store("/"), g::cat(id, g::store(".md"))));
    var raw: u8[>..] = []; if !read_file(g::view(path), raw) { g::fail(str("missing roadmap item document: ", g::view(path))); }
    let source = g::store(raw); let ls = lines(source); if ls.len < 5 || g::view(ls[0]) != "---" { g::fail(str("roadmap item document needs frontmatter: ", g::view(path))); }
    var end: i64 = -1; for line, i in ls { if i > 0 && g::view(line) == "---" { end = i; break; } }
    if end < 0 { g::fail(str("roadmap item document has unterminated frontmatter: ", g::view(path))); }
    let title = frontmatter_value(ls[1..], "title", end); let description = frontmatter_value(ls[1..], "description", end); let eyebrow = frontmatter_value(ls[1..], "eyebrow", end);
    if title.len == 0 || description.len == 0 || eyebrow.len == 0 { g::fail(str("roadmap item document needs title, description and eyebrow: ", g::view(path))); }
    var body_nonempty = false; var body_h1 = false; for line, i in ls { if i <= end { continue; } let b = g::view(line); if trim_bytes(b).len > 0 { body_nonempty = true; } let wanted = g::cat(g::store("# "), id); if starts_with(b, g::view(wanted)) { body_h1 = true; } }
    if !body_nonempty || !body_h1 { g::fail(str("roadmap item document needs a nonempty body with an H1 beginning with ", g::view(id), ": ", g::view(path))); }
    if description.len > 220 { g::fail(str("roadmap item description exceeds 220 bytes: ", g::view(path))); }
    return RoadmapDoc { id: id, title: title, description: description, eyebrow: eyebrow, source: source, rendered: g::Text {}, output: g::Text {}, url: g::cat(g::store("/roadmap/"), id) };
}
fn collect_roadmap_asset(name: const u8[:]) {
    if name.len == 0 || name[0] == '/' || find(name, "..") >= 0 || !ends_with(name, ".md") { g::fail("roadmap relative link escapes the allowlisted Markdown tree"); }
    for asset in roadmap_assets { if g::view(asset.path) == name { return; } }
    let path = g::cat(g::store("docs/design/"), g::store(name)); var raw: u8[>..] = [];
    if !read_file(g::view(path), raw) { g::fail(str("roadmap link target is missing: ", g::view(path))); }
    let bytes = g::store(raw); roadmap_assets.push(RoadmapAsset { url: g::cat(g::store("/roadmap/design/"), g::store(name)), path: g::store(name), bytes: bytes, hash: g::store(sha256::hex(raw)) });
}
fn collect_history_asset(href: g::Text) {
    let b = g::view(href); let prefix = "/roadmap/design/";
    if !starts_with(b, prefix) { return; }
    let target = b[prefix.len..]; let fragment = find(target, "#");
    collect_roadmap_asset(if fragment >= 0 { target[..fragment] } else { target });
}
fn roadmap_link_target(target: const u8[:]) -> g::Text {
    let fragment = find(target, "#");
    let base = if fragment >= 0 { target[..fragment] } else { target };
    let anchor = if fragment >= 0 { target[fragment..] } else { "" };
    if base == "../design/burndown.md" { return g::store("/roadmap"); }
    if starts_with(base, "../design/") {
        let name = base[10..];
        collect_roadmap_asset(name);
        return g::cat(g::cat(g::store("/roadmap/design/"), g::store(name)), g::store(anchor));
    }
    var destination = g::Text {};
    var source = g::Text {};
    if starts_with(base, "../reference/") && ends_with(base, ".md") {
        let name = base[13..base.len - 3];
        destination = g::cat(g::store("/reference/"), g::store(name));
        source = g::cat(g::store("docs/reference/"), g::store(base[13..]));
    } else if starts_with(base, "../learn/") && ends_with(base, ".md") {
        destination = g::cat(g::store("/learn/"), g::store(base[9..base.len - 3]));
        source = g::cat(g::store("docs/learn/"), g::store(base[9..]));
    } else if starts_with(base, "../extensions/") && ends_with(base, "/index.md") {
        destination = g::cat(g::store("/extensions/"), g::store(base[14..base.len - 9]));
        source = g::cat(g::store("docs/extensions/"), g::store(base[14..]));
    } else if starts_with(base, "../contributing/") && ends_with(base, ".md") {
        destination = g::cat(g::store("/learn/contributing/"), g::store(base[16..base.len - 3]));
        source = g::cat(g::store("docs/contributing/"), g::store(base[16..]));
    } else {
        if starts_with(base, "../") || starts_with(base, "./") || ends_with(base, ".md") {
            g::fail("roadmap relative link escapes the allowlisted Markdown tree");
        }
        return g::store(target);
    }
    if find(base[3..], "..") >= 0 || !file_exists(g::view(source)) {
        g::fail("roadmap relative link escapes or is missing from its Markdown tree");
    }
    return g::cat(destination, g::store(anchor));
}
fn rewrite_roadmap_line(input: const u8[:]) -> u8[>..] {
    var out:          u8[>..] = [];
    var at:           i64     = 0;
    var inline_ticks: i64     = 0;
    while at < input.len {
        if input[at] == '\\' && at + 1 < input.len {
            out.append(input[at..at + 2]); at += 2; continue;
        }
        if input[at] == '`' {
            var end = at;
            while end < input.len && input[end] == '`' { end++; }
            let count = end - at;
            if inline_ticks == 0 { inline_ticks = count; }
            else if inline_ticks == count { inline_ticks = 0; }
            out.append(input[at..end]); at = end; continue;
        }
        if inline_ticks == 0 && input[at] == ']' && at + 1 < input.len && input[at + 1] == '(' {
            let start = at + 2;
            let relative_end = find(input[start..], ")");
            if relative_end < 0 { g::fail("roadmap Markdown link has no closing parenthesis"); }
            let end = start + relative_end;
            let mapped = roadmap_link_target(input[start..end]);
            out.append("]("); out.append(g::view(mapped)); out.push(')');
            at = end + 1; continue;
        }
        out.push(input[at]); at++;
    }
    return out;
}
fn rewrite_roadmap_body(input: const u8[:]) -> u8[>..] {
    var out:          u8[>..] = [];
    var at:           i64     = 0;
    var fence_byte:   u8      = 0;
    var fence_length: i64     = 0;
    while at < input.len {
        var relative_end = find(input[at..], "\n");
        if relative_end < 0 { relative_end = input.len - at; } else { relative_end++; }
        let line = input[at..at + relative_end];
        var probe: i64 = 0;
        while probe < line.len && line[probe] == ' ' { probe++; }
        var marker_length: i64 = 0;
        var marker_byte:   u8  = 0;
        if probe <= 3 && probe < line.len && (line[probe] == '`' || line[probe] == '~') {
            marker_byte = line[probe];
            var end = probe;
            while end < line.len && line[end] == marker_byte { end++; }
            marker_length = end - probe;
        }
        if fence_length == 0 && marker_length >= 3 {
            fence_byte = marker_byte; fence_length = marker_length; out.append(line);
        } else if fence_length > 0 {
            out.append(line);
            if marker_byte == fence_byte && marker_length >= fence_length && trim_bytes(line[probe + marker_length..]).len == 0 {
                fence_byte = 0; fence_length = 0;
            }
        } else { out.append(rewrite_roadmap_line(line)); }
        at += relative_end;
    }
    if fence_length > 0 { g::fail("roadmap item document has an unterminated code fence"); }
    return out;
}
fn roadmap_phase_title(phase: g::Text) -> g::Text {
    if g::eq(phase, "core") { return g::store("0.1 Core Language"); }
    if g::eq(phase, "framework") { return g::store("0.2 Framework and Developer Workflow"); }
    if g::eq(phase, "extensions") { return g::store("0.3 Batteries Included / Extensions"); }
    if g::eq(phase, "performance") { return g::store("0.4 Benchmarks and Optimization"); }
    if g::eq(phase, "one") { return g::store("1.0 Stabilizing"); }
    return phase;
}
fn generate_roadmap_pages() {
    roadmap_docs.clear(); let page_dir = g::cat(output_dir, g::store("/roadmap-pages"));
    if !is_dir(g::view(page_dir)) && !make_dir(g::view(page_dir)) { g::fail("cannot create roadmap item output directory"); }
    var page_index: i64 = 0; for entry in entries { if !pending(entry) { continue; } var doc = roadmap_doc(entry.id); var phase = g::store("unscheduled"); var category = g::store("Uncategorized"); var status = entry.status; for row in roadmap_rows { if g::same(row.id, entry.id) { phase = row.phase; category = row.category; status = row.status; break; } } var out: u8[>..] = []; let ls = lines(doc.source); var end: i64 = -1; for line, i in ls { if i > 0 && g::view(line) == "---" { end = i; break; } } out.append("---\n"); format(out, "title: ", g::view(doc.title), "\ndescription: ", g::view(doc.description), "\neyebrow: ", g::view(doc.eyebrow), "\nstatus: "); json::format_string(out, g::view(status)); out.append("\nmilestone: "); json::format_string(out, g::view(roadmap_phase_title(phase))); out.append("\ncategory: "); json::format_string(out, g::view(category)); format(out, "\nindex: ", page_index, "\n---\n\n"); var body: u8[>..] = []; for i in end + 1..ls.len { body.append(g::view(ls[i])); body.push('\n'); } out.append(rewrite_roadmap_body(body)); doc.rendered = g::store(out); doc.output = g::store(sha256::hex(out)); roadmap_docs.push(doc); page_index++; }
    for doc in roadmap_docs { let target = g::cat(page_dir, g::cat(g::store("/"), g::cat(doc.id, g::store(".md")))); write(g::view(target), g::view(doc.rendered)); }
    var previous: u8[>..] = []; if read_file(g::view(g::cat(page_dir, g::store("/.manifest.json"))), previous) { var nodes: json::Node[>..] = []; var decoded: u8[>..] = []; let old, err = json::parse(previous, nodes, decoded); if old { let old_files = json::member(old, "files"); if old_files { var item = old_files.first; while item { let name, ok = json::as_string(item); var safe = ok && name.len == 7 && name[0] == 'B' && name[4] == '.' && name[5] == 'm' && name[6] == 'd'; if safe { for i in 1..4 { if name[i] < '0' || name[i] > '9' { safe = false; } } } var keep = false; if safe { for doc in roadmap_docs { let current = g::cat(doc.id, g::store(".md")); if g::view(current) == name { keep = true; break; } } } if safe && !keep { let stale = g::cat(page_dir, g::cat(g::store("/"), g::store(name))); if file_exists(g::view(stale)) { assert(delete_file(g::view(stale))); } } item .= item.next; } } } }
    var manifest: u8[>..] = []; manifest.append("{\"version\":1,\"items\":["); for doc, i in roadmap_docs { if i > 0 { manifest.push(','); } manifest.append("{\"id\":"); json::format_string(manifest, g::view(doc.id)); manifest.append(",\"url\":"); json::format_string(manifest, g::view(doc.url)); manifest.append(",\"outputSha256\":"); json::format_string(manifest, g::view(doc.output)); manifest.append("}"); } manifest.append("],\"files\":["); for doc, i in roadmap_docs { if i > 0 { manifest.push(','); } json::format_string(manifest, g::view(g::cat(doc.id, g::store(".md")))); } manifest.append("]}\n"); write(g::view(g::cat(page_dir, g::store("/.manifest.json"))), manifest);
}
fn card(out: u8[>..]&, e: Entry, feature: bool = false) {
    let detail = if feature { curated(e.id, e.detail) } else { e.detail };
    format(out, "<article class=\"capability-card capability-", g::view(e.status), "\" id=\"", g::view(e.id), "\"><div class=\"capability-heading\"><span class=\"capability-id\"><a href=\"/roadmap/", g::view(e.id), "\">", g::view(e.id), "</a></span><span class=\"capability-status\">", g::view(e.status), "</span></div><h3>");
    esc(out, e.title); out.append("</h3><p class=\"capability-summary\">"); esc(out, short(detail)); out.append("</p>");
    if feature { format(out, "<details data-fragment-url=\"/_content/features/", g::view(e.fragment), ".html\"><summary>Implementation details</summary><div data-fragment-target=\"\"></div><p class=\"capability-detail\"><a href=\"/_content/features/", g::view(e.fragment), ".html\">Open the full implementation details →</a></p></details>"); } else { out.append("<details><summary>Implementation details</summary><p class=\"capability-detail\">"); esc(out, e.detail); out.append("</p></details>"); }
    let link = example(e.id);
    if feature && link.len > 0 { format(out, "<a class=\"text-link\" href=\"", g::view(link), "\">See the example →</a>"); }
    out.append("</article>\n");
}
struct RoadmapRow { id: g::Text, phase: g::Text, category: g::Text, description: g::Text, status: g::Text, show_in_benchmarks: bool = false }
var roadmap_rows: RoadmapRow[>..] = [];
fn pending(e: Entry) -> bool { return !e.feature && !g::eq(e.status, "cancelled"); }
fn roadmap_category(out: u8[>..]&, phase: const u8[:], category: g::Text, benchmarks_only: bool = false) {
    out.append("<section class=\"roadmap-category\" data-roadmap-category=\""); out.append(g::view(g::html_escape(category, true))); out.append("\"><h3>");
    esc(out, category); out.append("</h3><ul class=\"roadmap-items\">\n");
    for row in roadmap_rows {
        if !g::eq(row.phase, phase) || !g::same(row.category, category) || (benchmarks_only && !row.show_in_benchmarks) { continue; }
        format(out, "<li id=\"", g::view(row.id), "\" data-status=\"", g::view(row.status), "\"><a class=\"roadmap-id\" href=\"/roadmap/", g::view(row.id), "\">", g::view(row.id), "</a><span>");
        esc(out, row.description); out.append("</span></li>\n");
    }
    out.append("</ul></section>\n");
}
fn roadmap_section(out: u8[>..]&, phase: const u8[:], title: const u8[:]) {
    var count: i64 = 0; var categories: g::Text[>..] = [];
    for row in roadmap_rows {
        if !g::eq(row.phase, phase) { continue; } count++;
        var seen = false; for category in categories { if g::same(category, row.category) { seen = true; break; } }
        if !seen { categories.push(row.category); }
    }
    if count == 0 { return; }
    format(out, "<section class=\"roadmap-phase\" id=\"", phase, "\" data-roadmap-phase=\"", phase, "\"><h2>");
    esc(out, g::store(title)); format(out, " <span class=\"roadmap-count\">", count, "</span></h2>\n");
    if phase == "proposals" { out.append("<p>Designs to discuss or evaluate; not release commitments.</p>\n"); }
    for category in categories { roadmap_category(out, phase, category); }
    out.append("</section>\n");
}
fn roadmap_display() -> u8[>..] {
    roadmap_rows.clear(); benchmark_history_rows.clear(); website_roadmap::load();
    for item, i in website_roadmap::items {
        for j in i { if g::same(website_roadmap::items[j].id, item.id) { g::fail("duplicate curated roadmap ID"); } }
        for entry in entries {
            if item.show_in_benchmark_history && g::same(entry.id, item.id) && g::eq(entry.status, "implemented") {
                collect_history_asset(item.source_href); collect_history_asset(item.evidence_href);
                benchmark_history_rows.push(BenchmarkHistoryRow { id: entry.id, description: item.history_description, source_href: item.source_href, evidence_href: item.evidence_href });
            }
            if g::same(entry.id, item.id) && pending(entry) { roadmap_rows.push(RoadmapRow { id: entry.id, phase: item.phase, category: item.category, description: item.description, status: entry.status, show_in_benchmarks: item.show_in_benchmarks }); }
        }
    }
    // New pending work remains visible until its milestone is discussed.
    for entry in entries {
        if !pending(entry) { continue; } var mapped = false; for row in roadmap_rows { if g::same(row.id, entry.id) { mapped = true; break; } }
        if !mapped { roadmap_rows.push(RoadmapRow { id: entry.id, phase: g::store("unscheduled"), category: g::store("Uncategorized"), description: short(entry.title), status: entry.status }); }
    }
    var out: u8[>..] = []; out.append("// Generated from docs/design/burndown.md; do not edit.\nfn ReleaseRoadmap() { return (<div class=\"roadmap-phases\">\n");
    roadmap_section(out, "core", "0.1 Core Language");
    roadmap_section(out, "framework", "0.2 Framework and Developer Workflow");
    roadmap_section(out, "extensions", "0.3 Batteries Included / Extensions");
    roadmap_section(out, "performance", "0.4 Benchmarks and Optimization");
    roadmap_section(out, "one", "1.0 Stabilizing");
    roadmap_section(out, "proposals", "Proposals");
    roadmap_section(out, "later", "Later / research");
    roadmap_section(out, "unscheduled", "Not yet scheduled");
    out.append("</div>); }\n");
    out.append("fn BenchmarkPlannedWork() { return (<div class=\"benchmark-planned-work\">\n");
    for phase in ["core", "framework", "extensions", "performance", "one", "proposals", "later"] {
        var categories: g::Text[>..] = [];
        for row in roadmap_rows {
            if !g::eq(row.phase, phase) || !row.show_in_benchmarks { continue; }
            var seen = false;
            for category in categories { if g::same(category, row.category) { seen = true; break; } }
            if !seen { categories.push(row.category); }
        }
        if categories.len == 0 { continue; }
        format(out, "<div data-roadmap-phase=\"", phase, "\"><p class=\"eyebrow\">");
        esc(out, roadmap_phase_title(g::store(phase))); out.append("</p>\n");
        for category in categories { roadmap_category(out, phase, category, true); }
        out.append("</div>\n");
    }
    out.append("</div>); }\n");
    out.append("fn CompletedBenchmarkHistory() { return (<div class=\"benchmark-history\"><ul class=\"optimization-list\">\n");
    for row in benchmark_history_rows {
        out.append("<li><strong>"); out.append(g::view(row.id)); out.append(".</strong> ");
        out.append(g::view(g::html_escape(row.description, false)));
        out.append(" <a href=\""); out.append(g::view(g::html_escape(row.source_href, true))); out.append("\">Design background</a> · <a href=\"");
        out.append(g::view(g::html_escape(row.evidence_href, true))); out.append("\">Evidence and limits</a>.</li>\n");
    }
    out.append("</ul></div>); }\n"); return out;
}

fn write(path: const u8[:], bytes: const u8[:]) { var old: u8[>..] = []; if read_file(path, old) && old == bytes { return; } if !write_file_atomic(path, bytes) { g::fail("cannot write capability display"); } }
fn main() {
    let argv = args();
    var input = g::store("docs/design/burndown.md");
    output_dir = g::store("build/site-capabilities");
    var ai: i64 = 1;
    while ai < argv.len {
        if argv[ai] == "--input" { ai++; if ai >= argv.len { g::fail("--input requires a path"); } input = g::store(argv[ai]); }
        else if argv[ai] == "--out" { ai++; if ai >= argv.len { g::fail("--out requires a directory"); } output_dir = g::store(argv[ai]); }
        else if argv[ai] == "--item-docs" { ai++; if ai >= argv.len { g::fail("--item-docs requires a directory"); } item_docs_dir = g::store(argv[ai]); }
        else { g::fail("usage: gscapabilities [--input FILE] [--out DIRECTORY] [--item-docs DIRECTORY]"); }
        ai++;
    }
    var raw: u8[>..] = [];
    if !read_file(g::view(input), raw) { g::fail("cannot read canonical burndown"); }
    source = g::store(raw);
    for line in lines(source) {
        let b = g::view(line);
        if starts_with(b, "## ") { deferred = lower_contains(b, "explicitly deferred ideas"); }
        parse(line);
    }
    if entries.len == 0 { g::fail("burndown produced no entries"); }
    if !is_dir(g::view(output_dir)) && !make_dir(g::view(output_dir)) { g::fail("cannot create capability output directory"); }
    let fragment_dir = g::cat(output_dir, g::store("/fragments"));
    if !is_dir(g::view(fragment_dir)) && !make_dir(g::view(fragment_dir)) { g::fail("cannot create capability fragment directory"); }
    roadmap_display();
    generate_roadmap_pages();
    var total: i64 = 0;
    for e, i in entries {
        if !e.feature { continue; }
        var fragment: u8[>..] = [];
        fragment.append("<section class=\"feature-detail\"><p class=\"eyebrow\">");
        fragment.append(g::view(g::html_escape(e.id, false)));
        fragment.append("</p><h2>"); fragment.append(g::view(g::html_escape(e.title, false)));
        fragment.append("</h2><p>"); fragment.append(g::view(g::html_escape(e.detail, false)));
        format(fragment, "</p><p><a href=\"/roadmap/", g::view(e.id), "\">Back to the roadmap entry →</a></p></section>\n");
        total += fragment.len;
        if fragment.len > 65536 || total > 4194304 { g::fail("feature details exceed the generated asset budget"); }
        entries[i].fragment = g::store(sha256::hex(fragment));
        let path = g::cat(fragment_dir, g::store("/"), entries[i].fragment, g::store(".html"));
        write(g::view(path), fragment);
    }
    let categories = [g::store("Language and reactivity"), g::store("Async and runtime"), g::store("Rendering and full stack"), g::store("Server and deployment"), g::store("Tooling and editor"), g::store("Benchmarks and optimization"), g::store("Optional extensions"), g::store("Documentation and project")];
    var order:    i64[>..] = [];
    var features: u8[>..]  = [];
    features.append("// Generated from docs/design/burndown.md; do not edit.\nfn FeatureCatalog() { return (<div class=\"capability-grid\">\n");
    for group in categories {
        var heading = false;
        for e, i in entries {
            if !e.feature || !g::same(e.category, group) { continue; }
            if !heading { features.append("<h2 class=\"capability-category\">"); esc(features, group); features.append("</h2>\n"); heading = true; }
            card(features, e, true); order.push(i);
        }
    }
    var expected: i64 = 0; for e in entries { if e.feature { expected++; } }
    if order.len != expected { g::fail("implemented capability has no published category"); }
    features.append("</div>); }\n");
    var all: u8[>..] = [];
    all.append("// Generated from docs/design/burndown.md; do not edit.\nfn BurndownCatalog() { return (<div class=\"capability-grid\">\n");
    // Completed and cancelled records remain in the canonical manifest and
    // generated fragments for filesystem history, but the public catalog is
    // intentionally a pending-work view.
    for e in entries { if pending(e) { card(all, e); } }
    all.append("</div>); }\n");
    var module: u8[>..] = [];
    module.append("// Generated source-view helpers. Completed detail fragments remain build artifacts for local history; they are not public routes.\nnamespace feature_assets;\n");
    module.append("fn roadmap_asset(path:const u8[:],out:u8[>..]&) -> bool {\n");
    for asset in roadmap_assets { format(module, "    if path==\"", g::view(asset.url), "\" { out.append("); json::format_string(module, g::view(asset.bytes)); module.append("); return true; }\n"); }
    module.append("    return false;\n}\n");
    write(g::view(g::cat(output_dir, g::store("/features.gsx"))), features);
    write(g::view(g::cat(output_dir, g::store("/burndown.gsx"))), all);
    let roadmap = roadmap_display();
    write(g::view(g::cat(output_dir, g::store("/roadmap.gsx"))), roadmap);
    var roadmap_source: u8[>..] = []; if !read_file("website/roadmap/roadmap_catalog.goose", roadmap_source) { g::fail("cannot read curated roadmap source"); }
    module.append("fn roadmap_source(out:u8[>..]&) { out.append("); json::format_string(module, roadmap_source); module.append("); }\n");
    let listing = website_features::emit();
    write(g::view(g::cat(output_dir, g::store("/listing.gsx"))), listing);
    var listing_source: u8[>..] = []; if !read_file("website/features/catalog.goose", listing_source) { g::fail("cannot read curated feature source"); }
    module.append("fn listing_source(out:u8[>..]&) { out.append("); json::format_string(module, listing_source); module.append("); }\n");
    write(g::view(g::cat(output_dir, g::store("/feature_assets.goose"))), module);
    var manifest: u8[>..] = [];
    manifest.append("{\"version\":1,\"source\":"); json::format_string(manifest, g::view(input));
    format(manifest, ",\"listingSha256\":\""); manifest.append(sha256::hex(listing));
    format(manifest, "\",\"listingSourceSha256\":\""); manifest.append(sha256::hex(listing_source));
    format(manifest, "\",\"listingCount\":", website_features::features.len);
    format(manifest, ",\"roadmapSourceSha256\":\""); manifest.append(sha256::hex(roadmap_source));
    format(manifest, "\",\"roadmapSha256\":\""); manifest.append(sha256::hex(roadmap));
    manifest.append("\",\"roadmapPages\":[");
    for doc, i in roadmap_docs { if i > 0 { manifest.push(','); } manifest.append("{\"id\":"); json::format_string(manifest, g::view(doc.id)); manifest.append(",\"url\":"); json::format_string(manifest, g::view(doc.url)); manifest.append(",\"source\":"); json::format_string(manifest, g::view(g::cat(item_docs_dir, g::cat(g::store("/"), g::cat(doc.id, g::store(".md")))))); manifest.append(",\"sourceSha256\":"); json::format_string(manifest, sha256::hex(g::view(doc.source))); manifest.append(",\"outputSha256\":"); json::format_string(manifest, g::view(doc.output)); manifest.append("}"); }
    manifest.push(']');
    manifest.append(",\"roadmapAssets\":["); for asset, i in roadmap_assets { if i > 0 { manifest.push(','); } manifest.append("{\"url\":"); json::format_string(manifest, g::view(asset.url)); manifest.append(",\"source\":"); json::format_string(manifest, g::view(g::cat(g::store("docs/design/"), asset.path))); manifest.append(",\"sha256\":"); json::format_string(manifest, g::view(asset.hash)); manifest.append("}"); } manifest.push(']');
    manifest.append(",\"roadmapEntries\":[");
    for row, i in roadmap_rows { if i > 0 { manifest.push(','); } manifest.append("{\"id\":"); json::format_string(manifest, g::view(row.id)); manifest.append(",\"phase\":"); json::format_string(manifest, g::view(row.phase)); manifest.append(",\"category\":"); json::format_string(manifest, g::view(row.category)); manifest.append(",\"description\":"); json::format_string(manifest, g::view(row.description)); manifest.append(",\"status\":"); json::format_string(manifest, g::view(row.status)); manifest.push('}'); }
    manifest.push(']');
    format(manifest, ",\"sourceSha256\":\""); manifest.append(sha256::hex(raw));
    format(manifest, "\",\"featuresSha256\":\""); manifest.append(sha256::hex(features));
    format(manifest, "\",\"burndownSha256\":\""); manifest.append(sha256::hex(all));
    format(manifest, "\",\"assetsModule\":\"feature_assets.goose\",\"assetsModuleSha256\":\""); manifest.append(sha256::hex(module));
    format(manifest, "\",\"publication\":\"pending-only\",\"completedRecordsPublic\":false,\"entries\":", entries.len, ",\"features\":", order.len, ",\"featureIds\":[");
    for index, i in order { if i > 0 { manifest.push(','); } json::format_string(manifest, g::view(entries[index].id)); }
    manifest.append("],\"assets\":{");
    for index, i in order {
        let e = entries[index]; if i > 0 { manifest.push(','); } json::format_string(manifest, g::view(e.id));
        format(manifest, ":{\"url\":\"/_content/features/", g::view(e.fragment), ".html\",\"path\":\"fragments/", g::view(e.fragment), ".html\",\"sha256\":\"", g::view(e.fragment), "\"}");
    }
    manifest.append("}}\n");
    write(g::view(g::cat(output_dir, g::store("/manifest.json"))), manifest);
    print(entries.len, " backlog entries; ", order.len, " completed records retained privately");
}
