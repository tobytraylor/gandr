// Human-facing capability descriptions. This catalog is deliberately independent
// of work-item titles/status; implementation evidence stays in the filesystem backlog.
namespace website_features;
import std;
import json;
import common from "../../packages/compiler";
import common.sha256;
import roadmap_catalog from "../roadmap";
namespace g = gs;
struct Feature { category: g::Text, title: g::Text, description: g::Text, href: g::Text, parent: g::Text }
var features: Feature[>..] = [];
fn add(category: const u8[:], title: const u8[:], description: const u8[:], href: const u8[:] = "", parent: const u8[:] = "") {
    features.push(Feature { category: g::store(category), title: g::store(title), description: g::store(description), href: g::store(href), parent: g::store(parent) });
}
fn load() {
    features.clear();
    add("Language and reactivity", "First-class signals", "Declare reactive state with signal, read it by name and update it with ordinary assignments.", "/reference/signal");
    add("Language and reactivity", "Derived values", "Expressions that depend on signals become read-only reactive values, with selected-branch memo invalidation for supported conditionals.", "/learn/concepts/reactivity");
    add("Language and reactivity", "Direct record field output", "Skip unrelated scalar field DOM writes and avoid recalculating simple synchronous memos that only read unchanged fields. Record values still commit together.", "/learn/concepts/stores#direct-field-output");
    add("Language and reactivity", "Return-valued flush scopes", "Capture committed or projected scalar and owned UTF-8 values before a synchronous drain, then stage the receiving assignment in events or non-keyed owner callbacks.", "/reference/flush#return-a-value-before-publication");
    add("Language and reactivity", "Coherent updates", "Stage writes and publish sources, derived values and DOM changes together; use flush for an explicit commit.", "/reference/flush");
    add("Language and reactivity", "Effects", "Observe committed scalar, text, imported-enum, flat-record or bounded nested-record values, suppress semantically equal triggers and run effects after DOM publication.", "/reference/effect");
    add("Language and reactivity", "String effect triggers", "Pass bounded UTF-8 values to ordinary Goose effect helpers, with byte equality and DOM-before-effect publication.", "/reference/effect", "Effects");
    add("Language and reactivity", "Effect cleanup", "Retain multiple integer handles or explicitly typed boolean cleanup payloads and release them in reverse order before a changed effect or disposal; equal values keep resources alive.", "/reference/effect", "Effects");
    add("Language and reactivity", "Cleanup argument snapshots", "Capture integer, boolean and bounded owned UTF-8 cleanup arguments when an effect registers its handle, then release with those saved values.", "/reference/effect", "Effects");
    add("Components and the browser", "Keyed callback forwarding", "Forward parent-owned callbacks through keyed rows and retain row-declared callback state across reordering.", "/reference/callbacks", "Keyed lists");
    add("Language and reactivity", "Explicit snapshots", "Use untrack for an independent seed, or latest to inspect queued event values without publishing them.", "/reference/untrack");
    add("Language and reactivity", "Nested value records", "Read nested values through readonly props and update nested text, boolean and integer fields in an owner-controlled draft.", "/learn/concepts/stores");
    add("Components and the browser", "Typed DOM refs", "Focus or blur an HTML element through a component-owned logical slot. Static readonly ref props preserve the parent slot through forwarding; one leading focus/blur may precede scalar writes.", "/reference/refs");
    add("Components and the browser", "Typed owner callbacks", "Let children invoke parent-owned operations with no argument, a scalar, bounded text, a bounded flat or nested record, or an imported enum.", "/reference/callbacks", "GSX components");
    add("Components and the browser", "Returning projections", "Supply pure calculations with zero or one scalar, enum or declared-record argument, including nominal imported enum results and captured parent signal dependencies.", "/reference/callbacks#returning-projections", "GSX components");
    add("Language and reactivity", "Transactional list structure", "Append, insert, remove or clear bounded record lists while retained keys preserve row-local state and removed rows reject stale events.", "/learn/concepts/stores#change-the-list-structure");
    add("Components and the browser", "Inherited operations and enums", "Require a typed callback or nominal enum from the nearest rendered ancestor, including synchronous keyed callback rows; callbacks keep their original state owner.", "/reference/context");
    add("Async and data", "Saved async loops", "Keep bounded count/range continuations and integer accumulators across waits, with iteration task draining before storage reuse.", "/learn/examples/saved-async-loops");
    add("Async and data", "Saved scalar locals", "Replace integer, boolean and bounded UTF-8 locals across waits while immutable aliases retain their snapshots. Integer locals and supported record fields accept *=, /= and %=, with checks for invalid division and remainder.", "/learn/examples/async-mutable-assignment");
    add("Async and data", "Saved record locals", "Replace declared records across waits while immutable aliases retain previous fields and owned text within the bounded program payload store.", "/learn/examples/async-mutable-record");
    add("Components and the browser", "ARIA and data attributes", "Publish accessibility state and application metadata with standard escaped aria-* and data-* attributes.", "/reference/attributes");
    add("Components and the browser", "Retained hidden panels", "Use native boolean hidden visibility while component state and work stay mounted.", "/learn/concepts/visibility");
    add("Components and the browser", "GSX components", "Compose typed components with familiar markup and live, read-only props.", "/reference/components");
    add("Components and the browser", "Shared modules and Goose helpers", "Import local GSX components in default, private async-view and non-streaming server-function views. The Dashboard imports one chart for four live metrics. Two conditional views can share root state and typed callbacks in one resumed Wasm instance, including a private job-free synchronous owner.", "/learn/building/modules");
    add("Components and the browser", "Text-bearing record arguments", "Copy bounded live UTF-8 fields into nominal imported Goose records before helper calls, with capacity guards and native/Wasm parity.", "/learn/building/modules#pass-records-with-text-fields");
    add("Components and the browser", "Owned text in Goose record results", "Return limited UTF-8 byte-array fields from ordinary Goose helpers as owned Gander strings, with native and Wasm support in the synchronous profile.", "/learn/building/modules");
    add("Components and the browser", "Typed ancestor context", "Require a reactive prop from the nearest rendered ancestor. Missing or incompatible providers fail at compile time. Job-free conditional and private non-streaming async views support integers and booleans. Editor navigation opens the scalar requirement.", "/learn/concepts/context", "GSX components");
    add("Components and the browser", "Typed children slots", "Wrap and forward nested GSX or named markup props once, preserving caller bindings and child state. Empty-fragment defaults make content optional.", "/learn/concepts/children", "GSX components");
    add("Components and the browser", "Fragment groups", "Group GSX siblings with anonymous fragments, including direct fragment returns, without adding an HTML wrapper.", "/reference/components", "GSX components");
    add("Components and the browser", "Keyed lists", "Retain integer-key row identity, local state and DOM in bounded record lists, including owned UTF-8 fields.", "/learn/examples/keyed");
    add("Components and the browser", "Bounded nested keyed lists", "Use budget-selected family capacities and up to four bounded ownership depths, with readonly list forwarding and declared record-list fields. Reorder retains state and focused input; remount renews descendants. The 63-field/16-group budgets remain; mixed families are conservative and runtime-sized resumption is still open.", "/reference/for", "Keyed lists");
    add("Components and the browser", "Computed keys and empty views", "Build integer keys from supported arithmetic and nested record fields, reject duplicate updates atomically and show a static intrinsic fallback for an empty list.", "/reference/for", "Keyed lists");
    add("Components and the browser", "Keyed focus and blur events", "Preserve row event authority during DOM movement and defer focus reentry until the outer Wasm call returns. Keyed ref slots remain unsupported.", "/reference/refs", "Keyed lists");
    add("Components and the browser", "Synchronous collection callbacks", "Pass typed integer or boolean arguments to named row callbacks, capturing each invocation's values through synchronous flushes. This client-only profile keeps row generation checks.", "/learn/examples/row-state");
    add("Language and reactivity", "Readonly selected values", "Select records and scalar or owned-text fields by a named index, then forward readonly values through pure component props. Supported synchronous collection projections also refresh dependent row memos.", "/learn/examples/selected-record-projection");
    add("Language and reactivity", "Selection bounds recovery", "Reject invalid named-index edits before replacing queued work. Direct reads gated by a boolean signal allow inactive indices and check activation before publication.", "/learn/concepts/stores#guarded-reads", "Readonly selected values");
    add("Components and the browser", "Keyed row checkbox state", "Update a boolean owned by a keyed row while retaining its state across reorder and rejecting stale events after removal.", "/learn/concepts/keyed-checkbox", "Keyed lists");
    add("Components and the browser", "Draft updates", "Edit supported record fields, including nested values and bounded owned strings, through staged whole-record updates.", "/learn/concepts/stores");
    add("Components and the browser", "Indexed record-list drafts", "Edit scalar or nested record leaves at a validated list index through one transactional list update.", "/reference/update", "Draft updates");
    add("Components and the browser", "Typed keyboard keys", "Read owned UTF-8 event.key data from synchronous or static async text controls, drive dependent async work and preserve normal browser typing.", "/reference/forms#keyboard-keys-in-text-controls", "Forms and inputs");
    add("Components and the browser", "Focus and blur handlers", "Track focus and touched state with no-argument handlers on supported synchronous or async controls; unrelated local writes retain pending async work.", "/reference/forms#focus-and-blur", "Forms and inputs");
    add("Components and the browser", "Forms and inputs", "Bind text, checkbox, radio and select values to signals. Static synchronous and async forms use ordinary submit handlers and native required validation; submitted sources can drive async reads.", "/reference/forms");
    add("Components and the browser", "Conditional CSS classes", "Select semantic class tokens with boolean signals, combining class objects and base strings in class arrays.", "/learn/building/conditional-classes");
    add("Components and the browser", "Page-sized Wasm modules", "Build browser code at the page boundary so each route loads its own module. The native host serves the same Wasm bytes used by static export, and development verifies each asset's content hash.", "/learn/routing");
    add("Components and the browser", "Build-captured public assets", "Serve a filesystem site's public files through the native host and export the same hash-checked bytes for static hosting.", "/learn/building/rendering#static-file-serving");
    add("Components and the browser", "Typed URL query codecs", "Read and update integer, boolean and UTF-8 query fields using a typed Goose struct while preserving unrelated parameters.", "/learn/building/url-query");
    add("Async behavior", "Checkbox-driven async reads", "Use a typed checkbox event to update a boolean source and its dependent async result with coherent publication.", "/learn/concepts/async-checkbox", "Async dependencies");
    add("Async behavior", "Select and radio async choices", "Bind static string select/radio controls to an async signal with coherent publication and completed-state resumption.", "/learn/concepts/async-choice", "Async dependencies");
    add("Async behavior", "Async dependencies", "Start independent async calls together and continue dependent work when its inputs are ready. The landing walkthrough shows a nested call starting after a later independent line has finished.", "/learn/concepts/async");
    add("Async behavior", "Retained upstream requests", "Refresh a downstream async signal and stage a local write while its upstream request is pending. The static owner keeps the upstream work and publishes the held values together.", "/learn/concepts/async-dispatch", "Async dependencies");
    add("Async behavior", "Independent refreshes survive input edits", "A static async view keeps unrelated pending requests when another input changes and publishes the results together when ready.", "/learn/concepts/async-dispatch", "Async dependencies");
    add("Async behavior", "Independent selected requests", "Choose price and stock requests independently; changing one selection preserves the other pending request and publishes a coherent result.", "/learn/examples/independent-branches", "Async dependencies");
    add("Async behavior", "Nested conditional children", "Mount nested unkeyed boolean branches, cancel removed descendants and create fresh state when they return.", "/learn/concepts/nested-children");
    add("Async behavior", "Parallel async components", "Run up to eight async signals in the bounded static profile. A shared input can hold related values until they can publish together, while a disjoint update can publish independently.", "/learn/examples/async-capacity");
    add("Async behavior", "Typed async record inputs", "Pass owned flat integer, boolean and text records through local async functions, including across suspension.", "/learn/examples/async-record-args");
    add("Async behavior", "Ready-value event previews", "Use latest in supported async events to inspect ready replacement data and retained sibling values without publishing the coherent view.", "/reference/latest");
    add("Async behavior", "Nested async result records", "Return bounded depth-two declared records with owned text, resume their completed browser state and refresh nested fields.", "/learn/examples/nested-async-records");
    add("Server and browser", "Typed resource contracts", "Check consuming native adapter handles through local aliases and close unused handles during synchronous page initialization.", "/reference/resources");
    add("Async behavior", "Owned tasks", "Keep async work within a scope, with cancellation, deadlines and stale-result rejection.", "/learn/examples/tasks");
    add("Async behavior", "Nested task/output lifetimes", "The internal runtime pairs parent-scoped child identities, typed tasks and output handles. Removal revokes authority; bottom-up reclaim waits for cancellation and output readers. Code-only evidence; general dynamic GSX integration remains open.", "/learn/examples/keyed-membership", "Owned tasks");
    add("Async behavior", "Loading boundaries", "Show initial fallbacks and retain ready content during supported asynchronous refreshes.", "/reference/loading");
    add("Async behavior", "Error boundaries", "Handle typed failures at the nearest supported boundary and retry within the owning scope.", "/reference/errored");
    add("Async behavior", "Reveal ordering", "Start sibling work eagerly and reveal results naturally, sequentially or together. The landing page illustrates the difference with GSX controls and a Goose/Wasm scene.", "/reference/reveal");
    add("Async behavior", "Stream utilities", "Use owned native/Wasm helpers for intervals, debounce, leading-edge throttle, sampling and bounded stream joins.", "/learn/examples/streams");
    add("Routing and content", "Per-route prerendering", "Select static URLs in Goose build configuration. Produce HTML, gzip and optional Brotli from the same render, serve them with representation ETags, and keep other routes server rendered.", "/learn/building/rendering#choose-static-routes", "External filesystem sites");
    add("Routing and content", "Filesystem routes", "Discover static pages from named files, nested folders and pathless groups.", "/learn/routing");
    add("Routing and content", "Nested GSX layouts", "Apply reactive matching file/folder layouts to pages with ordinary Children slots and page-specific state.", "/learn/building/layouts", "Filesystem routes");
    add("Routing and content", "Markdown with GSX layouts", "Use shared templates, required string/bool/integer frontmatter, pipe tables and source-backed examples with paired output.", "/learn/examples/markdown", "Filesystem routes");
    add("Routing and content", "External filesystem sites", "Build GSX and Markdown routes, matched layouts, shared components and per-page browser Wasm through Goose configuration and the installed Gandr command.", "/learn/building/development");
    add("Routing and content", "Static site export", "Export supported synchronous filesystem routes as HTML and matched assets for static hosting, including Cloudflare Static Assets, while retaining browser interaction. The static deployment example validates the route and asset inventory before packaging.", "/learn/building/rendering#static-generation", "External filesystem sites");
    add("Routing and content", "Document metadata", "Declare static page titles and meta tags in component source.", "/reference/head");
    add("Server and browser", "Typed server calls", "Call native server functions from browser code through generated typed RPC.", "/learn/building/server-functions");
    add("Server and browser", "Flat-record server arguments", "Pass shared flat records through generated request encoding, validated owned-field decoding and typed server execution.", "/learn/examples/server-record-parameters", "Typed server calls");
    add("Server and browser", "Explicit server actions", "Submit writes from events, track pending state and publish confirmed results.", "/reference/actions");
    add("Server and browser", "Native SSR and resumption", "Render ready HTML on the server and resume completed state in browser Wasm without refetching it.", "/learn/building/rendering");
    add("Server and browser", "Native HTTP delivery", "Reuse sequential complete HTTP/1.1 connections with fresh request authority and bounded idle lifetimes. Streaming and HTTP/1.0 responses remain close-only.", "/learn/building/rendering#native-html", "Native SSR and resumption");
    add("Server and browser", "Filesystem render and asset buffers", "Reuse document and serialized-state buffers for live pages. The built-in host serves public assets directly from bytes it loaded at startup.", "/learn/building/rendering#native-html", "Native SSR and resumption");
    add("Server and browser", "Independent native workers", "Opt a single-root native app or a filesystem site with the built-in host into two to sixteen workers through its build selection. Each connection and its live gzip/deflate workspace stay with one worker. The default is one worker.", "/learn/building/rendering#native-html", "Native SSR and resumption");
    add("Server and browser", "Progressive initial HTML", "Compile a supported static GSX tree into native HTTP shell/slot/patch streaming, then activate its completed state without refetching. Short static leaf elements stream as single packets.", "/learn/building/streaming", "Native SSR and resumption");
    add("Server and browser", "Streamed loading and reveal", "Keep static fallbacks in place, then stream ready content in natural, sequential or together order.", "/learn/examples/streaming-loading", "Native SSR and resumption");
    add("Server and browser", "Request-owned context", "Keep trusted request identity private on the server, including across async reads and wrapped calls.", "/reference/request-context");
    add("Server and browser", "Owned text and records", "Transfer bounded UTF-8 strings and flat typed records through async results and resumable state.", "/reference/text");
    add("Server and browser", "Cloudflare website hosting", "The Gandr website runs on Cloudflare with prerendered pages and a Goose server-Wasm backend.", "/learn/building/rendering#cloudflare-hosting");
    add("Server and browser", "Direct static delivery", "Serve this site's generated HTML, Source views, CSS, JavaScript and browser Wasm directly through Workers Static Assets without running its backend.", "/learn/building/rendering#cloudflare-hosting", "Cloudflare website hosting");
    add("Server and browser", "Worker backend interactions", "Run this site's typed calls, actions, dashboard and streamed HTML in server-side Goose Wasm, with timers, cancellation and request-owned results.", "/learn/building/rendering#server-wasm-interactions", "Cloudflare website hosting");
    add("Server and browser", "Reactive Dashboard charts", "Render reusable GSX target bars from server results and update each chart through the Dashboard's resumed Wasm.", "/samples/dashboard");
    add("Async and streams", "Text-returning helpers", "Compose synchronous bounded-text helpers with local bindings, if/else returns, async results and derived text signals. Arguments become ready before invocation.", "/reference/async#text-returning-synchronous-helpers");
    add("Developer tools", "Project-selected SDK versions", "Install matched Linux tools and core runtime sources side by side, pin each project and update the default without changing project selections.", "/learn/installation");
    add("Developer tools", "Compiler-owned editor support", "Complete HTML/component tags, supported attributes/events and typed props/callbacks, including unfinished local bodies and unsaved imports. Insert matching closing tags and use component/scalar hover, definitions, same-document checked references and outlines. The VS Code adapter cancels pending analysis when GSX documents change, open or close.", "/reference/editor");
    add("Developer tools", "Optional Pixi environments", "Keep a pinned SDK and native build dependencies in a project-local Linux Pixi environment, with activation and ordinary check/build/dev/export commands.", "/learn/installation#use-gandr-in-a-pixi-application-environment");
    add("Developer tools", "Compiler-owned diagnostics and formatting", "Check unsaved GSX and function/server overlays through native stdio LSP, with explicit standalone async, async-view or action profile inputs. CLI errors include source excerpts and expected/actual types, including authored Show selectors in imported GSX. The native SDK also formats open documents.", "/reference/editor");
    add("Developer tools", "Goose-written compiler", "Compile the signal-native GSX language to Goose for native and browser targets.", "/reference/compiler");
    add("Developer tools", "Interactive scaffolding", "Opt into native project questions with prefilled flags, supported template/extension choices and confirmation before copying.", "/learn/quick-start");
    add("Developer tools", "Structured compiler diagnostics", "Read authored locations, excerpts and actionable hints. Offline cards cover missing ancestor providers, getter calls on bare signals and direct calls to external async capabilities.", "/#agent-repair");
    add("Developer tools", "Async-row regression replay", "Step through the saved ownership trace on the landing page or replay it against the compiled browser fixture. Follow virtual time, row generations, accepted or rejected completions and the first failed assertion.", "/#temporal-replay");
    add("Developer tools", "Program-sized async frames", "Size saved async computation storage for each compiled program and reuse its slots while preserving cancellation and stale-result checks.", "/learn/building/async-frames");
    add("Developer tools", "Verified build reuse", "Reuse unchanged browser modules and native hosts for filesystem sites after checking their inputs, toolchains and saved output bytes.", "/learn/building/development");
    add("Async behavior", "Fixed async inputs", "Start a defined async signal with fixed arguments, retain its result across unrelated state changes and explicitly refresh the same inputs.", "/learn/concepts/async#fixed-arguments");
    add("Developer tools", "Resident page compilation", "Reuse the parsed shared GSX include across changed page batches and routed watch cycles, with isolated compilation state and checked dependency invalidation.", "/reference/compiler#page-compilation");
    add("Developer tools", "CSS development replacement", "Refresh app.css while retaining DOM, signal values and loaded Wasm. A private single-root preview also hot-reloads same-file style blocks.", "/learn/building/development#change-css-without-resetting-state");
    add("Developer tools", "Native application watch", "Watch minimal and routed projects using Linux filesystem notifications, serialized builds and browser reload. Open filesystem routes wake on file notifications and reload after publication. Unopened routes build on demand. A dim spinner keeps the current page visible while a linked page builds. Failed builds retain the last good version. Installed app tooling needs no Python or Node.", "/learn/building/development#watch-a-normal-application");
    add("Developer tools", "Contributor website watch", "Start native discovery after the first generated source export and retry if a newer export arrives during startup. Each navigation resolves its route once, and the watcher compiles requested pages as inputs change. Features and Roadmap capture their catalog source with the page.", "/learn/contributing/development#watch-website-changes");
    add("Developer tools", "Automatic scalar development rebuilds", "Opt into source watching, retain the running app on failed builds and restore compatible single-root scalar values after successful replacements.", "/learn/building/development#replace-a-scalar-root-during-development");
    add("Developer tools", "Readable formatting", "Format GSX with structural indentation and a configurable preferred line width. Short markup returns fit on one line. Multiline children break at existing text whitespace.", "/learn/examples/formatting");
    add("Developer tools", "VS Code support", "Use lexical Goose/GSX highlighting and the executable formatter adapter.", "/learn/building/development#editor-support");
    add("Developer tools", "Checked documentation", "Compile or execute selected documentation examples and verify their expected output during the site build.", "/learn/building/testing");
    add("Developer tools", "Live examples and Source views", "Read actual source beside running examples, inspect page/layout/CSS files, and follow component tags through captured imports and complete registered example sources.", "/learn/examples");
    add("Developer tools", "Browser bindings", "Generate matched typed Goose and JavaScript bindings for the supported WebIDL selection.", "/reference/bindings");
    add("Optional extensions", "Native authentication", "An optional native package provides in-memory sessions and local password sign-in.", "/extensions/auth");
    add("Optional extensions", "Typed SQLite queries", "An experimental package supplies generated schema/query types, primary-key update/delete operations and a bounded native async adapter.", "/extensions/database");
    add("Optional extensions", "Generated translations", "Generate typed message functions with English/Spanish integer plurals and string selects.", "/extensions/i18n");
    add("Optional extensions", "Native CLI prompts", "Ask text, confirmation and single-select questions using one API with native terminal or deterministic fixture input.", "/extensions/prompts");
    add("Optional extensions", "Static text index", "Build a public-content posting index and query borrowed bytes with the same native/Wasm Goose library.", "/extensions/search");
    add("Optional extensions", "Native UI primitives", "Use optional buttons, switches, checkboxes, a text field, native progress and disclosure components with typed callbacks and ordinary package CSS.", "/extensions/ui");
}
fn literal(out: u8[>..]&, text: g::Text) { out.push('{'); json::format_string(out, g::view(text)); out.push('}'); }
fn link_label(href: g::Text) -> const u8[:] {
    let path = g::view(href);
    if starts_with(path, "/reference/") { return "Reference"; }
    if starts_with(path, "/learn/examples") { return "Example"; }
    if starts_with(path, "/extensions/") { return "Documentation"; }
    return "Guide";
}
fn feature_line(out: u8[>..]&, feature: const Feature&) {
    out.append("<li><strong>"); literal(out, feature.title);
    out.append("</strong> — <span class=\"feature-description\">"); literal(out, feature.description); out.append("</span>");
    if feature.href.len > 0 {
        out.append(" <a class=\"feature-doc-link\" href="); json::format_string(out, g::view(feature.href));
        out.append(">"); out.append(link_label(feature.href)); out.append(" →</a>");
    }
}
fn emit() -> u8[>..] {
    load(); var out: u8[>..] = [];
    // Parent names are local to a category and refer to a root feature.
    for feature in features {
        if feature.parent.len == 0 { continue; }
        var found = false;
        for parent in features {
            if g::same(parent.category, feature.category) && g::same(parent.title, feature.parent) && parent.parent.len == 0 { found = true; }
        }
        if !found { g::fail(str("unknown root feature group: ", g::view(feature.parent))); }
    }
    out.append("// Generated from website/features/catalog.goose; do not edit.\nfn FeatureListing() { return (<div class=\"feature-listing\">\n");
    for i in 0..features.len {
        let category = features[i].category;
        var seen = false;
        for j in 0..i { if g::same(features[j].category, category) { seen = true; } }
        if seen { continue; }
        out.append("<section class=\"feature-list-group\"><h2>"); literal(out, category); out.append("</h2><ul>\n");
        for feature in features {
            if !g::same(feature.category, category) || feature.parent.len > 0 { continue; }
            feature_line(out, feature);
            var children = false;
            for child in features {
                if !g::same(child.category, feature.category) || !g::same(child.parent, feature.title) { continue; }
                if !children { out.append("<ul>"); children = true; }
                feature_line(out, child); out.append("</li>\n");
            }
            if children { out.append("</ul>"); }
            out.append("</li>\n");
        }
        out.append("</ul></section>\n");
    }
    out.append("</div>); }\n"); emit_core_comparison(out); return out;
}

