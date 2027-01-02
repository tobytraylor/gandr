// Concise remaining work, grouped by the release milestones in release-plan.md.
// Checkbox/status authority stays in docs/design/burndown.md. Placement is a
// planning group, not a new release gate or implementation authorization.
namespace website_roadmap;
import std;
import common from "../../packages/compiler";
namespace g = gs;
fn source_url(path: const u8[:]) -> g::Text { return g::store(str("https://github.com/tobytraylor/gandr/blob/main/", path)); }
fn item_url(id: g::Text) -> g::Text { return source_url(str("docs/roadmap/", g::view(id), ".md")); }
struct Item { id: g::Text, phase: g::Text, category: g::Text, description: g::Text, show_in_benchmarks: bool = false, show_in_benchmark_history: bool = false, history_description: g::Text = g::Text {}, source_href: g::Text = g::Text {}, evidence_href: g::Text = g::Text {} }
var items: Item[>..] = [];
fn add(phase: const u8[:], category: const u8[:], id: const u8[:], description: const u8[:], show_in_benchmarks: bool = false) {
    items.push(Item { id: g::store(id), phase: g::store(phase), category: g::store(category), description: g::store(description), show_in_benchmarks: show_in_benchmarks || phase == "performance" });
}
fn history(id: const u8[:], description: const u8[:], source_href: const u8[:], evidence_href: const u8[:]) {
    for item, i in items {
        if !g::eq(item.id, id) { continue; }
        items[i].show_in_benchmark_history = true;
        items[i].history_description = g::store(description);
        items[i].source_href = g::store(source_href);
        items[i].evidence_href = g::store(evidence_href);
        return;
    }
    g::fail("benchmark history item is not present in canonical roadmap catalog");
}
fn load() {
    items.clear();
    add("core", "Release scope and LLM workflow review", "B355", "Prioritize remaining 0.1 work by authoring value and release need. The async-row browser fixture replays saved timelines and reports the first failed assertion. Test generation, shrinking and release scope remain open.");
    add("framework", "Developer workflow", "B352", "Explain pending work on individual proposal pages with code examples.");
    add("core", "Application integration", "B306", "Add typed URL query parsing and updates.");
    add("core", "Application integration", "B307", "Support transitive ordinary Goose helper imports.");
    add("core", "Async and reactivity", "B002", "Owner-scoped publication, static callback/scalar-RPC flush, local event flush alongside pending actions and ready/retained latest previews work. Static lifecycle callbacks, generation-safe output reuse, keyed task/output transactions, collection flush scopes and runtime-sized row-local scalar state/effects/cleanup and once-per-generation setup are qualified foundations. Ordered/nested row lifecycle and keyed async row Programs with coherent member-argument replacement, Loading, refresh, scoped Errored/retry and cancellation are bounded increments. Async-row derived memos/effects, scalar cleanup and once-per-generation successful-content setup now compose. Named/event lifecycle also composes with pending rows, preserving capacity and sibling progress. Direct latest controls and readonly scalar forwarding now preserve ordinary coherent content. Direct rendered pending status follows source/result/memo identities through readonly props. Static downstream refreshes retain in-flight upstream work, and input edits preserve independent pending refreshes. Wider ownership, event/boundary status, general latest consumers and async/store transactions remain open.");
    add("core", "Async and reactivity", "B004", "Async functions support typed locals, else-if chains, checked integer division/modulo, nominal enums, owned values, saved loops and owner-specific continuations. General iterators, dynamic ownership, fairness and recovery remain open.");
    add("core", "Async and reactivity", "B005", "Show works inside Loading/Errored/Reveal with retained views and hide/reopen; Loading accepts pure static fallback components with literal props and caller-resolved static Children forwarding. Dynamic lists, fallback escalation and broader reset controls remain open.");
    add("core", "Async and reactivity", "B006", "Synchronous selected masks survive unary/eager operators and lazy boolean RHS paths; untracked selectors and live prop/context reads now retain safe conservative dependencies. Static async branches accept synchronous memo selectors; general dynamic graphs and ownership remain open.");
    add("core", "Async and reactivity", "B007", "Parent-scoped task/output membership and two-view private applications preserve shared root state, fresh local remounts and generation-safe cleanup. Job-free synchronous owners now support scalar callbacks, explicit flush, static Children, selected effects, scalar cleanup and independent prop seeds. A private single-root CLI build resumes the same job-free owner from native SSR. Public profile selection and general child task and stream ownership remain open.");
    add("core", "Async and reactivity", "B008", "Private single-owner async views support scalar/bounded UTF-8 helper effects and synchronous scalar-handle cleanup after coherent DOM publication. Richer captures, asynchronous cleanup and dynamic effect lifetimes remain open.");
    add("core", "Async and reactivity", "B047", "Bounded scalar/tuple stream operators and the native wake bridge exist; richer payload ownership, broader transforms and automatic host/component wiring remain open.");
    add("core", "Async and reactivity", "B051", "Diagnose runtime dependency cycles and verify bounded task admission.");
    add("core", "Async and reactivity", "B052", "Add richer typed failures, local recovery and per-item outcomes.");
    add("core", "Build tools and editor", "B308", "Add diagnostic source excerpts and offline repair guides.");
    add("core", "Compiler and editor", "B345", "Fix unsigned typing in generated conditional dependency masks.");
    add("core", "Compiler and editor", "B084", "Compiler cards and source-backed type feedback cover selected props, record members, writes and invalid calls. Dotted imports have embedded M018/M019 repairs. Action mismatches, async boundary declarations, resource ownership errors and direct collection expressions point to authored source. Broader recovery and linting remain open.");
    add("core", "Compiler and editor", "B312", "Compiler-backed navigation covers selected components, helpers, nominal types, scalar bindings and inherited values. Checked scalar signals and immutable lets also support same-document references. VS Code cancels pending analysis when GSX documents change, open or close. General recovery, workspace indexing and rename remain open.");
    add("core", "DOM, forms and actions", "B012", "Controlled number inputs now preserve owned strings in default/private async views with native constraints; dynamic options, multi-select, form data and broader ownership remain open.");
    add("core", "DOM, forms and actions", "B014", "Queued integer, boolean and bounded UTF-8 proposals work in the single-busy action lane. Automatic rollback, optimistic-versus-confirmed policy, concurrent and out-of-order settlement, and read revalidation remain open.");
    add("core", "Data and mutations", "B305", "Support enums in typed server calls.");
    add("core", "Language safety and tooling", "B015", "Attributed adaptations and full Learn/source-package alignment have bounded evidence; broader profile and official-example coverage remains.");
    add("core", "Language safety and tooling", "B050", "Nominal resource contracts support shared adapter dispatch and non-consuming typed inspection. General borrowing, transfer, asynchronous cleanup and rollback remain open.");
    // Checked entries stay in the typed catalog so completed-history generation
    // can verify their status against the canonical burndown without publishing
    // them as pending roadmap work.
    add("framework", "Server runtime and I/O", "B061", "Native admission timeout handling.");
    add("framework", "Developer workflow", "B230", "Selected-entry build checking.");
    add("extensions", "Search", "B232", "Content-verified static search reuse.");
    add("core", "Async and reactivity", "B237", "Program-specific async frame sizing.");
    add("performance", "Optimization", "B240", "Bulk HTML escaping and output assembly.");
    add("core", "Server runtime and I/O", "B026", "Mixed-load checks cover bounded progress and disconnect cleanup; adversarial fairness, tail latency and broader backpressure evidence remain open.");
    add("core", "Shared modules", "B099", "Private async views and non-streaming server-function views can import GSX components. General package visibility, layout imports and broader profile integration remain open.");
    add("core", "Values, collections and composition", "B009", "Owned text, enums and records work in selected native/Wasm profiles; optional signal, component-let and async-local annotations preserve nominal identity and ownership. General collections, richer values and variable-size state remain open.");
    add("core", "Values, collections and composition", "B010", "Bounded keyed lists support computed/nested-record keys, static empty views, budget-selected nested families, up to four ownership depths and declared record-list fields. Retention and parent-qualified generations remain bounded by 63 fields/16 groups; general dynamic, async and runtime-sized resumable nesting remain open.");
    add("core", "Values, collections and composition", "B011", "Job-free conditional and private async views check integer and boolean ancestor props, including hidden branches. Inherited async results follow their source's publication. Static refs and list props forward through components. Dynamic refs and context in server-function, streaming and runtime collection profiles remain open.");
    add("core", "Values, collections and composition", "B013", "Readonly selections work in default and synchronous runtime collection profiles. Default eager formulas and boolean-gated direct record-list reads share named-index recovery. Simple record field memos skip sibling-only edits. Complex lazy and computed indices, general store graphs, writable lenses and async projection ownership remain open.");
    add("framework", "Content and styling", "B092", "A private single-root preview checks, serves and hot-reloads same-file CSS while preserving live state. Public authoring and filesystem-site support remain open.");
    add("framework", "Content and styling", "B098", "Expand typed Markdown collections and content layouts.");
    add("framework", "Content and styling", "B100", "Extend working static export with dynamic parameter enumeration, regeneration and general host integration.");
    add("framework", "Content and styling", "B119", "Add component-rich Markdown pages.");
    add("framework", "DOM, forms and actions", "B105", "Finish confirmed mutations and optimistic updates.");
    add("framework", "Deployment targets", "B027", "Verified static-only exports can be packaged for Cloudflare Static Assets. Packaging application server routes, storage and auth bindings, and broader server operations remain open.");
    add("framework", "Developer workflow", "B331", "Provide dependency-aware website watching and fast page refreshes.");
    add("framework", "Developer workflow", "B332", "Add native project watch mode for routed and minimal apps.");
    add("framework", "Developer workflow", "B045", "Broaden incremental builds and dependency invalidation.", true);
    add("framework", "Developer workflow", "B082", "Current-directory workflows and structured checks, including filesystem sites, are implemented. Fresh SDK/public installation, updates and declared-platform qualification remain.");
    add("framework", "Developer workflow", "B346", "Support optional Pixi environments with a pinned SDK and native build dependencies for app developers.");
    add("framework", "Developer workflow", "B120", "Extend state-preserving reload beyond scalar roots and CSS.");
    add("framework", "Documentation and examples", "B001", "Full Learn hierarchy and source-backed local packages qualified; broader executable associations and installed example creation remain.");
    add("framework", "Documentation and examples", "B096", "Extend Source navigation across referenced modules and layouts.");
    add("framework", "Documentation and examples", "B325", "Link API and command mentions to reference pages with compact styled links.");
    add("framework", "Documentation and examples", "B104", "Document new capabilities alongside their implementation.");
    add("framework", "Documentation and examples", "B373", "Review and organize current architecture explanations for a curated website section.");
    add("framework", "Rendering and activation", "B018", "Broaden automatic route/page code splitting. One async-view module now retains shared state across two imported views; filesystem grouping and URL navigation remain open.", true);
    add("framework", "Rendering and activation", "B019", "Support variable-sized resumable state.");
    add("framework", "Rendering and activation", "B020", "Bounded streaming SSR supports Loading slots, static Reveal groups and single-packet static leaves. General streaming composition and async client handoff remain open.");
    add("framework", "Rendering and activation", "B021", "Broaden event handling before activation.");
    add("framework", "Routing and navigation", "B351", "Configure typed routes in code through the same canonical model as filesystem discovery.");
    add("framework", "Routing and navigation", "B348", "Typed query records are implemented. Generate route destinations, check internal links, and connect route fields to navigation.");
    add("framework", "Routing and navigation", "B017", "Complete routing, navigation and typed route integration.");
    add("framework", "Server functions and codecs", "B016", "Flat-record RPC requests/results and two independent server Errored scopes are qualified bounded slices; typed errors, authorization adapters, nested error trees and production transport remain.");
    add("framework", "Server runtime and I/O", "B023", "Complete production HTTP framing, connections and limits.");
    add("framework", "Server runtime and I/O", "B024", "Broaden outbound HTTP, TLS, pooling and timeouts.");
    add("framework", "Server runtime and I/O", "B371", "Native single-root apps and built-in filesystem sites can use independent workers with owner-local gzip and deflate. Custom hosts, development watch, shared DB/auth providers and scaling measurements remain open.");
    add("extensions", "Authentication", "B168", "Expand login providers and account lifecycle support.");
    add("extensions", "Authentication", "B169", "Connect authenticated requests to normal application workflows.");
    add("extensions", "Authentication", "B170", "Add durable auth storage and review security policy.");
    add("extensions", "Authentication", "B173", "Extend trusted auth context across server calls and actions.");
    add("extensions", "Internationalization", "B164", "Add locale-aware variants, plurals and formatting.");
    add("extensions", "Internationalization", "B165", "Integrate locale changes with requests, routes and signals.");
    add("extensions", "Internationalization", "B166", "Complete catalog tooling and locale delivery.");
    add("extensions", "ORM and data access", "B025", "Complete typed database writes, transactions and migrations.");
    add("extensions", "ORM and data access", "B304", "Add typed database update and delete operations.");
    add("extensions", "Package integration", "B093", "Define supported batteries-included application defaults.");
    add("extensions", "Package integration", "B106", "Finish ecosystem integration choices.");
    add("extensions", "Package integration", "B110", "Expose optional packages through Goose build integrations.");
    add("extensions", "Scaffolding and CLI packages", "B295", "Expand optional starter extensions beyond the UI Button overlay.");
    add("extensions", "Scaffolding and CLI packages", "B296", "Broaden CLI prompt widgets and validation.");
    add("extensions", "Scaffolding and CLI packages", "B303", "Implement native text, confirm and select prompts.");
    add("extensions", "Scaffolding and CLI packages", "B309", "Qualify the optional UI Button starter extension.");
    add("extensions", "Search", "B109", "Add the website search interface to the static search package.");
    add("extensions", "Website and branding", "B089", "The landing page illustrates dependency-ordered async calls, streaming, coherent updates, stale row replies, and a real compiler repair loop. Feature cards link to Learn, and the signal comparison can be replayed. Finish visual, accessibility and performance review.");
    add("extensions", "Website and branding", "B090", "Finalize the logo, mascot and visual identity.");
    add("performance", "Backend and full-stack benchmarks", "B252", "Establish comparable full-stack workloads and correctness gates.");
    add("performance", "Backend and full-stack benchmarks", "B253", "Add backend/SSR/streaming adapters in benchmark forks.");
    add("performance", "Backend and full-stack benchmarks", "B255", "Publish validated backend and browser comparison results.");
    add("performance", "Backend and full-stack benchmarks", "B353", "Compare Cloudflare isolate code and memory footprints for Gandr Wasm and SolidStart JavaScript.");
    add("performance", "Browser benchmarks", "B063", "Extend startup, memory and delivery benchmark coverage.");
    add("performance", "Browser benchmarks", "B144", "Add four browser comparators when a quiet-machine run is available.");
    add("performance", "Browser benchmarks", "B254", "Prepare the upstream browser benchmark adapter and fresh run.");
    add("performance", "Compiler build optimizations", "B326", "Compile independent pages in bounded parallel processes.");
    add("performance", "Compiler build optimizations", "B327", "Build the compiler executable with optimization while preserving its checks.");
    add("performance", "Build speed", "B335", "Contributor checks skip unrelated setup. Native discovery retries when startup overlaps a newer export. On-demand navigation keeps the current page visible under a dim spinner. Broader fingerprint reuse and narrower build dependencies remain open.");
    add("performance", "Build speed", "B336", "Track the exact native-host dependency closure to avoid unrelated relinks.");
    add("performance", "Build speed", "B337", "Feature and roadmap catalogs travel with their checked route Source snapshots. Continue separating the remaining Source data from stable native host code.");
    add("performance", "Build speed", "B338", "Filesystem watch wakes open tabs on file notifications and reloads after publication. Cold page-library compilation cost remains open.");
    add("performance", "Build speed", "B339", "Bound obsolete development modules, Wasm and source artifacts on disk.");
    add("performance", "Build speed", "B340", "Measure and extend resident parsing, memory bounds and compiler scheduling.");
    add("performance", "Build speed", "B341", "Evaluate persistent native modules for the minimal root profile.");
    add("performance", "Build speed", "B334", "Measure checked application release builds with -O2 versus -O3.");
    add("performance", "Build speed", "B032", "Measure build speed and iteration costs.");
    add("performance", "Optimization", "B029", "Compare per-route, grouped and app-wide browser Wasm delivery.");
    add("performance", "Optimization", "B246", "Measure and optimize async frames, temporaries and copies.");
    add("performance", "Optimization", "B247", "Audit native backend performance on representative apps.");
    add("performance", "Native server delivery", "B362", "Native gathered writes copy only an unsent suffix. Filesystem public and route Wasm assets skip intermediate response buffers; watch verifies one native renderer for the head and body of each request. Compiler fragment arrays and measured gains remain open.");
    add("performance", "Native server delivery", "B370", "Per-worker live renders reuse document and state buffers. Static export compresses the rendered bytes directly. Broader frame sizing and aggregate memory measurements remain open.");
    add("performance", "Native server libraries", "B356", "Evaluate Zstandard against existing HTTP compression.");
    add("performance", "Native server libraries", "B357", "Compare pico with Gandr/other Goose parsers, the original C parser and llhttp under matching policy.");
    add("performance", "Native server libraries", "B358", "Evaluate simdutf against Goose text and Base64 primitives.");
    add("performance", "Native server libraries", "B359", "Deferred to the optimization release. The Goose scanner, local patch and native/Wasm evidence are retained; production still uses goose-url. Short-input tradeoffs, host wiring and adoption review remain open; no full Ada/WHATWG port is implemented.");
    add("performance", "Native toolchain", "B360", "Source-linked native Goose/Gandr prototypes, result/function reuse, matched build comparisons and incremental contributor bootstraps pass. Routed-app and SDK/all-profile qualification plus deeper dependency parse reuse remain; production toolchain selection is unchanged.");
    add("one", "Accessibility", "B086", "Verify accessibility and progressive enhancement.");
    add("one", "Compatibility and releases", "B085", "Local SDK/readiness evidence and verified local example import work; selected Learn preparation preserves numbering. Git descriptors, release/channel policy, private reporting and broader CI remain open.");
    add("one", "Language safety", "B349", "Review string-based contracts for generated types, validated values and compiler checks.");
    add("one", "Memory safety and conformance", "B030", "Audit memory safety and language conformance.");
    add("one", "Platform support", "B031", "Define and verify the supported browser/platform matrix.");
    add("one", "Reference application", "B022", "The separate Dashboard sample shows reactive charts backed by server calls. Add a persistent backend to the ToDo sample.");
    add("one", "Reliability and hardening", "B028", "Complete production failure, load and reliability validation.");
    add("one", "Reliability and hardening", "B150", "Harden edge cases after the functional proof of concept.");
    add("one", "Security", "B083", "Complete application security and authorization integration.");
    add("proposals", "Caching and Wasm delivery", "B034", "Revisit shared request and rendered-output caching.", true);
    add("proposals", "Caching and Wasm delivery", "B035", "Evaluate shared Wasm libraries and island splitting.", true);
    add("proposals", "Caching and Wasm delivery", "B114", "Validated prerendered identity/gzip responses now reuse stored bytes with representation ETags. Component caching, Brotli variants and compressed-fragment composition remain planned.", true);
    add("proposals", "Developer and server tools", "B094", "Evaluate an editable browser/server compiler playground.");
    add("proposals", "Developer and server tools", "B115", "Evaluate extracting the native server into a reusable package.");
    add("proposals", "Language and authoring", "B036", "Reconsider Svelte-style templates.");
    add("proposals", "Language and authoring", "B037", "Evaluate UTF-16 and alternative string representations.");
    add("proposals", "Language and authoring", "B118", "Discuss a fluent HTML/component builder API.");
    add("proposals", "Async function design", "B261", "Explore function specialization and body rewriting for unresolved async parameters.");
    add("later", "Editor distribution", "B317", "Discuss Marketplace/Open VSX publishing, signing and cross-platform tool discovery.");
    add("later", "After-launch Goose integration", "B201", "Propose Goose package support for binary tool installation.");
    add("later", "Upstream coordination", "B343", "Review dependency issues, contribute fixes and retire local workarounds.");
    add("later", "Upstream coordination", "B344", "Evaluate pinned source-built toolchains with small versioned patch series.");
    add("later", "After-launch library reviews", "B299", "Reevaluate community HTTP hosting.");
    add("later", "After-launch library reviews", "B300", "Reevaluate the community Markdown parser.");
    add("later", "After-launch library reviews", "B301", "Reevaluate development file watching.");
    add("later", "After-launch library reviews", "B302", "Reevaluate build subprocess execution.");
    add("later", "Language and authoring", "B033", "Evaluate agent authoring and framework comparisons.", true);
    add("later", "Language and authoring", "B053", "Review adopted and deferred Par ideas against app evidence.");
    add("later", "Native toolchain", "B248", "Compare debug and release native build configurations.", true);
    add("later", "Native toolchain", "B249", "Compare GCC and Clang on representative generated code.", true);
    add("later", "Contributor tooling", "B322", "Evaluate isolated contributor workspaces and coordinator integration.");
    add("later", "Native toolchain", "B250", "Investigate remaining bounds-check and loop optimizations.", true);
    add("later", "Native toolchain", "B251", "Evaluate optional profile-guided release optimization.", true);
    add("later", "Text processing and SIMD", "B241", "Evaluate compiler-generated typed JSON serialization.", true);
    add("later", "Text processing and SIMD", "B242", "Low priority: retain Goose JSON; revisit useful stdlib improvements later.", true);
    add("later", "Text processing and SIMD", "B243", "Investigate portable scanning and Wasm SIMD support.", true);
    add("later", "Text processing and SIMD", "B244", "Measure serialization/SSR changes and upstream reuse.", true);
    add("later", "Text processing and SIMD", "B245", "Measure browser SIMD size before adding configuration.", true);
    add("later", "Text processing and SIMD", "B285", "Review reusable HTML escaping for upstream Goose.", true);
    // These are completed records, selected explicitly so the benchmark history
    // cannot accidentally turn every checked roadmap entry into a performance claim.
    history("B061", "Native admission now expires silent preconnections without extending request deadlines.", "https://github.com/tobytraylor/gandr/blob/main/docs/design/server-architecture.md#execution-model", "https://github.com/tobytraylor/gandr/blob/main/docs/design/benchmark-improvement-history.md#b061--native-preconnection-admission");
    history("B230", "The selected Goose build entry is checked without replacing prior output on failure.", "https://github.com/tobytraylor/gandr/blob/main/docs/design/incremental-builds.md#compiler-bootstrap-coordination", "https://github.com/tobytraylor/gandr/blob/main/docs/design/benchmark-improvement-history.md#b230--selected-entry-build-checking");
    history("B232", "Static search outputs reuse content-verified inputs and preserve unchanged artifacts.", "https://github.com/tobytraylor/gandr/blob/main/docs/design/build-integrations.md#initial-search-behavior", "https://github.com/tobytraylor/gandr/blob/main/docs/design/benchmark-improvement-history.md#b232--content-verified-static-search-reuse");
    history("B237", "Generated async frames use program-specific bounds to reduce temporary storage and copies.", "https://github.com/tobytraylor/gandr/blob/main/docs/design/async-frame-layout.md", "https://github.com/tobytraylor/gandr/blob/main/docs/design/benchmark-improvement-history.md#b237--right-sized-async-frames");
    history("B240", "HTML output assembly copies unchanged spans in bulk while retaining context-specific escaping.", "https://github.com/tobytraylor/gandr/blob/main/docs/design/text-processing.md#implemented-bulk-span-slice--december16", "https://github.com/tobytraylor/gandr/blob/main/docs/design/benchmark-improvement-history.md#b240--bulk-html-escaping-and-output-assembly");
}
