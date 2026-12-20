// Human-facing capability descriptions. This catalog is deliberately independent
// of work-item titles/status; implementation evidence stays in the filesystem backlog.
namespace website_features;
import std;
import json;
import common from "../../packages/compiler";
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
    add("Language and reactivity", "Coherent updates", "Stage writes and publish sources, derived values and DOM changes together; use flush for an explicit commit.", "/reference/flush");
    add("Language and reactivity", "Effects", "Observe committed scalar, text, flat-record or bounded nested-record values, suppress semantically equal triggers and run effects after DOM publication.", "/reference/effect");
    add("Language and reactivity", "String effect triggers", "Pass bounded UTF-8 values to ordinary Goose effect helpers, with byte equality and DOM-before-effect publication.", "/reference/effect", "Effects");
    add("Language and reactivity", "Effect cleanup", "Retain multiple scalar resource handles and release them in reverse order before a changed effect or disposal; equal values keep resources alive.", "/reference/effect", "Effects");
    add("Language and reactivity", "Explicit snapshots", "Use untrack for an independent seed, or latest to inspect queued event values without publishing them.", "/reference/untrack");
    add("Language and reactivity", "Nested value records", "Read nested values through readonly props and update nested text, boolean and integer fields in an owner-controlled draft.", "/learn/concepts/stores");
    add("Components and the browser", "Typed owner callbacks", "Let children invoke parent-owned operations with no argument, a scalar, bounded text, a bounded flat or nested record, or an imported enum.", "/reference/callbacks", "GSX components");
    add("Components and the browser", "ARIA and data attributes", "Publish accessibility state and application metadata with standard escaped aria-* and data-* attributes.", "/reference/attributes");
    add("Components and the browser", "Retained hidden panels", "Use native boolean hidden visibility while component state and work stay mounted.", "/learn/concepts/visibility");
    add("Components and the browser", "GSX components", "Compose typed components with familiar markup and live, read-only props.", "/reference/components");
    add("Components and the browser", "Shared modules and Goose helpers", "Reuse local GSX components and portable relative Goose helper closures with checked types and dependency fingerprints.", "/learn/building/modules");
    add("Components and the browser", "Owned text in Goose record results", "Return limited UTF-8 byte-array fields from ordinary Goose helpers as owned Gander strings, with native and Wasm support in the synchronous profile.", "/learn/building/modules");
    add("Components and the browser", "Typed children slots", "Wrap and forward nested GSX once, preserving caller bindings and existing component ownership.", "/learn/concepts/children", "GSX components");
    add("Components and the browser", "Fragment groups", "Group GSX siblings with anonymous fragments, including direct fragment returns, without adding an HTML wrapper.", "/reference/components", "GSX components");
    add("Components and the browser", "Keyed lists", "Retain integer-key row identity, local state and DOM in bounded record lists, including owned UTF-8 fields.", "/learn/examples/keyed");
    add("Components and the browser", "Keyed row checkbox state", "Update a boolean owned by a keyed row while retaining its state across reorder and rejecting stale events after removal.", "/learn/concepts/keyed-checkbox", "Keyed lists");
    add("Components and the browser", "Draft updates", "Edit supported record fields, including nested values and bounded owned strings, through staged whole-record updates.", "/learn/concepts/stores");
    add("Components and the browser", "Indexed flat-list drafts", "Edit a checked field at a validated list index while keyed rows retain their identity and local state.", "/reference/update", "Draft updates");
    add("Components and the browser", "Typed keyboard keys", "Read owned UTF-8 event.key data from synchronous or static async text controls, drive dependent async work and preserve normal browser typing.", "/reference/forms#keyboard-keys-in-text-controls", "Forms and inputs");
    add("Components and the browser", "Focus and blur handlers", "Track focus and touched state with no-argument handlers on supported synchronous or async controls; unrelated local writes retain pending async work.", "/reference/forms#focus-and-blur", "Forms and inputs");
    add("Components and the browser", "Forms and inputs", "Bind text, checkbox, radio and select values to signals. Static synchronous and async forms use ordinary submit handlers and native required validation; submitted sources can drive async reads.", "/reference/forms");
    add("Components and the browser", "Conditional CSS classes", "Select semantic class tokens with boolean signals, combining class objects and base strings in class arrays.", "/learn/building/conditional-classes");
    add("Components and the browser", "Page-sized Wasm modules", "Build browser code at the page boundary so each route loads its own module.", "/learn/routing");
    add("Components and the browser", "Build-captured public assets", "Serve a filesystem site's public files through the native host and export the same hash-checked bytes for static hosting.", "/learn/building/rendering#static-file-serving");
    add("Components and the browser", "Typed URL query codecs", "Read and update checked integer, boolean and UTF-8 query values while preserving unrelated parameters.", "/learn/building/url-query");
    add("Async behavior", "Checkbox-driven async reads", "Use a typed checkbox event to update a boolean source and its dependent async result with coherent publication.", "/learn/concepts/async-checkbox", "Async dependencies");
    add("Async behavior", "Select and radio async choices", "Bind static string select/radio controls to an async signal with coherent publication and completed-state resumption.", "/learn/concepts/async-choice", "Async dependencies");
    add("Async behavior", "Async dependencies", "Start independent async calls together and continue dependent work when its inputs are ready.", "/learn/concepts/async");
    add("Async behavior", "Independent selected requests", "Choose price and stock requests independently; changing one selection preserves the other pending request and publishes a coherent result.", "/learn/examples/independent-branches", "Async dependencies");
    add("Async behavior", "Nested conditional children", "Mount nested unkeyed boolean branches, cancel removed descendants and create fresh state when they return.", "/learn/concepts/nested-children");
    add("Async behavior", "Parallel async components", "Run up to eight independent async signals in the bounded static profile, retaining coherent updates and completed-state resumption.", "/learn/examples/async-capacity");
    add("Async behavior", "Typed async record inputs", "Pass owned flat integer, boolean and text records through local async functions, including across suspension.", "/learn/examples/async-record-args");
    add("Async behavior", "Owned tasks", "Keep async work within a scope, with cancellation, deadlines and stale-result rejection.", "/learn/examples/tasks");
    add("Async behavior", "Loading boundaries", "Show initial fallbacks and retain ready content during supported asynchronous refreshes.", "/reference/loading");
    add("Async behavior", "Error boundaries", "Handle typed failures at the nearest supported boundary and retry within the owning scope.", "/reference/errored");
    add("Async behavior", "Reveal ordering", "Start sibling work eagerly and reveal results naturally, sequentially or together.", "/reference/reveal");
    add("Async behavior", "Stream utilities", "Use owned native/Wasm helpers for intervals, debounce, sampling and bounded stream joins.", "/learn/examples/streams");
    add("Routing and content", "Per-route prerendering", "Select static URLs in Goose build configuration, keep other routes server rendered, and export a mixed-host routing manifest.", "/learn/building/rendering#choose-static-routes", "External filesystem sites");
    add("Routing and content", "Filesystem routes", "Discover static pages from named files, nested folders and pathless groups.", "/learn/routing");
    add("Routing and content", "Nested GSX layouts", "Apply reactive matching file/folder layouts to pages with ordinary Children slots and page-specific state.", "/learn/building/layouts", "Filesystem routes");
    add("Routing and content", "Markdown with GSX layouts", "Use shared templates, required string/bool/integer frontmatter and source-backed examples for content pages.", "/learn/examples/markdown", "Filesystem routes");
    add("Routing and content", "External filesystem sites", "Build GSX and Markdown routes, matched layouts, shared components and per-page browser Wasm through Goose configuration and the installed Gandr command.", "/learn/building/development");
    add("Routing and content", "Static site export", "Export supported synchronous filesystem routes as HTML and matched assets for static hosting, including Cloudflare Static Assets, while retaining browser interaction.", "/learn/building/rendering#static-generation", "External filesystem sites");
    add("Routing and content", "Document metadata", "Declare static page titles and meta tags in component source.", "/reference/head");
    add("Server and browser", "Typed server calls", "Call native server functions from browser code through generated typed RPC.", "/learn/building/server-functions");
    add("Server and browser", "Flat-record server arguments", "Pass shared flat records through generated request encoding, validated owned-field decoding and typed server execution.", "/learn/examples/server-record-parameters", "Typed server calls");
    add("Server and browser", "Explicit server actions", "Submit writes from events, track pending state and publish confirmed results.", "/reference/actions");
    add("Server and browser", "Native SSR and resumption", "Render ready HTML on the server and resume completed state in browser Wasm without refetching it.", "/learn/building/rendering");
    add("Server and browser", "Progressive initial HTML", "Compile a supported static GSX tree into native HTTP shell/slot/patch streaming, then activate its completed state without refetching.", "/learn/building/streaming", "Native SSR and resumption");
    add("Server and browser", "Streamed loading and reveal", "Keep static fallbacks in place, then stream ready content in natural, sequential or together order.", "/learn/examples/streaming-loading", "Native SSR and resumption");
    add("Server and browser", "Request-owned context", "Keep trusted request identity private on the server, including across async reads and wrapped calls.", "/reference/request-context");
    add("Server and browser", "Owned text and records", "Transfer bounded UTF-8 strings and flat typed records through async results and resumable state.", "/reference/text");
    add("Server and browser", "Cloudflare website hosting", "The Gandr website runs on Cloudflare with prerendered pages and a Goose server-Wasm backend.", "/learn/building/rendering#cloudflare-hosting");
    add("Server and browser", "Direct static delivery", "Serve this site's generated HTML, Source views, CSS, JavaScript and browser Wasm directly through Workers Static Assets without running its backend.", "/learn/building/rendering#cloudflare-hosting", "Cloudflare website hosting");
    add("Server and browser", "Worker backend interactions", "Run this site's typed calls, actions, dashboard and streamed HTML in server-side Goose Wasm, with timers, cancellation and request-owned results.", "/learn/building/rendering#server-wasm-interactions", "Cloudflare website hosting");
    add("Async and streams", "Text-returning helpers", "Compose synchronous bounded-text helpers with local bindings, if/else returns, async results and derived text signals. Arguments become ready before invocation.", "/reference/async#text-returning-synchronous-helpers");
    add("Developer tools", "Project-selected SDK versions", "Install matched Linux tools and core runtime sources side by side, pin each project and update the default without changing project selections.", "/learn/installation");
    add("Developer tools", "Component editor navigation", "Use compiler-owned component-name completion, prop hover, Go to Definition and component outlines, including open imported GSX components and UTF-16 source positions.", "/reference/editor");
    add("Developer tools", "Compiler-owned diagnostics and formatting", "Check unsaved synchronous GSX through native stdio LSP. Async CLI errors include source excerpts and expected/actual types. Format open documents through the native SDK formatter.", "/reference/editor");
    add("Developer tools", "Goose-written compiler", "Compile the signal-native GSX language to Goose for native and browser targets.", "/reference/compiler");
    add("Developer tools", "Interactive scaffolding", "Opt into native project questions with prefilled flags, supported template/extension choices and confirmation before copying.", "/learn/quick-start");
    add("Developer tools", "Structured compiler diagnostics", "Read authored binding/component locations and source excerpts, with actionable hints and installed repair guides for selected stable codes; unknown locations stay explicit.", "/reference/compiler");
    add("Developer tools", "Program-sized async frames", "Size saved async computation storage for each compiled program and reuse its slots while preserving cancellation and stale-result checks.", "/learn/building/async-frames");
    add("Developer tools", "Verified build reuse", "Reuse unchanged browser modules and native hosts for filesystem sites after checking their inputs, toolchains and saved output bytes.", "/learn/building/development");
    add("Async behavior", "Fixed async inputs", "Start a defined async signal with fixed arguments, retain its result across unrelated state changes and explicitly refresh the same inputs.", "/learn/concepts/async#fixed-arguments");
    add("Developer tools", "Resident page compilation", "Reuse the parsed shared GSX include across changed page batches and routed watch cycles, with isolated compilation state and checked dependency invalidation.", "/reference/compiler#page-compilation");
    add("Developer tools", "CSS development replacement", "Refresh an existing app.css during the starter dev session while retaining DOM, signal values and the loaded Wasm module.", "/learn/building/development#change-css-without-resetting-state");
    add("Developer tools", "Native application watch", "Watch minimal and routed projects using Linux filesystem notifications, a 25 ms quiet window, serialized builds, unchanged-page reuse and browser reload. Routed page edits retain the native server; failed builds retain the last good version. Installed app tooling needs no Python or Node.", "/learn/building/development#watch-a-normal-application");
    add("Developer tools", "Automatic scalar development rebuilds", "Opt into source watching, retain the running app on failed builds and restore compatible single-root scalar values after successful replacements.", "/learn/building/development#replace-a-scalar-root-during-development");
    add("Developer tools", "Readable formatting", "Format GSX with structural indentation and a configurable preferred line width.", "/learn/examples/formatting");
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
    out.append("</div>); }\n"); return out;
}