// Partial core areas only. Pending scenarios explain behavior, not new syntax.
struct CoreComparison {
    id:          g::Text, title: g::Text, profile: g::Text, working: g::Text, pending: g::Text,
    source:      g::Text, scenario: g::Text, href: g::Text, related: g::Text[3],
    commands:    g::Text = g::Text {}, pending_source: g::Text = g::Text {},
    source_hash: g::Text = g::Text {}, pending_hash: g::Text = g::Text {},
}
var core_comparisons: CoreComparison[>..] = [];
fn compare(id: const u8[:], title: const u8[:], profile: const u8[:], working: const u8[:], pending: const u8[:], source: const u8[:], scenario: const u8[:], href: const u8[:], first: const u8[:], second: const u8[:] = "", third: const u8[:] = "", commands: const u8[:] = "", pending_source: const u8[:] = "") {
    core_comparisons.push(CoreComparison { id: g::store(id), title: g::store(title), profile: g::store(profile), working: g::store(working), pending: g::store(pending), source: g::store(source), scenario: g::store(scenario), href: g::store(href), related: [g::store(first), g::store(second), g::store(third)], commands: g::store(commands), pending_source: g::store(pending_source) });
}
fn load_core_comparisons() {
    core_comparisons.clear();
    compare("updates", "Reactive updates and transactions", "Default GSX; static async behavior has its own profile", "Signals and derived values update together. Event writes queue until publication, with DOM-before-effects and explicit synchronous flush scopes.", "General async transactions that hold related writes across suspension, then commit or discard them together. Broader runtime dependency graphs also remain open.", "website/snippets/Derived.gsx", "Stage a related set of edits\nWait for a server decision\nCommit or discard the owned transaction\nKeep unrelated updates and cancellation correct", "/reference/flush", "B002", "B006");
    compare("owners", "Component ownership and shared state", "Private async and job-free synchronous owned views", "Two imported conditional views share root state and typed callbacks in one resumed Wasm instance. Scalar synchronous Show owners need no async job. Locals reset on remount; retired events reject and callback flush publishes coherently. The job-free variant also composes static Children and bounded effects with cleanup before branch removal. Prop-seeded locals stay independent until remount. If a remount fails, the owner rejects later events and cleans up.", "Normal project-profile selection and general generated child/task/stream lifetimes. The snippet below works through the private single-root job-free build.", "examples/async_app_state/App.gsx", "", "/learn/examples/shared-app-state", "B007", "B011", "", "", "website/snippets/SyncShowPending.gsx");
    compare("stores", "Values, keyed lists and store projections", "Default synchronous GSX", "Typed records and bounded list drafts support indexed nested edits; keyed rows retain identity and local state through reorder. The default page has a 63-field/slot budget, typical flat keyed lists have eight slots, and owned text has a 256-byte UTF-8 bound.", "General store graphs, writable lenses, complex lazy or computed-index expressions, and runtime-sized resumable nesting.", "examples/records/NestedCollectionDraft.gsx", "Select a record by stable identity\nFollow it through structural edits\nKeep a live writable projection with base-owner authority\nCompose that projection with an async owner", "/reference/update", "B009", "B010", "B013");
    compare("async", "Async functions and recovery", "Standalone async; requires a capability support input", "Independent calls start eagerly and dependent calculations wait for their inputs. Supported owned values and saved locals survive waits; cancellation and stale completions retain task authority.", "General iterators, richer local typed recovery and per-item outcomes. Runtime cycle/admission handling needs broader integration and qualification.", "examples/async/Parallel.gsx", "One item fails while others succeed\nHandle a typed per-item outcome inside the async flow\nKeep successful items and owned cleanup consistent", "/reference/async", "B004", "B051", "B052");
    compare("boundaries", "Loading, errors and pending status", "Qualified async-view boundary profiles", "Loading/Errored/Reveal keep ready views during refresh and support scoped retry in their qualified combinations. Direct rendered isPending works for named scalar sources/results/memos in a separate private static profile.", "Broader dynamic/boundary status inspection, fallback escalation and wider reset/settlement composition. A working boundary combination does not make every status query valid there.", "examples/async/Loading.gsx", "Inspect pending state through a dynamic boundary\nHandle an error raised by the fallback itself\nSettle the containing owner without losing unrelated progress", "/reference/loading", "B005", "B002");
    compare("effects", "Effects, streams and cleanup", "Default helper effects; stream operators are a separate runtime library", "Supported effects run after DOM publication and release captured scalar handles before replacement or disposal. The separate owned stream library has bounded scalar/tuple operators.", "Richer captures and stream payloads, asynchronous cleanup, and automatic general stream-to-component ownership. Automatic async-row stream ownership is not qualified.", "examples/reactivity/EffectCleanup.gsx", "Mount a generated child with an owned subscription\nDeliver a richer payload without dropping equal occurrences\nRemove the child and await resource release before reuse", "/reference/effect", "B008", "B047");
    compare("actions", "Actions and optimistic UI", "Separate server-action profile with shared/server/support inputs", "One busy action lane can show an explicitly captured proposal while pending. Confirmed values change on success; failure retains the confirmed result and newer draft edits.", "An explicit optimistic-versus-confirmed policy, automatic rollback of arbitrary owned writes, concurrent/out-of-order settlement and read revalidation. No policy flag or helper syntax has been selected.", "examples/actions/Optimistic.gsx", "Start optimistic write A\nStart write B before A settles\nAccept B, then reject A\nReconcile each proposal without erasing newer edits", "/reference/actions", "B014");
    compare("forms", "Forms, controls and refs", "Default and qualified private static control profiles", "Controlled text/number inputs, checkboxes, radios and selects use typed events and native constraints. Static logical refs support checked focus/blur operations; their profile limits still apply.", "Multi-select, dynamic options, richer form-data handling, dynamic ref slots and broader mixed ref-operation ordering.", "examples/forms/NumberInput.gsx", "Build select options from changing data\nBind multiple selected values\nAttach a logical ref to a changing child lifetime\nPreserve failure and disposal ordering", "/reference/forms", "B011", "B012");
    compare("resources", "Resource lifetime contracts", "Synchronous native initialization; adapter support required", "Nominal resource contracts check inspect/consume/cleanup operations, reject consumed aliases and release unused handles. Resource handles are not serialized into browser state.", "General borrowing, transfer, async cleanup and rollback. Server-only contracts cannot enter an imported resumable view.", "examples/resources/ResponseBody.gsx", "Borrow a live resource without consuming it\nTransfer its authority to a different owner\nAwait cleanup before the old owner retires", "/reference/resources", "B050");
    compare("feedback", "Types, modules and agent feedback", "Configured project CLI and supported compiler/LSP profiles", "Typed props and callbacks, project-local imports, source-located errors, JSON checks, offline cards and bounded editor completion/navigation are available. Filesystem projects also support JSON checks. Action signature mismatches, resource ownership violations and invalid async boundary declarations point to authored source.", "Broader parser recovery/linting, workspace indexing/rename and general server/layout import visibility. Cross-profile conformance remains a separate coverage task.", "", "Repair several dependent syntax errors in one pass\nNavigate and rename across a whole workspace\nPreserve native/browser visibility across general module composition", "/reference/compiler", "B084", "B099", "B312", "gandr check --diagnostics json\ngandr guide GANDR-M018");
}
fn comparison_code(out: u8[>..]&, body: g::Text, language: const u8[:]) {
    out.append("<pre><code class="); json::format_string(out, str("language-", language)); out.push('>'); literal(out, body); out.append("</code></pre>");
}
fn comparison_source(path: g::Text) -> g::Text {
    var bytes: u8[>..] = []; if !read_file(g::view(path), bytes) { g::fail(str("missing core comparison source: ", g::view(path))); }
    return g::store(bytes);
}
fn comparison_topic(id: g::Text) -> g::Text {
    if g::eq(id, "B002") { return g::store("Scheduling"); }
    if g::eq(id, "B004") { return g::store("Async functions"); }
    if g::eq(id, "B005") { return g::store("Boundaries"); }
    if g::eq(id, "B006") { return g::store("Dependencies"); }
    if g::eq(id, "B007") { return g::store("Ownership"); }
    if g::eq(id, "B008") { return g::store("Effects"); }
    if g::eq(id, "B009") { return g::store("Values"); }
    if g::eq(id, "B010") { return g::store("Lists"); }
    if g::eq(id, "B011") { return g::store("Refs and callbacks"); }
    if g::eq(id, "B012") { return g::store("Forms"); }
    if g::eq(id, "B013") { return g::store("Stores"); }
    if g::eq(id, "B014") { return g::store("Actions"); }
    if g::eq(id, "B047") { return g::store("Streams"); }
    if g::eq(id, "B050") { return g::store("Resources"); }
    if g::eq(id, "B051") { return g::store("Runtime safety"); }
    if g::eq(id, "B052") { return g::store("Typed recovery"); }
    if g::eq(id, "B084") { return g::store("Diagnostics"); }
    if g::eq(id, "B099") { return g::store("Modules"); }
    if g::eq(id, "B312") { return g::store("Editor tooling"); }
    g::fail("unknown core comparison topic");
    return g::Text {};
}
fn emit_core_comparison(out: u8[>..]&) {
    load_core_comparisons();
    out.append("\nfn CoreFeatureComparison() { return (<section class=\"core-comparison\" id=\"core-status\" aria-labelledby=\"core-status-heading\"><h2 id=\"core-status-heading\">Core language: works now and pending</h2><p class=\"core-comparison-intro\">The partially implemented core areas being split between the first two releases. Later framework, extension and optimization backlogs are omitted here. Each example belongs to its named profile and may require companion inputs from the linked example.</p><p class=\"core-comparison-key\">Working examples come from real source files. Pending scenarios describe behavior without choosing an API; the synchronous Show example is explicitly rejected today. These are code views, not live previews.</p><div class=\"core-comparison-rows\">");
    for i in core_comparisons.len {
        let row = core_comparisons[i];
        out.append("<article class=\"core-comparison-row\" data-core-comparison="); json::format_string(out, g::view(row.id)); out.append("><header><h3>"); literal(out, row.title); out.append("</h3><p class=\"core-comparison-links\">");
        for id in row.related { if id.len == 0 { continue; } out.append("<a href="); json::format_string(out, g::view(website_roadmap::item_url(id))); out.push('>'); literal(out, comparison_topic(id)); out.append("</a> "); }
        out.append("</p></header><section class=\"core-comparison-cell core-comparison-working\"><h4>Works now</h4><p class=\"core-comparison-profile\">"); literal(out, row.profile); out.append("</p><p>"); literal(out, row.working); out.append("</p><details class=\"core-comparison-code\"><summary>Working example</summary>");
        if row.source.len > 0 {
            let body = comparison_source(row.source); core_comparisons[i].source_hash = g::store(sha256::hex(g::view(body)));
            out.append("<p class=\"core-comparison-file\">"); literal(out, row.source); out.append("</p><div data-core-source="); json::format_string(out, g::view(row.source)); out.push('>'); comparison_code(out, body, "gsx"); out.append("</div>");
        } else { comparison_code(out, row.commands, "text"); }
        out.append("</details><a class=\"feature-doc-link\" href="); json::format_string(out, g::view(row.href)); out.append(">Guide and source context →</a></section><section class=\"core-comparison-cell core-comparison-pending\"><h4>Pending core work</h4><p>"); literal(out, row.pending); out.append("</p><details class=\"core-comparison-code\"><summary>");
        if row.pending_source.len > 0 {
            out.append("Rejected today — default synchronous profile</summary>");
            let body = comparison_source(row.pending_source); core_comparisons[i].pending_hash = g::store(sha256::hex(g::view(body)));
            out.append("<div data-core-rejected-source="); json::format_string(out, g::view(row.pending_source)); out.push('>'); comparison_code(out, body, "gsx"); out.append("</div>");
        } else { out.append("Scenario only — API not selected</summary>"); comparison_code(out, row.scenario, "text"); }
        out.append("</details></section></article>");
    }
    out.append("</div><p class=\"core-comparison-coverage\">These examples establish their linked profiles, not universal combinations. Wider <a href=\"https://github.com/tobytraylor/gandr/blob/main/docs/roadmap/B015.md\">conformance coverage</a> and <a href=\"https://github.com/tobytraylor/gandr/blob/main/docs/roadmap/B026.md\">progress, fairness and backpressure qualification</a> remain open across the core.</p></section>); }\n");
}
fn core_comparison_manifest(out: u8[>..]&) {
    out.append(",\"coreComparisons\":[");
    for row, i in core_comparisons {
        if i > 0 { out.push(','); } out.append("{\"id\":"); json::format_string(out, g::view(row.id)); out.append(",\"title\":"); json::format_string(out, g::view(row.title)); out.append(",\"profile\":"); json::format_string(out, g::view(row.profile)); out.append(",\"source\":"); json::format_string(out, g::view(row.source)); out.append(",\"sourceSha256\":"); json::format_string(out, g::view(row.source_hash)); out.append(",\"pendingSource\":"); json::format_string(out, g::view(row.pending_source)); out.append(",\"pendingSourceSha256\":"); json::format_string(out, g::view(row.pending_hash)); out.append(",\"pendingKind\":"); json::format_string(out, if row.pending_source.len > 0 { "rejected" } else { "scenario" }); out.push('}');
    }
    out.push(']');
}
