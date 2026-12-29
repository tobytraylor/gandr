// Authoring source for the website's capability examples. No copied code snippets.
namespace example_catalog;
import std;
import common from "../../packages/compiler";

struct Entry {
    slug:    gs::Text, component: gs::Text, title: gs::Text, group: gs::Text,
    source:  gs::Text, preview: gs::Text, summary: gs::Text, limits: gs::Text, capability: gs::Text,
    chapter: gs::Text                     = gs::Text {}, chapter_order: i64 = 0,
    section: gs::Text, download: gs::Text = gs::Text {},
    credit:  gs::Text                     = gs::Text {},
    output:  gs::Text                     = gs::Text {},
    project: gs::Text                     = gs::Text {},
    suite:   gs::Text                     = gs::Text {},
    receipt: gs::Text                     = gs::Text {}, target: gs::Text = gs::Text {}, profile: gs::Text = gs::Text {},
    files:   gs::Text[16]                 = [gs::Text {}; 16], file_count: i64 = 0,
}
fn add_sample(slug: const u8[:], component: const u8[:], title: const u8[:], group: const u8[:],
       source: const u8[:], preview: const u8[:], summary: const u8[:], limits: const u8[:], capability: const u8[:], output: const u8[:] = "", project: const u8[:] = "", suite: const u8[:] = "", receipt: const u8[:] = "", target: const u8[:] = "", profile: const u8[:] = "") {
    add(slug, component, title, group, source, preview, summary, limits, capability, output, project, suite, receipt, target, profile);
    entries[entries.len - 1].section = gs::store("samples");
}
var entries: Entry[>..] = [];
fn add(slug: const u8[:], component: const u8[:], title: const u8[:], group: const u8[:],
       source: const u8[:], preview: const u8[:], summary: const u8[:], limits: const u8[:], capability: const u8[:], output: const u8[:] = "", project: const u8[:] = "", suite: const u8[:] = "", receipt: const u8[:] = "", target: const u8[:] = "", profile: const u8[:] = "") {
    entries.push(Entry { slug: gs::store(slug), component: gs::store(component), title: gs::store(title),
        group: gs::store(group), source: gs::store(source), preview: gs::store(preview),
        summary: gs::store(summary), limits: gs::store(limits), capability: gs::store(capability), section: gs::store("examples"), output: gs::store(output), project: gs::store(project), suite: gs::store(suite), receipt: gs::store(receipt), target: gs::store(target), profile: gs::store(profile) });
}
// Supporting sources stay addressable for guides/tests but share one teaching page.
fn chapter(owner: const u8[:], title: const u8[:], summary: const u8[:], members: const gs::Text[:]) {
    var found = false;
    for entry, i in entries {
        if gs::eq(entry.slug, owner) { entries[i].title = gs::store(title); entries[i].summary = gs::store(summary); found = true; }
    }
    if !found { gs::fail("missing example chapter owner"); }
    for member, step in members {
        var matched = false;
        for entry, i in entries {
            if gs::same(entry.slug, member) {
                if entry.chapter.len > 0 || gs::eq(entry.slug, owner) { gs::fail("duplicate or recursive example chapter"); }
                entries[i].chapter = gs::store(owner); entries[i].chapter_order = step; matched = true;
            }
        }
        if !matched { gs::fail("missing supporting example source"); }
    }
}
fn load() {
    add("goose-basics", "ExampleGooseBasics", "Goose values and functions", "Goose foundations",
        "website/snippets/GooseBasics.goose", "",
        "Start with ordinary Goose functions, typed parameters, let bindings and mutable var bindings before learning Gandr signals.",
        "Native example adapted from Goose by example, with upstream credit in the documentation. This exact source is compiled and run during the site build; its verified output is shown under Getting started with Goose in /docs. No browser app preview is supplied.", "B091, B001", "doc-goose-basics");
    entries[entries.len - 1].credit = gs::store("https://aardappel.github.io/goose/docs/tutorial.html");
    add("goose-inline", "ExampleGooseInline", "Goose scope errors at compile time", "Goose foundations",
        "website/snippets/GooseInline.goose", "",
        "Use a value inside its block, then see the compiler reject a reference after that block ends.",
        "Deliberately invalid ordinary Goose, adapted from its tutorial. The documentation checker verifies the out-of-scope diagnostic. The whole program is rejected before execution and has no runtime output.", "B091, B001");
    entries[entries.len - 1].credit = gs::store("https://aardappel.github.io/goose/docs/tutorial.html");
    add("goose-references", "ExampleGooseReferences", "Goose references and growth", "Goose foundations",
        "website/snippets/GooseReferences.goose", "",
        "Retain a typed reference to an element while its growable array receives more records.",
        "Ordinary Goose native example with source-backed verified output in /docs. Adapted from Goose by example; no manual lifetime annotations are needed. This does not expand Gandr's current bounded GSX parser or store API.", "B091, B001", "doc-goose-references");
    entries[entries.len - 1].credit = gs::store("https://aardappel.github.io/goose/docs/tutorial.html");
    add("goose-records", "ExampleGooseRecords", "Goose records and enums", "Goose foundations",
        "website/snippets/GooseRecords.goose", "",
        "Group typed fields and choose from a fieldless enum in an ordinary Goose program.",
        "Original native Goose example with exact verified terminal output. Its bounded byte-array field is ordinary Goose, not the GSX string type.", "B091, B001", "doc-goose-records");
    entries[entries.len - 1].credit = gs::store("https://aardappel.github.io/goose/docs/tutorial.html");
    add("goose-blocks", "ExampleGooseBlocks", "Goose function blocks", "Goose foundations",
        "website/snippets/GooseBlocks.goose", "",
        "Pass a compile-time function block and return from the enclosing function.",
        "Original native Goose example with exact verified terminal output. It illustrates ordinary Goose trailing blocks rather than adding general callbacks to the GSX profile.", "B091, B001", "doc-goose-blocks");
    entries[entries.len - 1].credit = gs::store("https://aardappel.github.io/goose/docs/tutorial.html");
    add("goose-results", "ExampleGooseResults", "Goose owned text results", "Goose foundations",
        "website/snippets/GooseResults.goose", "",
        "Build and return an owned text buffer through an ordinary Goose function.",
        "Original native Goose example with exact verified terminal output. The compiler manages the returned storage; this does not make arbitrary growable arrays valid GSX signal values.", "B091, B001", "doc-goose-results");
    entries[entries.len - 1].credit = gs::store("https://aardappel.github.io/goose/docs/tutorial.html");
    add("cli-prompts", "ExampleCliPrompts", "Native CLI questions", "Optional extensions",
        "extensions/prompts/examples/Basic.goose", "",
        "Ask typed text, confirmation and single-select questions with a deterministic test backend.",
        "Native Goose package. init_native selects flushed stdin/stdout input; the shown program uses fixture bytes for reproducible terminal output. No browser terminal preview or raw-mode TUI.", "B303", "doc-prompts-basic");
    add("typed-query", "ExampleTypedQuery", "Typed URL query values", "Routing",
        "examples/routing/query/Basic.goose", "",
        "Read typed query values and replace owned keys while retaining unrelated parameters.",
        "Shared native/Wasm codec built on goose-url and goose-text. The exact native example output is verified; automatic URL/signal/history synchronization remains separate.", "B306", "doc-router-query");
    add("database-mutations", "ExampleDatabaseMutations", "Typed database mutations", "Optional extensions",
        "extensions/db/async/MutationExample.goose", "",
        "Update and delete rows through the generated database API and its bounded async worker.",
        "Native SQLite CLI example. finish waits for tasks in this standalone tool; request handlers instead return to their event loop and service/read tasks without blocking.", "B304", "doc-database-mutations");
    add("transitive-helpers", "ExampleTransitiveHelpers", "Transitive Goose helpers", "Composition",
        "examples/modules/transitive/App.gsx", "",
        "A signal drives a helper that calls another relative Goose package.",
        "Source-backed native/Wasm proof in tests/module_transitive.py. A checked portable closure records every input; native capabilities, mutable globals and general package imports are rejected. This explorer entry is code-only.", "B307", "", "examples/modules/transitive", "tests/module_transitive.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("App.gsx");
    entries[entries.len - 1].files[1] = gs::store("helpers/math.goose");
    entries[entries.len - 1].files[2] = gs::store("helpers/detail/detail.goose");
    add("server-enums", "ExampleServerEnums", "Typed enum server calls", "Async and data",
        "examples/server_enums/Component.gsx", "",
        "Use the same imported fieldless enum in component state, async functions and server-call signatures.",
        "Bounded async-view/server-function profile. Declared enum members participate in endpoint identity and strict decoding. Focused native/Wasm proof; no live browser/RPC preview is supplied here.", "B305", "", "examples/server_enums", "tests/server_enums.py");
    entries[entries.len - 1].file_count = 4;
    entries[entries.len - 1].files[0] = gs::store("Component.gsx");
    entries[entries.len - 1].files[1] = gs::store("Functions.gsx");
    entries[entries.len - 1].files[2] = gs::store("Server.gsx");
    entries[entries.len - 1].files[3] = gs::store("messages.goose");
    add("prerender", "ExampleRoutePrerender", "Static and server routes", "Developer tools",
        "examples/routing/prerender/build.goose", "",
        "Select prerender URLs in an ordinary Goose build configuration; other routes remain server rendered.",
        "Code-only filesystem-site configuration. Use it as build.goose in a filesystem-site starter; native render-call and mixed-export proofs run in tests/route_prerender.py. No browser preview for the build command.", "B100, B313", "", "", "tests/route_prerender.py");
    add("public-assets", "ExamplePublicAssets", "Public files in a filesystem site", "Routing",
        "examples/routing/public-assets/build.goose", "",
        "Capture a public directory during the build, serve its files through the native host and include the same bytes in static export.",
        "A complete bounded filesystem-site fixture, checked by its native build and HTTP/export tests. This code view shows the build, route and public inputs; run the project locally for its interface. URL-safe ASCII paths, 128 files, 256 KiB per file and 4 MiB total; no request-time directory mounts or deployment adapter.", "B100", "", "examples/routing/public-assets", "tests/site_public_assets.py");
    entries[entries.len - 1].file_count = 4;
    entries[entries.len - 1].files[0] = gs::store("build.goose");
    entries[entries.len - 1].files[1] = gs::store("routes/index.gsx");
    entries[entries.len - 1].files[2] = gs::store("public/hello.txt");
    entries[entries.len - 1].files[3] = gs::store("public/assets/icon.svg");
    add("language-server", "ExampleLanguageServer", "Editor diagnostics", "Developer tools",
        "examples/tooling/lsp/Invalid.gsx", "",
        "Rejected and corrected components plus repeated component/helper calls for compiler-owned editor navigation.",
        "Code-only editor example. Invalid.gsx intentionally reports an unknown component; Correct.gsx compiles. References.gsx supplies paired/self-closing Card tags and repeated helpers::adjust calls; references include paired closing names. Records.gsx uses imported/local record constructors, annotations and compiler-resolved member reads with field completion, hover/definition, component binding outlines and imported-helper parameter hints. Native stdio and thin editor checks cover constructor field candidates, UTF-16 edits and server privacy. UnknownRecord.gsx demonstrates M004, and DuplicateTypes.gsx plus duplicate/duplicate.goose demonstrate M012. Checked member reads support field references in the current document. Constructor/draft field references, rename, workspace indexing and a browser editor remain outside this slice.", "B312, B314, B084", "", "examples/tooling/lsp", "tests/lsp_references.py");
    entries[entries.len - 1].file_count = 8;
    entries[entries.len - 1].files[0] = gs::store("Invalid.gsx");
    entries[entries.len - 1].files[1] = gs::store("Correct.gsx");
    entries[entries.len - 1].files[2] = gs::store("References.gsx");
    entries[entries.len - 1].files[3] = gs::store("helpers/helpers.goose");
    entries[entries.len - 1].files[4] = gs::store("Records.gsx");
    entries[entries.len - 1].files[5] = gs::store("UnknownRecord.gsx");
    entries[entries.len - 1].files[6] = gs::store("DuplicateTypes.gsx");
    entries[entries.len - 1].files[7] = gs::store("duplicate/duplicate.goose");
    add("imported-record-diagnostics", "ExampleImportedRecordDiagnostics", "Imported record diagnostics and repairs", "Developer tools",
        "examples/tooling/imported-record-diagnostics/BadText.gsx", "",
        "Read a rejected fixed-array field and empty record beside a corrected bounded UTF-8 helper.",
        "Code-only diagnostic examples. M009 requires supported imported field types and literal bounded text capacities; M010 rejects empty imported records. The focused native/Wasm correction and JSON rejection checks cover Unicode, helper-file provenance, offline repair links and preservation of prior output. This does not widen the supported value profiles or provide a browser editor.", "B084, B308", "", "examples/tooling/imported-record-diagnostics", "tests/imported_record_diagnostic_guides.py");
    entries[entries.len - 1].file_count = 6;
    entries[entries.len - 1].files[0] = gs::store("BadText.gsx");
    entries[entries.len - 1].files[1] = gs::store("bad-text/bad_text.goose");
    entries[entries.len - 1].files[2] = gs::store("Empty.gsx");
    entries[entries.len - 1].files[3] = gs::store("empty/empty.goose");
    entries[entries.len - 1].files[4] = gs::store("Correct.gsx");
    entries[entries.len - 1].files[5] = gs::store("profiles/profiles.goose");
    add("import-boundaries", "ExampleImportBoundaries", "Portable helper boundaries", "Developer tools",
        "examples/tooling/import-boundaries/Wide.gsx", "",
        "Repair an imported record's direct field count and replace an illustrative extern with ordinary portable Goose.",
        "Code-only M011/M013 diagnostic examples. The corrected default synchronous helper groups nine scalar values into two nested records and computes the same result in native and Wasm. Exact helper locations, repair links and retained output are checked. The standalone async expanded-leaf bound remains separate; no native host binding, async codec or new type admission is added.", "B084, B308", "", "examples/tooling/import-boundaries", "tests/imported_helper_boundary_guides.py");
    entries[entries.len - 1].file_count = 6;
    entries[entries.len - 1].files[0] = gs::store("Wide.gsx");
    entries[entries.len - 1].files[1] = gs::store("wide/wide.goose");
    entries[entries.len - 1].files[2] = gs::store("Extern.gsx");
    entries[entries.len - 1].files[3] = gs::store("ffi/ffi.goose");
    entries[entries.len - 1].files[4] = gs::store("Correct.gsx");
    entries[entries.len - 1].files[5] = gs::store("portable/portable.goose");
    add("module-packages", "ExampleModulePackages", "Helper package diagnostics", "Developer tools",
        "examples/tooling/module-packages/Namespace.gsx", "",
        "Align a helper namespace with its import alias and keep unnecessary native build metadata out of a portable helper.",
        "Code-only M016/M017 diagnostics and repairs. Corrected native/Wasm output, helper-token provenance, missing-namespace insertion locations, repeated namespace rejection, actual guide contexts and retained output are checked. A separate native control accepts the empty build sidecar; the portable scanner still rejects its presence. No native binding or new package admission is introduced.", "B084, B308", "", "examples/tooling/module-packages", "tests/imported_module_package_guides.py");
    entries[entries.len - 1].file_count = 9;
    entries[entries.len - 1].files[0] = gs::store("Namespace.gsx");
    entries[entries.len - 1].files[1] = gs::store("named/named.goose");
    entries[entries.len - 1].files[2] = gs::store("Sidecar.gsx");
    entries[entries.len - 1].files[3] = gs::store("sidecar/sidecar.goose");
    entries[entries.len - 1].files[4] = gs::store("sidecar/sidecar.build");
    entries[entries.len - 1].files[5] = gs::store("Correct.gsx");
    entries[entries.len - 1].files[6] = gs::store("portable/portable.goose");
    entries[entries.len - 1].files[7] = gs::store("RepeatedNamespace.gsx");
    entries[entries.len - 1].files[8] = gs::store("repeated/repeated.goose");
    add("helper-body-literals", "ExampleHelperBodyLiterals", "Quoted helper data and body diagnostics", "Developer tools",
        "examples/tooling/helper-literals/Labels.gsx", "",
        "Keep quoted capability names, braces and EOF markers as data inside portable Goose helpers.",
        "Code-only default and standalone async sources. Native/Wasm checks cover owned Unicode labels, nested blocks/comments and two awaits; real capability tokens and truncated functions retain M006/M005 rejection, offline guidance and last-valid output. No new native capability or application syntax is added.", "B084, B099", "", "examples", "tests/imported_helper_body_literals.py");
    entries[entries.len - 1].file_count = 9;
    entries[entries.len - 1].files[0] = gs::store("tooling/helper-literals/Labels.gsx");
    entries[entries.len - 1].files[1] = gs::store("tooling/helper-literals/helpers/helpers.goose");
    entries[entries.len - 1].files[2] = gs::store("tooling/helper-literals/Async.gsx");
    entries[entries.len - 1].files[3] = gs::store("tooling/helper-literals/scalar/scalar.goose");
    entries[entries.len - 1].files[4] = gs::store("tooling/helper-literals/capability/capability.goose");
    entries[entries.len - 1].files[5] = gs::store("tooling/helper-literals/unterminated/unterminated.goose");
    entries[entries.len - 1].files[6] = gs::store("async/capabilities.goose");
    entries[entries.len - 1].files[7] = gs::store("tooling/helper-literals/UnterminatedComment.gsx");
    entries[entries.len - 1].files[8] = gs::store("tooling/helper-literals/unfinished/unfinished.goose");
    add("text-signatures", "ExampleTextSignatures", "Imported text signature repairs", "Developer tools",
        "examples/tooling/text-signatures/Borrowed.gsx", "",
        "Compare borrowed text results and mutable parameters with the supported borrowed-input, owned-output helper.",
        "Code-only M001/M002 repairs. Corrected default native/Wasm output preserves Unicode and HTML escaping; rejected signatures retain helper-token locations, offline guidance and prior output bytes. The actual guide fences are checked with matching imports. These are Gandr bridge restrictions, not universal Goose type rules; profile and text-capacity bounds remain unchanged.", "B084, B308", "", "examples/tooling/text-signatures", "tests/imported_text_signature_guides.py");
    entries[entries.len - 1].file_count = 6;
    entries[entries.len - 1].files[0] = gs::store("Borrowed.gsx");
    entries[entries.len - 1].files[1] = gs::store("borrowed/borrowed.goose");
    entries[entries.len - 1].files[2] = gs::store("Mutable.gsx");
    entries[entries.len - 1].files[3] = gs::store("mutable/mutable.goose");
    entries[entries.len - 1].files[4] = gs::store("Correct.gsx");
    entries[entries.len - 1].files[5] = gs::store("helpers/helpers.goose");
    add("direct-helper-imports", "ExampleDirectHelperImports", "Direct helper import repairs", "Developer tools",
        "examples/tooling/direct-helper-imports/Correct.gsx", "",
        "Locate missing or absolute Goose helper paths in their original component or async function input.",
        "Code-only M018 source group. The corrected component executes natively and in Wasm. Default, standalone async and shared async-view CLI checks preserve earlier output and attribute errors to the importing file after a successful earlier import. A default-profile unsaved-editor check verifies repair without source writes. Existing project-local path spellings, lookup order and application layouts remain unchanged; dotted GSX graph failures and general filesystem diagnostics are outside this slice.", "B084, B099", "", "examples", "tests/direct_helper_import_diagnostics.py");
    entries[entries.len - 1].file_count = 9;
    entries[entries.len - 1].files[0] = gs::store("tooling/direct-helper-imports/Correct.gsx");
    entries[entries.len - 1].files[1] = gs::store("tooling/direct-helper-imports/Good.gsx");
    entries[entries.len - 1].files[2] = gs::store("tooling/direct-helper-imports/helpers/helpers.goose");
    entries[entries.len - 1].files[3] = gs::store("tooling/direct-helper-imports/Missing.gsx");
    entries[entries.len - 1].files[4] = gs::store("tooling/direct-helper-imports/Absolute.gsx");
    entries[entries.len - 1].files[5] = gs::store("tooling/direct-helper-imports/Async.gsx");
    entries[entries.len - 1].files[6] = gs::store("tooling/direct-helper-imports/Functions.gsx");
    entries[entries.len - 1].files[7] = gs::store("tooling/direct-helper-imports/View.gsx");
    entries[entries.len - 1].files[8] = gs::store("async/capabilities.goose");
    add("helper-imports", "ExampleHelperImports", "Portable helper import repairs", "Developer tools",
        "examples/tooling/helper-imports/Builtin.gsx", "",
        "Read unsupported helper imports beside the real relative Goose dependency closure.",
        "Code-only M007/M018 examples. The canonical relative helper closure executes natively and in Wasm; JSON checks verify import/path tokens, unresolved relative targets, offline help and retained outputs. Actual guide contexts cover bad and corrected imports. Direct GSX package spellings, native capability boundaries and the existing resolver remain unchanged.", "B084, B099", "", "examples", "tests/imported_helper_import_guides.py");
    entries[entries.len - 1].file_count = 9;
    entries[entries.len - 1].files[0] = gs::store("tooling/helper-imports/Builtin.gsx");
    entries[entries.len - 1].files[1] = gs::store("tooling/helper-imports/unsupported/unsupported.goose");
    entries[entries.len - 1].files[2] = gs::store("tooling/helper-imports/Path.gsx");
    entries[entries.len - 1].files[3] = gs::store("tooling/helper-imports/nonrelative/nonrelative.goose");
    entries[entries.len - 1].files[4] = gs::store("modules/transitive/App.gsx");
    entries[entries.len - 1].files[5] = gs::store("modules/transitive/helpers/math.goose");
    entries[entries.len - 1].files[6] = gs::store("modules/transitive/helpers/detail/detail.goose");
    entries[entries.len - 1].files[7] = gs::store("tooling/helper-imports/Missing.gsx");
    entries[entries.len - 1].files[8] = gs::store("tooling/helper-imports/missing/helpers.goose");
    add("helper-import-graphs", "ExampleHelperImportGraphs", "Helper declaration and import-graph repairs", "Developer tools",
        "examples/tooling/import-graphs/Globals.gsx", "",
        "Replace a portable helper global with explicit input and remove a cyclic helper dependency.",
        "Code-only M015/M019 examples. Native/Wasm execute the canonical acyclic closure; guide contexts and JSON checks verify globals and known cycle-closing path tokens, offline repair links and retained output. Unknown authored edges retain null fallback. This does not add runtime wait-graph detection, purity proofs or native-adapter runtime qualification.", "B084, B099", "", "examples", "tests/imported_helper_graph_guides.py");
    entries[entries.len - 1].file_count = 8;
    entries[entries.len - 1].files[0] = gs::store("tooling/import-graphs/Globals.gsx");
    entries[entries.len - 1].files[1] = gs::store("tooling/import-graphs/globals/globals.goose");
    entries[entries.len - 1].files[2] = gs::store("tooling/import-graphs/Cycle.gsx");
    entries[entries.len - 1].files[3] = gs::store("tooling/import-graphs/cycle/math.goose");
    entries[entries.len - 1].files[4] = gs::store("tooling/import-graphs/cycle/detail/detail.goose");
    entries[entries.len - 1].files[5] = gs::store("modules/transitive/App.gsx");
    entries[entries.len - 1].files[6] = gs::store("modules/transitive/helpers/math.goose");
    entries[entries.len - 1].files[7] = gs::store("modules/transitive/helpers/detail/detail.goose");
    add("package-identities", "ExamplePackageIdentities", "Native and portable package identities", "Developer tools",
        "examples/tooling/package-identity/Alias.gsx", "",
        "Keep one package identity and choose its portable or resource-adapter role within each compilation.",
        "Code-only M020/M022 examples. Separate portable native/Wasm and controlled native resource rendering return42. Both mixed-role import orders and alias conflicts reject with offline repair links while retaining prior output. Conflicts identify their authored import path, including transitive helper imports; unknown provenance retains a null location. The adapter uses pure Goose control values; this is not a live HTTP or general browser-resource integration.", "B084, B099", "", "examples/tooling/package-identity", "tests/imported_package_identity_guides.py");
    entries[entries.len - 1].file_count = 6;
    entries[entries.len - 1].files[0] = gs::store("Alias.gsx");
    entries[entries.len - 1].files[1] = gs::store("Mixed.gsx");
    entries[entries.len - 1].files[2] = gs::store("Native.gsx");
    entries[entries.len - 1].files[3] = gs::store("Portable.gsx");
    entries[entries.len - 1].files[4] = gs::store("http.goose");
    entries[entries.len - 1].files[5] = gs::store("helper/helper.goose");
    add("interactive-scaffold", "ExampleInteractiveScaffold", "Interactive project creation", "Developer tools",
        "packages/cli/scaffold_questions.goose", "",
        "Use the native prompts package to choose a project template and supported extension before copying sources.",
        "Source-only native CLI implementation. Run gandr new --interactive in a terminal; browser preview is not supplied. Its pipe/PTY and installed consumer proofs live in tests/interactive_scaffold.py.", "B296, B310", "", "packages/cli", "tests/interactive_scaffold.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("scaffold_questions.goose");
    entries[entries.len - 1].files[1] = gs::store("scaffolding.goose");
    add("starter", "ExampleStarter", "Minimal Gandr starter", "Goose foundations",
        "templates/minimal/src/App.gsx", "",
        "The actual Gandr scaffold: executable Goose configuration, signal-native counter and imported scalar helper.",
        "Code-only scaffold source. The native/Wasm project receipt verifies SSR, retained-DOM resumption and helper updates; this page does not launch an application preview.", "B082, B001", "", "templates/minimal", "tests/starter-browser.mjs", "build/example-verification/starter.json", "starter", "wasm-browser");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("src/App.gsx");
    entries[entries.len - 1].files[1] = gs::store("src/helpers/math.goose");
    entries[entries.len - 1].files[2] = gs::store("build.goose");
    add("intro-counter", "ExampleIntroCounter", "The introductory counter", "Reactivity",
        "website/snippets/Counter.gsx", "/demos/counter",
        "The same small counter used on the landing page and in the introductory documentation.",
        "Exact verified Counter.gsx source; browser preview adds only its presentation shell.", "B148, B001");
    add("counter", "ExampleCounter", "Signals and derived values", "Reactivity",
        "examples/reactivity/Counter.gsx", "/solid",
        "Two independent counters: signal declarations, bare reads, derived values and ordinary event writes.",
        "Runnable GSX. Scalar state and static component instances; writes publish at the scheduling boundary.", "B042, B046, B049");
    add("logical-refs", "ExampleLogicalRefs", "Typed DOM focus refs", "Composition",
        "examples/reactivity/LogicalRef.gsx", "/demos/logical-refs",
        "Focus a separate input through a typed logical slot owned by the component instance.",
        "Static synchronous HTMLElement refs use matched generated WebIDL bindings and scoped handles, without serialized DOM references. One focus operation per zero-payload handler; sixteen slots per page. Parent-owned slots may be borrowed through direct static HTMLElement props; keyed/async refs, callback refs and other methods remain unsupported.", "B011", "", "", "tests/logical_refs.py");
    add("ref-focus-reentry", "ExampleRefFocusReentry", "Deferred ref focus reentry", "Composition",
        "examples/reactivity/RefFocusReentry.gsx", "/demos/ref-focus-reentry",
        "Keep focusin and focusout ordering coherent when a generated ref focus call synchronously raises DOM events.",
        "Default static live preview. Focusin/focusout raised during a binding call use a 64-occurrence FIFO and recheck node, event and owner-generation validity before dispatch; ordinary focus remains immediate. Native/O2 and Chromium/Firefox checks cover disposal and stale work. For one leading focus followed by scalar writes see the focus-and-writes example. Keyed/async/action refs and callback refs remain unsupported.", "B011", "", "", "tests/ref_focus_reentry.py");
    add("ref-blur", "ExampleRefBlur", "Checked DOM blur", "Composition",
        "examples/reactivity/RefBlur.gsx", "",
        "Borrow a parent-owned logical ref through static children and blur before staging scalar writes.",
        "Code-only static default example. Two child levels borrow the same readonly HTMLElement slot without serializing a handle. One leading checked blur() may precede i64/bool writes. Native SSR/O2 and Chromium/Firefox checks cover deferred focusout, failed-call rollback, duplicate attachment rejection and disposal. Dynamic, keyed, async and callback refs remain unsupported.", "B011", "", "", "tests/ref_blur.py");
    add("ref-focus-writes", "ExampleRefFocusWrites", "Ref focus with scalar writes", "Composition",
        "examples/reactivity/RefFocusWrites.gsx", "/demos/ref-focus-writes",
        "Focus a typed input before applying a bounded scalar update in one synchronous event handler.",
        "Default synchronous live preview. One first-position focus() may be followed by i64/bool assignments; browser focus failure leaves writes untouched and deferred focus reentry remains ordered through the existing FIFO. Native/O2 and Chromium/Firefox checks cover success, failure, queued writes and disposal. Text/record/callback/flush/latest, keyed and async combinations remain unsupported.", "B011", "", "", "tests/ref_focus_writes.py");
    add("callback-flush", "ExampleCallbackFlush", "Flush inside owner callbacks", "Reactivity",
        "examples/components/CallbackFlush.gsx", "/demos/callback-flush",
        "Publish writes from a child-invoked owner callback, capturing a projected number and a committed Unicode text snapshot before each drain.",
        "Default synchronous callback bodies preserve the owner's staged-write contract. Keyed callback scopes now carry owner generations; async/action/collection profiles still reject.", "B002, B011", "", "", "tests/callback_flush.py");
    add("callback-argument-snapshots", "ExampleCallbackArgumentSnapshots", "Callback argument snapshots", "Reactivity",
        "examples/components/CallbackArgumentSnapshot.gsx", "/demos/callback-argument-snapshots",
        "Copy each callback argument at invocation entry so later flushes cannot replay a changed value.",
        "The default synchronous callback lowering snapshots scalar, owned UTF-8 and record arguments in block-local storage. Repeated calls receive their own entry values; keyed generations, disposal and async/collection profile limits remain separate.", "B002, B011", "", "", "tests/callback_argument_snapshot.py");
    add("keyed-callback-flush", "ExampleKeyedCallbackFlush", "Keyed callback flush scopes", "Reactivity",
        "examples/reactivity/KeyedCallbackFlush.gsx", "/demos/keyed-callback-flush",
        "Flush parent and row-local callback writes safely while keyed rows reorder or are retired.",
        "Synchronous keyed callbacks use owner-generation checks before and after each drain. Void, return-valued and nested scopes are covered; callback invocation from inside another callback and async/action/collection profiles remain unsupported.", "B002, B010, B011", "", "", "tests/keyed_callback_flush.py");
    add("flush-values", "ExampleFlushValues", "Return-valued flush scopes", "Reactivity",
        "examples/reactivity/FlushValue.gsx", "/demos/flush-values",
        "Copy a committed or projected scalar result before draining staged writes, then stage the receiving assignment.",
        "Synchronous direct event assignments support integer, boolean and owned UTF-8 results, nested scopes and DOM-before-effect publication per commit. Async/action/collection profiles, record/list targets and returned component callback values remain unsupported.", "B002", "", "", "tests/flush_value.py");
    add("flush-scopes", "ExampleFlushScopes", "Synchronous flush scopes", "Reactivity",
        "examples/reactivity/FlushScopes.gsx", "/solid/examples/flush",
        "Goose trailing blocks publish staged writes synchronously; nested scopes drain before their outer continuation.",
        "Runnable synchronous GSX slice with committed reads, latest previews and DOM-before-effect publication. Async-view and collection scopes, callback return values and onFlush remain unsupported.", "B002, B049", "", "", "tests/flush_scopes.mjs");
    add("shipping", "ExampleShipping", "Shipping estimate", "Reactivity",
        "examples/reactivity/examples/ShippingEstimate.gsx", "/solid/examples/shipping",
        "Quantity drives subtotal, a shipping threshold and a total without an effect synchronizing the values.",
        "Runnable adaptation of the Solid reactivity example, using integer prices and conditional text.", "B042, B046", "", "", "tests/solid_examples.mjs", "build/example-verification/shipping.json", "shipping", "wasm-browser");
    add("cart", "ExampleCart", "Derived cart and discount", "Reactivity",
        "examples/reactivity/examples/DerivedCart.gsx", "/solid/examples/cart",
        "Derive a cart total from quantity, price and a discount toggle.",
        "Runnable Solid-inspired GSX adaptation. This is a scalar cart, not a general store or server action.", "B042, B046", "", "", "tests/solid_examples.mjs", "build/example-verification/cart.json", "cart", "wasm-browser");
    add("route-layouts", "ExampleRouteLayouts", "Filesystem route layouts", "Composition",
        "website/routes/demos/route-layouts.gsx", "/demos/route-layouts/details",
        "Apply matching sibling layouts automatically, with independent layout/page signals and nested Children slots.",
        "The four real website route files are shown together. Full document navigation initializes a fresh page; persistent layouts, async route configuration and dynamic parameters are not supported.", "B200, B017, B011", "", "website/routes/demos", "tests/route_layouts_browser.mjs");
    entries[entries.len - 1].file_count = 4;
    entries[entries.len - 1].files[0] = gs::store("route-layouts.gsx");
    entries[entries.len - 1].files[1] = gs::store("route-layouts/(route-layouts).gsx");
    entries[entries.len - 1].files[2] = gs::store("route-layouts/details.gsx");
    entries[entries.len - 1].files[3] = gs::store("route-layouts/details/(details).gsx");
    add("conditional-classes", "ExampleConditionalClasses", "Conditional CSS classes", "Styling",
        "examples/reactivity/ConditionalClasses.gsx", "/conditional-classes",
        "Use a class object to select semantic CSS classes from boolean signals and combine it with base classes.",
        "Solid2-style class values in the default synchronous profile. Native HTML and resumed Wasm use the same resolved classes; this does not implement stylesheet class-name or required-token validation.", "B204, B012, B092", "", "examples/reactivity", "tests/core_examples.mjs", "build/example-verification/conditional-classes.json", "conditional-classes", "wasm-browser");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("ConditionalClasses.gsx");
    entries[entries.len - 1].files[1] = gs::store("conditional-classes.css");
    add("ui-primitives", "ExampleUiPrimitives", "Native UI controls", "Styling",
        "extensions/ui/examples/Buttons.gsx", "/ui-primitives",
        "Use optional typed buttons, Switch, Checkbox, ToggleButton, Accordion, Progress and TextField with ordinary package CSS.",
        "Bounded synchronous GSX composed through compiler includes. Activation callbacks receive integer 1; controlled inputs use typed boolean/text callbacks. No arbitrary attribute forwarding, package import resolver or complete headless suite.", "B092, B155", "", "extensions/ui", "extensions/ui/tests/browser.mjs");
    entries[entries.len - 1].file_count = 10;
    entries[entries.len - 1].files[5] = gs::store("src/ToggleButton.gsx");
    entries[entries.len - 1].files[6] = gs::store("src/Switch.gsx");
    entries[entries.len - 1].files[7] = gs::store("src/Progress.gsx");
    entries[entries.len - 1].files[8] = gs::store("src/TextField.gsx");
    entries[entries.len - 1].files[9] = gs::store("src/Checkbox.gsx");
    entries[entries.len - 1].files[0] = gs::store("examples/Buttons.gsx");
    entries[entries.len - 1].files[1] = gs::store("src/Button.gsx");
    entries[entries.len - 1].files[2] = gs::store("src/IconButton.gsx");
    entries[entries.len - 1].files[3] = gs::store("src/Accordion.gsx");
    entries[entries.len - 1].files[4] = gs::store("styles/ui.css");
    add("string-effects", "ExampleStringEffects", "String effect triggers", "Reactivity",
        "examples/reactivity/StringEffects.gsx", "/string-effects",
        "Trigger an ordinary Goose helper from a bounded string signal; equal text suppresses repeat effects.",
        "Default synchronous profile. Helper output goes to the browser console after DOM publication. Bounded owned text is compared by bytes; general async effects and escaping captures are not supplied.", "B212, B008", "", "examples/reactivity", "tests/core_examples.mjs", "build/example-verification/string-effects.json", "string-effects", "wasm-browser");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("StringEffects.gsx");
    entries[entries.len - 1].files[1] = gs::store("effect-string-support.goose");
    add("custom-attributes", "ExampleCustomAttributes", "ARIA and data attributes", "DOM and forms",
        "examples/reactivity/CustomAttributes.gsx", "/custom-attributes",
        "Use standard aria-* and data-* attributes with live booleans, text and numeric values.",
        "Escaped native output and retained reactive attribute updates. Generated data-gs-* identities are reserved. This validates supported spelling and value types, not the complete ARIA vocabulary or accessibility of a whole page.", "B213, B012", "", "", "tests/core_examples.mjs", "build/example-verification/custom-attributes.json", "custom-attributes", "wasm-browser");
    add("hidden-panel", "ExampleHiddenPanel", "Hide while retaining state", "DOM and forms",
        "examples/reactivity/HiddenPanel.gsx", "/hidden-panel",
        "Use native hidden visibility while a panel's signal state remains mounted and continues updating.",
        "Strict boolean hidden attribute in the default profile. Hiding does not dispose work or recreate state; Show controls lifecycle separately.", "B216, B012", "", "", "tests/core_examples.mjs", "build/example-verification/hidden-panel.json", "hidden-panel", "wasm-browser");
    add("string-callbacks", "ExampleStringCallbacks", "Typed text callbacks", "Composition",
        "examples/reactivity/StringCallbacks.gsx", "/string-callbacks",
        "Pass a literal or live text value from a child to its caller through fn(string).",
        "Bounded synchronous callbacks preserve caller authority and owned UTF-8 text. Static non-escaping handlers only; this is not general closure support.", "B217, B011", "", "", "tests/core_examples.mjs", "build/example-verification/string-callbacks.json", "string-callbacks", "wasm-browser");
    add("named-users", "ExampleNamedUsers", "Keyed rows with text fields", "Collections",
        "examples/reactivity/NamedUsers.gsx", "/named-users",
        "Rename Unicode text and reorder keyed records while retaining the same row DOM nodes.",
        "Eight bounded slots, integer keys and owned string fields in synchronous whole-record tracked rows. No nested or async lists and no general field-level tracking.", "B220, B010", "", "", "tests/core_examples.mjs", "build/example-verification/named-users.json", "named-users", "wasm-browser");
    add("keyboard", "ExampleKeyboard", "Read native keyboard keys", "DOM and forms",
        "examples/reactivity/Keyboard.gsx", "/keyboard",
        "Read event.key into a text signal while preserving normal text-field keyboard behavior.",
        "Default synchronous text/search/email/password inputs and textarea, using the existing bounded UTF-8 event channel. No preventDefault/modifier/code API or keyed/async/collection keyboard handlers in this slice.", "B231, B012", "", "", "tests/core_examples.mjs", "build/example-verification/keyboard.json", "keyboard", "wasm-browser");
    add("textarea", "ExampleTextArea", "Controlled multiline text", "DOM and forms",
        "examples/reactivity/TextArea.gsx", "/textarea",
        "Keep multiline Unicode text in a signal, accept native input and reset the same control programmatically.",
        "Default synchronous controlled textarea. Native HTML preserves escaped text and newlines; resumed Wasm updates the live value without replacing the element. General dynamic forms and arbitrary event objects are outside this example.", "B224, B012", "", "", "tests/core_examples.mjs", "build/example-verification/textarea.json", "textarea", "wasm-browser");
    add("children-slots", "ExampleChildren", "Children and forwarding", "Reactivity",
        "examples/reactivity/Children.gsx", "/children-slots",
        "Pass nested GSX through a required typed slot without losing live signals or child-local state.",
        "The required body slot is placed exactly once or forwarded through nested markup. Named markup props and optional empty slots are shown in the named-children example. Statically expanded children retain existing lifetimes; render factories and stored Children are unsupported.", "B199, B011", "", "", "tests/core_examples.mjs", "build/example-verification/children-slots.json", "children-slots", "wasm-browser");
    add("async-children-slots", "ExampleAsyncChildren", "Async work through children slots", "Async",
        "examples/async/Children.gsx", "",
        "Forward async siblings through wrappers while preserving their existing task ownership.",
        "Runtime-checked GSX, source-only on this page. The native/Wasm fixture proves eager dispatch, independent updates and receiving-wrapper disposal; this is not a streaming renderer or a separate interactive preview.", "B199, B011", "", "", "tests/children_slots.py");
    add("ancestor-context", "ExampleAncestorContext", "Typed ancestor context", "Composition",
        "examples/reactivity/AncestorContext.gsx", "/demos/ancestor-context",
        "Require a typed value from the nearest rendered ancestor and keep its reactive dependencies.",
        "The synchronous from clause resolves ordinary ancestor props by name and nominal type through forwarded Children. Local variables do not provide context. Missing, incompatible or writable context uses reject; structural interfaces and async context remain unsupported.", "B011", "", "", "tests/ancestor_context.py");
    add("named-children", "ExampleNamedChildren", "Named and optional children", "Composition",
        "examples/reactivity/NamedChildren.gsx", "/demos/named-children",
        "Pass a heading through a typed markup prop while the body and child keep their independent signals.",
        "Named Children props preserve their markup and lexical bindings through forwarding. An empty-fragment default makes a slot optional. Children remain compile-time composition handles, not stored values or render factories.", "B011", "", "", "tests/named_children.py");
    add("context-callback", "ExampleContextCallback", "Call an ancestor operation", "Composition",
        "examples/reactivity/ContextCallback.gsx", "/demos/context-callback",
        "A descendant invokes a typed callback while the ancestor owns and publishes the signal update.",
        "Synchronous context preserves the original callback owner and signature. Inherited void callbacks also work in bounded keyed rows; returning keyed callbacks and async context remain unsupported.", "B011", "", "", "tests/context_callback.py");
    add("collection-structure", "ExampleCollectionStructure", "Add and remove records", "Composition",
        "examples/reactivity/CollectionStructure.gsx", "/demos/collection-structure",
        "Append a matching record and remove an indexed record inside a transactional list draft.",
        "The default synchronous list is bounded to eight records. Reads remain committed until publication; drafts cannot suspend or escape.", "B010, B013", "", "", "tests/collection_structure.py");
    add("collection-insert", "ExampleCollectionInsert", "Insert a keyed record", "Composition",
        "examples/reactivity/CollectionInsertDraft.gsx", "/demos/collection-insert",
        "Insert a record between existing keys while their row-local state moves with the keys.",
        "Bounded synchronous insert_at snapshots the inserted value before shifting the tail and commits the list once. General dynamic or nested lists remain unsupported.", "B010, B013", "", "", "tests/collection_insert_draft.py");
    add("collection-clear", "ExampleCollectionClear", "Clear and repopulate keyed rows", "Composition",
        "examples/reactivity/CollectionClearDraft.gsx", "/demos/collection-clear",
        "Clear a list, then recreate the same key with fresh row-local state.",
        "The transactional clear retires row generations. Late events from removed rows reject, and reintroduced keys receive fresh state.", "B010, B013", "", "", "tests/collection_clear_draft.py");
    add("enum-context", "ExampleEnumContext", "Inherited enum values", "Composition",
        "examples/server_enums/EnumContext.gsx", "/demos/enum-context",
        "Require an imported enum from an ancestor and update its live value without integer coercion.",
        "Default synchronous fieldless imported enums retain nominal identity. Async and experimental collection combinations remain separate.", "B009, B011", "", "examples/server_enums", "tests/enum_context.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("EnumContext.gsx");
    entries[entries.len - 1].files[1] = gs::store("messages.goose");
    add("record-enum", "ExampleRecordEnum", "Enum fields in a record draft", "Composition",
        "examples/server_enums/RecordProfile.gsx", "/demos/record-enum",
        "Update a nominal enum field and an integer field together through one record draft.",
        "Default synchronous fieldless imported enums retain nominal identity. Async and experimental collection combinations remain separate.", "B009, B011", "", "examples/server_enums", "tests/record_imported_enum.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("RecordProfile.gsx");
    entries[entries.len - 1].files[1] = gs::store("messages.goose");
    add("saved-async-loops", "ExampleSavedAsyncLoops", "Async loop continuations", "Async",
        "examples/async/SavedLoop.gsx", "",
        "Keep bounded count/range loop progress and integer accumulators across suspended work, including nested break, continue and function returns.",
        "Native/Wasm and deferred-Promise JavaScript proof. Iteration tasks drain before frame reuse. Integer var cells support += and explicitly awaited initialization; unawaited async initializers, ambiguous mutable reads and arbitrary iterators reject. This is a code-only runtime example.", "B004", "", "examples/async", "tests/async_saved_loop.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("SavedLoop.gsx");
    entries[entries.len - 1].files[1] = gs::store("SavedLoop.js");
    add("async-loop-bounds", "ExampleAsyncLoopBounds", "Async loop bound expressions", "Async",
        "examples/async/AsyncLoopBounds.gsx", "",
        "Resolve count and range bounds once, then retain loop indices and accumulators across awaited body work.",
        "Code-only standalone async source group. The shared expression parser accepts integer calls, arithmetic and member expressions at range endpoints; pending bounds use existing frame readiness. Native/executed Wasm proof covers bound ordering, empty loops, cancellation and late completion rejection. General iterators, recovery and other continuation owner profiles remain separate work.", "B004", "", "examples/async", "tests/async_loop_bounds.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("AsyncLoopBounds.gsx");
    entries[entries.len - 1].files[1] = gs::store("capabilities.goose");
    add("typed-signals", "ExampleTypedSignals", "Explicit signal types", "Reactivity",
        "examples/reactivity/TypedSignals.gsx", "",
        "Use explicit bounded-string, imported-enum and nominal-record annotations while the compiler still infers source and memo behavior.",
        "Code-only default-profile source group. Native SSR and generated O2-client proofs cover owned Unicode text, nominal enums/records, coherent updates and equal-write suppression. Type mismatches retain authored initializer locations and prior output. No coercion, new state value class or experimental collection admission is supplied.", "B009, B084", "", "examples/reactivity", "tests/typed_signals.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("TypedSignals.gsx");
    entries[entries.len - 1].files[1] = gs::store("typed_signal_helpers/typed_signal_helpers.goose");
    add("typed-bindings", "ExampleTypedBindings", "Typed immutable component bindings", "Reactivity",
        "examples/reactivity/TypedBindings.gsx", "",
        "Annotate immutable scalar, string, enum and record locals while keeping an intentional untracked snapshot.",
        "Code-only default-profile source group. Native SSR and generated O2-client checks cover seeded snapshots, signal updates and equality suppression. Wrong types, tracked lets and writes to lets reject with source locations and retained output. An annotation adds no cast or subscription; experimental collections remain excluded.", "B009, B084", "", "examples/reactivity", "tests/typed_signals.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("TypedBindings.gsx");
    entries[entries.len - 1].files[1] = gs::store("typed_signal_helpers/typed_signal_helpers.goose");
    add("async-typed-locals", "ExampleAsyncTypedLocals", "Typed locals in async functions", "Async",
        "examples/async_records/TypedLocals.gsx", "",
        "Constrain local scalar, text, record and nominal-enum values with ordinary Goose type annotations across awaited work.",
        "Code-only standalone async source group. Annotations check resolved types without inserting awaits or changing inference and frame behavior. Native/O2 proof checks identical generated code for annotated/inferred sources, immutable snapshots, cancellation and type/await rejection. These same typed records and inline enums also supply native editor navigation/outline metadata. No casts, structural record coercion, runtime value class or new wire format is supplied.", "B004, B009", "", "examples", "tests/async_typed_locals.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("async_records/TypedLocals.gsx");
    entries[entries.len - 1].files[1] = gs::store("async/capabilities.goose");
    add("async-division", "ExampleAsyncDivision", "Checked async integer division", "Async",
        "examples/async/Division.gsx", "",
        "Use ready integer division and Euclidean modulo while preserving lazy branches and canonical task failures.",
        "Code-only standalone async source group. Native/O2 Wasm checks signed values, zero and MIN/-1 guards, awaited operands and held-task cancellation. Literal-zero diagnostics preserve output. Pure synchronous helpers and compound division remain excluded; no general exception, browser or HTTP claim.", "B004", "", "examples/async", "tests/async_division.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("Division.gsx");
    entries[entries.len - 1].files[1] = gs::store("capabilities.goose");
    add("async-else-if", "ExampleAsyncElseIf", "Async else-if branches", "Async",
        "examples/async/ElseIf.gsx", "",
        "Choose one branch, retain its mutable result across awaited work, and skip requests in unselected branches.",
        "Code-only standalone async source group. Ordinary else-if chains reuse the existing branch AST and depth-16 block bound. Native/O2 Wasm proof covers selected requests, results, failure and cancellation. No pattern matching, recovery syntax or new owner/frame API is supplied.", "B004", "", "examples/async", "tests/async_else_if.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("ElseIf.gsx");
    entries[entries.len - 1].files[1] = gs::store("capabilities.goose");
    add("async-while", "ExampleAsyncWhile", "Async while continuations", "Async",
        "examples/async/While.gsx", "",
        "Count through a bounded while loop in the standalone async profile, preserving progress across later turns.",
        "Code-only native/Wasm proof. The standalone --async profile yields and resumes generated loop work; async-view and action profiles remain outside this example.", "B004", "", "examples/async", "tests/async_while.py");
    entries[entries.len - 1].file_count = 1;
    entries[entries.len - 1].files[0] = gs::store("While.gsx");
    add("async-view-while", "ExampleAsyncViewWhile", "Async-view cooperative while loops", "Async",
        "examples/async/WhileView.gsx", "",
        "Run two independent async-view signals whose CPU while loops yield and resume alongside external work.",
        "Code-only source group for the matched async-view compiler/owner protocol. Cooperative loop continuations are bounded and later-turn based; action/RPC owners have a separate continuation adapter group, synchronous helpers are not preempted, and this is not a generic consumer backend.", "B004", "", "examples/async", "tests/while_view.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("WhileView.gsx");
    entries[entries.len - 1].files[1] = gs::store("WhileViewFunctions.gsx");
    entries[entries.len - 1].files[2] = gs::store("signal-capabilities.goose");
    add("server-continuations", "ExampleServerContinuations", "Action and server continuations", "Async",
        "examples/actions/Continue.gsx", "",
        "Carry bounded cooperative loop continuations through action and typed server-function owners.",
        "Code-only B004 source group. Action and server/RPC owners reuse the drained CONTINUE protocol with owner validation, monotonic timer tags, cancellation and stale-wake rejection. Native/Wasm and sanitizer proof passes; this does not claim general preemption, fairness, iterator support, browser-engine/live-HTTP behavior or a new wire/frame ABI.", "B004", "", "examples", "tests/b004_continue_protocol.py");
    entries[entries.len - 1].file_count = 8;
    entries[entries.len - 1].files[0] = gs::store("actions/Continue.gsx");
    entries[entries.len - 1].files[1] = gs::store("actions/ContinueServer.gsx");
    entries[entries.len - 1].files[2] = gs::store("actions/ContinueBackend.goose");
    entries[entries.len - 1].files[3] = gs::store("actions/Functions.gsx");
    entries[entries.len - 1].files[4] = gs::store("server_functions/ContinueComponent.gsx");
    entries[entries.len - 1].files[5] = gs::store("server_functions/ContinueFunctions.gsx");
    entries[entries.len - 1].files[6] = gs::store("server_functions/ContinueServer.gsx");
    entries[entries.len - 1].files[7] = gs::store("server_functions/ContinueCapabilities.goose");
    add("static-loading-fallback", "ExampleStaticLoadingFallback", "Static Loading fallback components", "Async",
        "examples/async/StaticLoadingFallback.gsx", "",
        "Reuse pure static components as Loading fallbacks without adding runtime owners or state.",
        "Code-only normal async-view source group. No-prop, declaration-free components and fragments expand into static intrinsic HTML. Native and actual Chromium/Firefox Wasm checks cover metadata parity, pending/ready transitions, retained refresh and disposal. Dynamic props remain rejected in this no-prop example; literal scalar props have a separate static-loading-props group. Handlers, state, context, refs, async fallback work, stream-output components and Errored escalation remain outside this increment.", "B005", "", "examples/async", "tests/static_loading_fallback.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("StaticLoadingFallback.gsx");
    entries[entries.len - 1].files[1] = gs::store("Parallel.gsx");
    entries[entries.len - 1].files[2] = gs::store("signal-capabilities.goose");
    add("static-loading-props", "ExampleStaticLoadingProps", "Literal props in Loading fallbacks", "Async",
        "examples/async/StaticLoadingProps.gsx", "",
        "Expand a pure Loading fallback with literal scalar props and nested prop forwarding.",
        "Code-only B005 source group. Pure fallback components accept literal i64, bool and bounded string props; string values substitute text and static attributes without runtime instances, fields or bindings. Browser/native proof is qualified separately; dynamic/composite values, helper calls, records, enums, scalar defaults, stream output and Errored fallback changes remain unsupported; static Children forwarding has a separate source group. String props are capped at 256 UTF-8 bytes.", "B005", "", "examples", "tests/static_loading_props.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("async/StaticLoadingProps.gsx");
    entries[entries.len - 1].files[1] = gs::store("async/Parallel.gsx");
    entries[entries.len - 1].files[2] = gs::store("async/signal-capabilities.goose");
    add("static-loading-children", "ExampleStaticLoadingChildren", "Static Children in Loading fallbacks", "Async",
        "examples/async/StaticLoadingChildren.gsx", "",
        "Forward static Children and literal props through pure Loading wrappers while retaining caller scope and ordinary component reuse.",
        "Code-only bounded B005 group. Native/O2 Wasm and Chromium/Firefox prove independent inline metadata/HTML/state parity, literal forwarding/shadowing, explicit Children and empty defaults. Projection requires static markup and one required placement; caller runtime captures, dynamic behavior, controls, nonempty defaults, stream-output components and Errored escalation remain excluded.", "B005", "", "examples/async", "tests/static_loading_children.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("StaticLoadingChildren.gsx");
    entries[entries.len - 1].files[1] = gs::store("Parallel.gsx");
    entries[entries.len - 1].files[2] = gs::store("signal-capabilities.goose");
    add("async-view-flush", "ExampleAsyncViewFlush", "Async-view owner flush boundaries", "Async",
        "examples/async/FlushView.gsx", "",
        "Publish ready async-view work synchronously from an existing event flush boundary while retaining pending frames.",
        "Code-only source group for the bounded async-view owner protocol. Ready values publish before the event returns; pending values retain the prior committed frame, newer writes survive and retired generations abort. Actions and collections remain excluded; bounded scalar RPC flush has a separate server-function-flush example. This does not add onFlush or complete unfinished I/O.", "B002", "", "examples/async", "tests/async_view_flush.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("FlushView.gsx");
    entries[entries.len - 1].files[1] = gs::store("FlushViewFunctions.gsx");
    entries[entries.len - 1].files[2] = gs::store("signal-capabilities.goose");
    add("async-callback-flush", "ExampleAsyncCallbackFlush", "Async-view callback flush and retirement", "Async",
        "examples/async/CallbackFlushView.gsx", "",
        "Exercise static void component callbacks through the async-view owner flush lane, including held work and Show retirement.",
        "Code-only source group: CallbackFlushView proves two synchronous callback flush publications, held async replacement/coherent committed reads and disposal; CallbackRetireView proves Show child retirement rejects its stale callback tail. Shared functions and signal capabilities are included. Returning callback projections, actions/server-functions and dynamic callback values are outside this proof. Native and actual Wasm checks are tests/async_callback_flush.py and tests/async_callback_retire.py.", "B002, B011", "", "examples/async", "tests/async_callback_flush.py");
    entries[entries.len - 1].file_count = 4;
    entries[entries.len - 1].files[0] = gs::store("CallbackFlushView.gsx");
    entries[entries.len - 1].files[1] = gs::store("CallbackRetireView.gsx");
    entries[entries.len - 1].files[2] = gs::store("CallbackFlushViewFunctions.gsx");
    entries[entries.len - 1].files[3] = gs::store("signal-capabilities.goose");
    add("show-loading", "ExampleShowLoading", "Show inside a retained Loading boundary", "Async boundaries",
        "examples/async/ShowLoading.gsx", "",
        "Compose an existing Show branch with a bounded async boundary using the shared owner protocol.",
        "Code-only source group. An initially hidden child settles empty; later pending mounts retain that empty view. Initially visible work uses the ordinary fallback until readiness. Cancellation rejects retired generations. Dynamic For membership, fallback escalation and streaming are outside this proof.", "B005", "", "examples", "tests/show_loading.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("async/ShowLoading.gsx");
    entries[entries.len - 1].files[1] = gs::store("async/Parallel.gsx");
    entries[entries.len - 1].files[2] = gs::store("async/signal-capabilities.goose");
    add("show-errored", "ExampleShowErrored", "Show child retirement and Error recovery", "Async boundaries",
        "examples/async/ShowErrored.gsx", "",
        "Compose an existing Show branch with a bounded async boundary using the shared owner protocol.",
        "Code-only source group. Retiring all fields owned by a failed Error scope clears its latch through coherent publication; the same page owner can reopen fresh work. Sibling errors remain independent. Dynamic For membership, fallback escalation and streaming are outside this proof.", "B005", "", "examples", "tests/show_errored.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("async/ShowErrored.gsx");
    entries[entries.len - 1].files[1] = gs::store("async/Parallel.gsx");
    entries[entries.len - 1].files[2] = gs::store("async/signal-capabilities.goose");
    add("show-reveal", "ExampleShowReveal", "Conditional members in fixed Reveal slots", "Async boundaries",
        "examples/async/ShowReveal.gsx", "",
        "Compose an existing Show branch with a bounded async boundary using the shared owner protocol.",
        "Code-only source group. A direct Show uses a compiler-known Loading slot; conditional children preserve sibling execution and reveal ordering. This is not runtime-sized collection membership. Dynamic For membership, fallback escalation and streaming are outside this proof.", "B005", "", "examples", "tests/show_reveal.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("async/ShowReveal.gsx");
    entries[entries.len - 1].files[1] = gs::store("async/Parallel.gsx");
    entries[entries.len - 1].files[2] = gs::store("async/signal-capabilities.goose");
    add("async-memo-selector", "ExampleAsyncMemoSelector", "Synchronous memos selecting async branches", "Async",
        "examples/branch_dependencies/MemoSelector.gsx", "",
        "Choose one async branch through an existing synchronous boolean memo, preserving pending selected work on inactive edits.",
        "Code-only native and executed-Wasm source group. One static owner without UI boundaries; source/memo selector closures are checked, while async selectors, runtime graphs and dynamic owners remain outside this profile.", "B006", "", "examples", "tests/b006_memo_selector.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("branch_dependencies/MemoSelector.gsx");
    entries[entries.len - 1].files[1] = gs::store("branch_dependencies/Functions.gsx");
    entries[entries.len - 1].files[2] = gs::store("branch_dependencies/Capabilities.goose");
    add("shared-app-state", "ExampleSharedAppState", "Shared state across owned views", "Async",
        "examples/async_app_state/App.gsx", "",
        "Keep a root signal while switching two child views; typed callback props update the same owner from either view.",
        "Code-only private async-view project. Native and optimized-Wasm Chromium checks cover SSR resume without refetch, one Wasm instance, fresh view-local state on remount, stale-event rejection and independent SSR request owners. The initial async read remains part of this profile. URL/history routing, grouped filesystem builds and a synchronous-only owner are separate work.", "B007, B018, B099", "", "examples/async_app_state", "tests/shared_app_state.py");
    entries[entries.len - 1].file_count = 6;
    entries[entries.len - 1].files[0] = gs::store("App.gsx");
    entries[entries.len - 1].files[1] = gs::store("RouteA.gsx");
    entries[entries.len - 1].files[2] = gs::store("RouteB.gsx");
    entries[entries.len - 1].files[3] = gs::store("Functions.gsx");
    entries[entries.len - 1].files[4] = gs::store("capabilities.goose");
    entries[entries.len - 1].files[5] = gs::store("README.md");
    add("async-imports", "ExampleAsyncImports", "Ordinary Goose helpers in async code", "Async",
        "examples/async_imports/Main.gsx", "",
        "Call portable Goose helpers from async functions and retain owned text and record values across waits.",
        "Code-only source group with native/Wasm execution, async-view resume and refresh, dependency fingerprints and private-server exclusion checks. Imported helpers in local synchronous GSX functions, actions, or shared RPC functions remain rejected.", "B004, B099", "", "examples", "tests/async_imports.py");
    entries[entries.len - 1].file_count = 5;
    entries[entries.len - 1].files[0] = gs::store("async_imports/Main.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_imports/helpers.goose");
    entries[entries.len - 1].files[2] = gs::store("async_imports/Functions.gsx");
    entries[entries.len - 1].files[3] = gs::store("async_imports/AsyncView.gsx");
    entries[entries.len - 1].files[4] = gs::store("async/capabilities.goose");
    add("nested-imported-arguments", "ExampleNestedImportedArguments", "Nested records passed to Goose helpers", "Modules",
        "examples/async_imports/NestedArguments.gsx", "",
        "Pass an owned nominal record with a nested Unicode field to an ordinary Goose helper across two awaited requests.",
        "Code-only source group. Native and executed-Wasm checks cover default synchronous and standalone async calls, nominal identity, malformed child/bool rejection and bounded text capacity. Standalone async arguments retain the existing two-level/eight-leaf bounds; default calls retain their depth/expanded-size checks. Nested imported results, actions, collections and RPC integration are outside this qualified slice.", "B009, B099", "", "examples", "tests/async_nested_imported_arguments.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("async_imports/NestedArguments.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_imports/nested_helpers.goose");
    entries[entries.len - 1].files[2] = gs::store("async/capabilities.goose");
    add("async-mutable-enum-record", "ExampleAsyncMutableEnumRecord", "Mutable enum leaves in async records", "Async and safety",
        "examples/async_records/MutableEnumRecord.gsx", "",
        "Replace nominal enum leaves in flat and nested owned records through immediate, awaited and looped async work.",
        "Code-only bounded evidence group. Native and O2 Wasm execution agree on flat/nested snapshots, nominal rejection, invalid ordinal handling, cancellation and nested copy-on-write capacity rollback. The scalar async manifest has no function/type table; this proof cross-checks generated dispatch IDs and enum dependency identity. Text fields, collections, RPC and variable-size state remain outside the contract.", "B009", "", "examples", "tests/async_mutable_enum_record.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("async_records/MutableEnumRecord.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_records/enum_modes.goose");
    entries[entries.len - 1].files[2] = gs::store("async/capabilities.goose");
    add("nested-imported-results", "ExampleNestedImportedResults", "Owned nested results from Goose helpers", "Modules",
        "examples/async_imports/NestedResults.gsx", "",
        "Return a nominal nested record from an ordinary Goose helper and retain its owned Unicode fields across waits.",
        "Code-only source group. Default, standalone async and private async-view paths have native and executed-Wasm checks. Result conversion copies children and text, normalizes booleans and restores async payload accounting on failure. The async-view proof checks completed resumption, held refresh and disposal. Public nested RPC signatures, actions, collections and unbounded value graphs remain outside this slice.", "B009, B099", "", "examples", "tests/async_nested_imported_results.py");
    entries[entries.len - 1].file_count = 6;
    entries[entries.len - 1].files[0] = gs::store("async_imports/NestedResults.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_imports/nested_result_helpers.goose");
    entries[entries.len - 1].files[2] = gs::store("async_imports/NestedResultsPage.gsx");
    entries[entries.len - 1].files[3] = gs::store("async_imports/NestedResultsFunctions.gsx");
    entries[entries.len - 1].files[4] = gs::store("async_imports/NestedResultsView.gsx");
    entries[entries.len - 1].files[5] = gs::store("async/capabilities.goose");
    add("sync-scalar-imports", "ExampleSyncScalarImports", "Scalar imports inside local helpers", "Modules",
        "examples/async_imports/SyncScalar.gsx", "",
        "Reuse ordinary integer and boolean Goose functions inside a local synchronous helper, including nested calls and branches.",
        "Code-only async-profile source group with native and actual Wasm execution across two waits. Local synchronous imported calls require all-i64/bool signatures; text, record and enum signatures still require the richer async conversion path. Calls emit ordinary typed Goose functions without payload allocation. Server-only visibility, actions and collection restrictions remain unchanged.", "B004, B099", "", "examples", "tests/async_sync_imported_scalar.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("async_imports/SyncScalar.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_imports/sync_scalar_helpers.goose");
    entries[entries.len - 1].files[2] = gs::store("async/capabilities.goose");
    add("sync-enum-helpers", "ExampleSyncEnumHelpers", "Nominal enums in local helpers", "Async",
        "examples/async_imports/SyncEnum.gsx", "",
        "Pass and return declared enum values through ordinary local helpers, retaining them across two awaits and using typed helpers in component memos.",
        "Code-only source group with native and actual Wasm function/owner execution. Frame adapters validate ordinals while source checking preserves enum identity. Imported enums retain native Goose helper types; the standalone inline variant uses ordinal helpers and rejects distinct inline/imported types. Empty signatures diagnose and unused metadata remains allowed. Imported text/record calls, inline enum UI state, RPC codecs, actions, collections and browser DOM proof remain outside this evidence. Inline proof: tests/async_inline_enum_helpers.py.", "B004, B009, B099, B084", "", "examples", "tests/async_sync_enum_helpers.py");
    entries[entries.len - 1].file_count = 5;
    entries[entries.len - 1].files[0] = gs::store("async_imports/SyncEnum.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_imports/SyncEnumView.gsx");
    entries[entries.len - 1].files[2] = gs::store("async_imports/sync_enum_modes.goose");
    entries[entries.len - 1].files[3] = gs::store("async/InlineEnumHelpers.gsx");
    entries[entries.len - 1].files[4] = gs::store("async/capabilities.goose");
    add("async-mutable-text", "ExampleAsyncMutableText", "Owned async text replacements", "Async",
        "examples/async/MutableText.gsx", "",
        "Replace bounded Unicode locals across two waits while an immutable snapshot retains the previous text.",
        "Executed native/Wasm and deferred JavaScript comparisons. Payload storage belongs to the program and is bounded; repeated replacement can fail with CAPACITY. Cancellation rejects late completion. This is a Code-only runtime example.", "B004", "", "examples/async", "tests/async_mutable_text.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("MutableText.gsx");
    entries[entries.len - 1].files[1] = gs::store("MutableText.js");
    entries[entries.len - 1].files[2] = gs::store("capabilities.goose");
    add("async-mutable-enum", "ExampleAsyncMutableEnum", "Mutable async enum locals", "Async and safety",
        "examples/async_records/MutableEnum.gsx", "",
        "Replace a nominal fieldless enum local before and after an awaited lookup while preserving its ordinal type.",
        "Code-only standalone async source group. Native and executed-Wasm checks cover immediate, loop, warm/cold awaited, invalid-ordinal and stale-completion paths. Replacement is nominal and bounded; enum += remains unsupported and this does not widen existing enum-record, RPC/action, collection or dynamic-ownership contracts.", "B009", "", "examples", "tests/async_mutable_enum.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("async_records/MutableEnum.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_records/enum_modes.goose");
    entries[entries.len - 1].files[2] = gs::store("async/capabilities.goose");
    add("async-mutable-record", "ExampleAsyncMutableRecord", "Owned async record replacements", "Async",
        "examples/async/MutableRecord.gsx", "",
        "Replace a declared record after an awaited lookup while an immutable snapshot retains its previous fields and owned Unicode text.",
        "Code-only runtime example with executed native/Wasm proofs and a handwritten JavaScript semantic comparison. Whole-record replacement retains append-only program-owned payloads; cancellation, nominal types and structured capacity failure are checked.", "B004", "", "examples/async", "tests/async_mutable_record.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("MutableRecord.gsx");
    entries[entries.len - 1].files[1] = gs::store("MutableRecord.js");
    entries[entries.len - 1].files[2] = gs::store("capabilities.goose");
    add("async-record-field-mutation", "ExampleAsyncRecordFieldMutation", "Mutable async record fields", "Async",
        "examples/async_records/MutableRecord.gsx", "",
        "Assign a declared record local after an await and preserve copy-on-write field ownership across native and Wasm execution.",
        "Code-only source group with native and executed-Wasm proof in tests/async_record_mutation.py. Nested field assignment, explicit-await diagnostics and nominal record checks are bounded; this does not add general mutable stores or collection recovery.", "B004, B009", "", "examples", "tests/async_record_mutation.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("async_records/MutableRecord.gsx");
    entries[entries.len - 1].files[1] = gs::store("async/capabilities.goose");
    add("signed-integer-literals", "ExampleSignedIntegerLiterals", "Signed integer literal boundaries", "Language",
        "examples/literals/IntegerLimits.gsx", "",
        "Use the complete signed 64-bit integer range in ordinary GSX, async functions and literal Loading fallback props.",
        "Code-only source group. Native and executed-Wasm checks cover the minimum, maximum, zero, actual fallback HTML, unchanged ordinary negative emission and rejected values preserving prior outputs. This does not add numeric coercion, floating-point values or an overflow guarantee for arithmetic.", "B004, B005", "", "examples/literals", "tests/signed_i64_literals.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("IntegerLimits.gsx");
    entries[entries.len - 1].files[1] = gs::store("Functions.gsx");
    add("async-view-string-effects", "ExampleAsyncViewStringEffects", "String helper effects in async views", "Async",
        "examples/async_effects/StringComponent.gsx", "",
        "Apply bounded Unicode strings to synchronous helpers after a coherent DOM publication, retaining the prior view while work is pending.",
        "Code-only private static owner example. Native SSR and Chromium/Firefox Wasm checks cover borrowed trigger/literal strings, DOM-before-helper snapshots, equal and empty text, UTF-8 validation, failure/retry and disposal. Cleanup captures, richer values, server/actions, streaming and dynamic owners remain unsupported.", "B008", "", "examples/async_effects", "tests/async_view_string_effects.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("StringComponent.gsx");
    entries[entries.len - 1].files[1] = gs::store("StringFunctions.gsx");
    entries[entries.len - 1].files[2] = gs::store("string_capabilities.goose");
    add("async-view-cleanup", "ExampleAsyncViewCleanup", "Synchronous cleanup in async views", "Async",
        "examples/async_effects/CleanupComponent.gsx", "",
        "Retain scalar-handle registrations through pending and failed refreshes, then release them before replacement or disposal.",
        "Code-only one-private-static-owner proof. Native SSR is inert; Chromium/Firefox execute O2 Wasm for reverse two-handle cleanup, captured scalar snapshots, equal suppression, failure/retry, invalid-image rejection and exactly-once disposal. String-trigger/text cleanup, asynchronous release, UI/dynamic owners, actions/server and streaming remain excluded.", "B008", "", "examples/async_effects", "tests/async_view_cleanup.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("CleanupComponent.gsx");
    entries[entries.len - 1].files[1] = gs::store("CleanupFunctions.gsx");
    entries[entries.len - 1].files[2] = gs::store("cleanup_capabilities.goose");
    add("compound-multiply", "ExampleCompoundMultiply", "Integer multiplication assignment", "Async",
        "examples/reactivity/CompoundMultiply.gsx", "",
        "Use *= with queued signal targets, sequential owner drafts and mutable async integer locals or record leaves.",
        "Code-only source group with one focused native/executed-O2-Wasm trace. Explicit RHS names remain committed, async record RHS values require await and immutable record snapshots are retained. Noninteger compound targets reject. Existing bounded ownership and Goose arithmetic behavior remain; no divide/modulo compound operations or overflow guarantee are added.", "B004, B009", "", "examples", "tests/compound_multiply.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("reactivity/CompoundMultiply.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_records/Multiply.gsx");
    entries[entries.len - 1].files[2] = gs::store("async/capabilities.goose");
    add("async-record-compound", "ExampleAsyncRecordCompound", "Compound async record fields", "Async",
        "examples/async_records/CompoundRecord.gsx", "",
        "Accumulate awaited integer values into flat and nested record fields while immutable snapshots retain their prior values.",
        "Code-only standalone async source group. Compound updates use the existing bounded copy-on-write payload store and explicit awaits; native and executed-Wasm proofs cover snapshots, cancellation and transactional capacity failure. This does not add dynamic field paths, mutable collections, general recovery or an overflow guarantee.", "B004, B009", "", "examples", "tests/async_record_compound.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("async_records/CompoundRecord.gsx");
    entries[entries.len - 1].files[1] = gs::store("async/capabilities.goose");
    add("async-mutable-updates", "ExampleAsyncMutableUpdates", "Mutable async subtraction and fields", "Async",
        "examples/async_records/MutableUpdates.gsx", "",
        "Subtract awaited integer values from scalar and nested record locals while replacing nested bool and text fields across awaits.",
        "Code-only standalone async source group with native and executed-Wasm proof. The bounded slice covers scalar and integer-leaf -=, immutable snapshots, explicit-await checks, finite copy-on-write capacity rollback and existing bool/text replacement. It does not add overflow guarantees, compound bool/text/record updates, dynamic paths, recovery or a new owner/ABI.", "B004", "", "examples", "tests/async_mutable_updates.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("async_records/MutableUpdates.gsx");
    entries[entries.len - 1].files[1] = gs::store("async/capabilities.goose");
    add("async-many-arguments", "ExampleAsyncManyArguments", "Async functions with many arguments", "Async",
        "examples/async_imports/ManyArguments.gsx", "",
        "Pass eight ordinary integer arguments through a portable imported Goose helper after an awaited lookup.",
        "Code-only source group with native and executed-Wasm proof in tests/async_many_arguments.py. The helper closure is explicit and bounded; native capabilities, mutable globals and arbitrary package imports remain outside this example.", "B004, B099", "", "examples", "tests/async_many_arguments.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("async_imports/ManyArguments.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_imports/many_helpers.goose");
    entries[entries.len - 1].files[2] = gs::store("async/capabilities.goose");
    add("async-var-initializer", "ExampleAsyncVarInitializer", "Awaited mutable initialization", "Async",
        "examples/async/VarInitializer.gsx", "",
        "Initialize an integer from an awaited result, keep an immutable snapshot, then update the integer after a second request.",
        "Code-only runtime example with controlled native/Wasm completions and an executed JavaScript counterpart. Mutable async initialization requires explicit await; unawaited expressions cannot read mutable cells.", "B004", "", "examples/async", "tests/async_var_initializer.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("VarInitializer.gsx");
    entries[entries.len - 1].files[1] = gs::store("VarInitializer.js");
    entries[entries.len - 1].files[2] = gs::store("capabilities.goose");
    add("async-mutable-assignment", "ExampleAsyncMutableAssignment", "Saved async local assignments", "Async",
        "examples/async/MutableAssignment.gsx", "",
        "Replace integer and boolean locals across waits while retaining immutable snapshots and loop-local initialization.",
        "Code-only runtime example with actual native/Wasm execution and deferred JavaScript comparisons. Async replacement RHS requires explicit await; += keeps its existing sequencing-consumer behavior. Bounded text replacement has its own example; escaping captures and general mutable dataflow remain unsupported.", "B004", "", "examples/async", "tests/async_mutable_assignment.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("MutableAssignment.gsx");
    entries[entries.len - 1].files[1] = gs::store("MutableAssignment.js");
    entries[entries.len - 1].files[2] = gs::store("capabilities.goose");
    add("async-latest", "ExampleAsyncLatest", "Preview ready async results", "Async and safety",
        "examples/async_latest/Component.gsx", "",
        "Preview a current ready async value and retain a published sibling while coherent refresh is pending.",
        "Bounded private static async-view event/control previews and direct rendered pending status, including readonly scalar prop forwarding. Native/O2 and generated clients with a mocked DOM host check queued text, ready/retained boolean values, pending source/result/memo status, cancellation and independent static siblings. No browser-engine, UI-boundary or general suspension claim; the JavaScript comparison remains an explicit snapshot helper. Code-only.", "B002", "", "examples", "tests/async_latest.py");
    entries[entries.len - 1].file_count = 4;
    entries[entries.len - 1].files[0] = gs::store("async_latest/Component.gsx");
    entries[entries.len - 1].files[1] = gs::store("async/Parallel.gsx");
    entries[entries.len - 1].files[2] = gs::store("async/signal-capabilities.goose");
    entries[entries.len - 1].files[3] = gs::store("async_latest/Comparison.js");
    add("server-function-flush", "ExampleServerFunctionFlush", "Flush across a server-function request", "Async and safety",
        "examples/server_functions/FlushComponent.gsx", "",
        "Publish local callback writes inline while generated scalar RPC replacements retain their prior coherent view.",
        "Code-only static async-view source group. Native and generated-client Wasm checks cover direct events and void component callbacks, two inline DOM-before-effect publications, exact typed POST encoding, queued newer input, supersession and disposal. Actual Chromium/Firefox checks over loopback HTTP verify cancellation reaching a controlled native backend; this is not a production deployment claim. Actions/onSettled, collections and dynamic ownership remain excluded.", "B002, B016", "", "examples/server_functions", "tests/server_function_flush.py");
    entries[entries.len - 1].file_count = 4;
    entries[entries.len - 1].files[0] = gs::store("FlushComponent.gsx");
    entries[entries.len - 1].files[1] = gs::store("Functions.gsx");
    entries[entries.len - 1].files[2] = gs::store("Server.gsx");
    entries[entries.len - 1].files[3] = gs::store("capabilities.goose");
    add("keyed-membership", "ExampleKeyedMembership", "Atomic keyed task and output membership", "Async and safety",
        "examples/ownership/KeyedMembership.goose", "",
        "Retain keyed identities and publish new task/output membership only after complete admission.",
        "Code-only internal runtime trace requiring the framework source context. Generic typed tasks, integer keys and 1–31 rows share one canonical live scope. Native/O2 Wasm checks cover retained identities, partial admission rollback, cancellation/drain/reap, captured-row task completion, parent-scoped duplicate keys, bottom-up nested reclaim, fresh generations and disposal. Replaced or disposed authorities cannot resolve a current task. This is a foundation for runtime-sized GSX ownership, not that compiler integration or pending SSR support.", "B002, B007", "", "examples/ownership", "tests/keyed_membership.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("KeyedMembership.goose");
    entries[entries.len - 1].files[1] = gs::store("NestedKeyedMembership.goose");
    add("row-state", "ExampleRowState", "Local state in runtime-sized rows", "Reactivity",
        "examples/reactivity/RowState.gsx", "",
        "Pass local counters through two child components and observe their derived values.",
        "Code-only client-collection profile. Executed O2 Wasm checks queued increments, readonly memos, keyed reorder and prop retention, removed-row rejection, fresh seeds after reinsertion and disposal. i64/bool local signals and readonly forwarded scalar props use the existing generation and host protocol. Local scalar effects run after all DOM bindings publish, with equality suppression and generation ownership. Scalar helper handles clean up before rerun/removal and during disposal, including reentrant disposal while setup returns. Component onSettled runs once per row generation, with committed reads, continuation writes and scalar owned cleanup pairs. Setup handles release in reverse order on removal/disposal, including disposal during acquisition. Direct row event onFlush/onSettled registrations preserve cross-row call order, separate flush updates, settled snapshots and atomic capacity rejection. Named void row functions group event/setup actions, and synchronous row events accept one captured integer/boolean argument; nested and repeated calls retain source diagnostics and distinct registrations. Nested lifecycle callbacks preserve settled snapshots and child-capacity reservation, including rejection without starving earlier registrations. The supporting helper traces lifetimes; root lifecycle, real async tasks, stream subscriptions, nested lists and SSR remain open.", "B002, B010", "", "examples/reactivity", "tests/row_state.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("RowState.gsx");
    entries[entries.len - 1].files[1] = gs::store("row-state-effects.goose");
    add("async-collection-rows", "ExampleAsyncCollectionRows", "Async results in keyed rows", "Async and safety",
        "examples/async_rows/Rows.gsx", "",
        "Keep one async result per row generation while keys retain their requests through reorder.",
        "Code-only private client-collection profile. One direct i64 item-member argument and i64 result per keyed row, at most 32 live rows. Changed arguments publish coherent row props/results and cancel superseded work. Generated O2 Wasm in Chromium checks Loading visibility, valid zero, out-of-order completion, retained DOM and requests, prop replacement, retained-content row refresh, supersession, stale removal/reinsertion, cancellation, disposal and unhandled failure reporting. A lexical Errored per row handles safe FailureInfo/retry while siblings continue; stale retry attempts reject. Without Errored, failure closes the containing owner. Scalar locals, async-derived memos/effects, synchronous scalar cleanup and successful-content setup compose with async rows. Readiness, retained refresh values, same-result error recovery, cleanup and DOM-before-effect ordering are checked. Named row handlers and pending-aware onFlush/onSettled queues preserve capacity and generation authority while ready siblings progress. Wider captures, shared mutation transactions, native collection rendering and SSR/resumption remain open.", "B002, B004, B010", "", "examples/async_rows", "tests/async_collection_rows.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("Rows.gsx");
    entries[entries.len - 1].files[1] = gs::store("Functions.gsx");
    entries[entries.len - 1].files[2] = gs::store("capabilities.goose");
    add("collection-flush-scopes", "ExampleCollectionFlushScopes", "Flush staged collection updates", "Async and safety",
        "examples/reactivity/CollectionFlushScopes.gsx", "",
        "Drain staged drafts and capture scalar results before publication using the canonical flush block.",
        "Code-only experimental client-collection profile. Executed O2 Wasm checks nested scopes, committed bool/i64 result snapshots, queued receiving writes, earlier valid draft retention after duplicate rejection, row-generation tail abort and disposal. No native/SSR, latest, held async work or active raw-draft borrow reentrancy is claimed.", "B002, B010, B013", "", "examples/reactivity", "tests/collection_flush_scopes.py");
    entries[entries.len - 1].file_count = 1;
    entries[entries.len - 1].files[0] = gs::store("CollectionFlushScopes.gsx");
    add("lifecycle-callbacks", "ExampleLifecycleCallbacks", "Callbacks after flush and settlement", "Async and safety",
        "examples/async/LifecycleFlushCallbacks.gsx", "",
        "Run ordered one-shot callbacks after publication or after the owner settles.",
        "Code-only static-owner foundation. Native and executed O2 Wasm checks cover SSR inertness/client setup, ordered onFlush while a request is held, DOM-before-effects, onSettled prewrite reads and disposal. Default and action profile controls also run; bounded queue rejection preserves prior writes. Callback bodies use existing scalar or bounded string signals. Dynamic/UI boundaries, collections, borrowed captures, cleanup and nested flush scopes remain outside this foundation; B002 stays open.", "B002", "", "examples/async", "tests/lifecycle_flush_callbacks.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("LifecycleFlushCallbacks.gsx");
    entries[entries.len - 1].files[1] = gs::store("CallbackFlushViewFunctions.gsx");
    entries[entries.len - 1].files[2] = gs::store("signal-capabilities.goose");
    add("action-flush", "ExampleActionFlush", "Flush local state while an action is pending", "Async and safety",
        "examples/actions/ActionFlush.gsx", "",
        "Publish ordinary local event writes inline while a server action retains its pending result.",
        "Code-only static action owner. Native and generated O2 Wasm checks cover statement and return-valued flush, DOM-before-effects, queued tail writes, busy submission rejection, response settlement and disposal. Action-launch prefixes still reject flush; this does not add onFlush, onSettled or full async transactions. The Wasm proof uses a controlled fetch and minimal DOM host, not a browser engine.", "B002, B014", "", "examples/actions", "tests/action_flush.py");
    entries[entries.len - 1].file_count = 4;
    entries[entries.len - 1].files[0] = gs::store("ActionFlush.gsx");
    entries[entries.len - 1].files[1] = gs::store("OptimisticFunctions.gsx");
    entries[entries.len - 1].files[2] = gs::store("OptimisticServer.gsx");
    entries[entries.len - 1].files[3] = gs::store("OptimisticBackend.goose");
    add("nested-async-records", "ExampleNestedAsyncRecords", "Nested async record results", "Async and safety",
        "examples/async_records/NestedViewComponent.gsx", "",
        "Return a bounded nested record with owned text, then resume and refresh it in the browser.",
        "Local standalone/async-view depth-two records with at most eight scalar leaves. Native and actual Wasm resumption/refresh checks; nested server/action codecs and collection results remain unsupported. Code-only.", "B004, B009", "", "examples/async_records", "tests/nested_async_view.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("NestedViewComponent.gsx");
    entries[entries.len - 1].files[1] = gs::store("NestedViewFunctions.gsx");
    entries[entries.len - 1].files[2] = gs::store("NestedViewSupport.goose");
    add("async-view-enum-fields", "ExampleAsyncViewEnumFields", "Enum fields in an authored async-view record", "Async and safety",
        "examples/async_records/EnumFieldsView.gsx", "",
        "Render a bounded authored record with a nominal fieldless enum through the private async-view profile.",
        "Code-only source group. Authored enum record fields use the existing ordinal-cell and owned-record paths in a static private async-view, with native/Wasm refresh evidence. Foreign enum-record adapters, actions, collections and public RPC remain outside this example; no new wire format or runtime-global storage is introduced.", "B009", "", "examples", "tests/async_enum_fields_view.py");
    entries[entries.len - 1].file_count = 4;
    entries[entries.len - 1].files[0] = gs::store("async_records/EnumFieldsView.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_records/EnumFieldsFunctions.gsx");
    entries[entries.len - 1].files[2] = gs::store("async_records/enum_modes.goose");
    entries[entries.len - 1].files[3] = gs::store("async/capabilities.goose");
    add("scalar-enum-signals", "ExampleScalarEnumSignals", "Scalar enum async-view signals", "Async and safety",
        "examples/async_records/ScalarEnumView.gsx", "",
        "Refresh awaited and immediately completed nominal enum signals in the private async-view profile.",
        "Code-only source group. Scalar enum ordinals are validated before owner publication and converted through the existing nominal member table on awaited and immediate paths. Server/RPC codecs, actions, collections and foreign enum-record adapters remain outside this example; no new ABI or storage is introduced.", "B009", "", "examples", "tests/async_scalar_enum_view.py");
    entries[entries.len - 1].file_count = 4;
    entries[entries.len - 1].files[0] = gs::store("async_records/ScalarEnumView.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_records/ScalarEnumFunctions.gsx");
    entries[entries.len - 1].files[2] = gs::store("async_records/enum_modes.goose");
    entries[entries.len - 1].files[3] = gs::store("async/capabilities.goose");
    add("resource-contracts", "ExampleResourceContracts", "Consuming native resources", "Async and safety",
        "examples/resources/ResponseBody.gsx", "",
        "Inspect an open native handle before consuming it, then automatically close unused handles.",
        "Synchronous native page initialization only. The in-memory adapter illustrates non-consuming boolean inspection, consumption and cleanup; no HTTP fetch, browser interaction or async resource ownership is provided.", "B050", "", "examples/resources", "tests/resource_contracts.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("ResponseBody.gsx");
    entries[entries.len - 1].files[1] = gs::store("body_adapter.goose");
    add("keyed-callbacks", "ExampleKeyedCallbacks", "Typed callbacks in keyed rows", "Composition",
        "examples/reactivity/KeyedCallbacks.gsx", "/demos/keyed-callbacks",
        "Forward a parent operation through keyed rows and preserve each row's own callback state across reordering.",
        "Bounded synchronous callback props and row-local handlers. Retired row generations reject events. Escaping and async callbacks remain unsupported.", "B011", "", "", "tests/keyed_callbacks.py");
    add("keyed-context-callbacks", "ExampleKeyedContextCallbacks", "Inherited operations in keyed rows", "Composition",
        "examples/reactivity/KeyedContextCallbacks.gsx", "/demos/keyed-context-callbacks",
        "Resolve the nearest row callback while keeping parent-owned and row-owned state separate.",
        "Synchronous typed from requirements use rendered ancestry. Reordering retains row state; removed generations cannot dispatch inherited callbacks. Missing or incompatible providers reject at compile time. Returning context remains unsupported inside keyed rows; async and escaping callbacks remain unsupported.", "B011", "", "", "tests/keyed_context_callbacks.py");
    add("record-leaf-updates", "ExampleRecordLeafUpdates", "Independent record field output", "Reactivity",
        "examples/reactivity/LeafTracking.gsx", "/demos/record-leaf-updates",
        "Change one record field while keeping unrelated direct field output unchanged.",
        "The default synchronous compiler filters scalar field DOM writes. Mixed expressions, helpers, effects and async views retain conservative whole-record invalidation; this is not a general store subscription API.", "B013", "", "", "tests/leaf_tracking.py");
    add("nested-record-leaf-updates", "ExampleNestedRecordLeafUpdates", "Nested record field output", "Reactivity",
        "examples/reactivity/NestedLeafTracking.gsx", "/demos/nested-record-leaf-updates",
        "Compare complete record replacements while publishing only the changed nested scalar output.",
        "The synchronous compiler distinguishes complete paths such as home.city and office.city. Native/Wasm checks cover strings, integers, booleans, the high mask bit and conservative fallback beyond 64 paths. Effects and memos keep whole-record dependencies.", "B013", "", "", "tests/nested_leaf_tracking.py");
    add("returning-callbacks", "ExampleReturningCallbacks", "Returning callback props", "Composition",
        "examples/components/ReturningCallback.gsx", "/demos/returning-callbacks",
        "Pass a pure integer projection to a child while retaining the parent's captured signal dependencies.",
        "Default synchronous fn(i64) -> i64 callbacks with one return expression. The compiler specializes the projection; helper calls, resource captures, event projections, escaping functions and async callbacks remain unsupported.", "B011", "", "", "tests/returning_callbacks.py");
    add("returning-context-callback", "ExampleReturningContextCallback", "Returning callbacks through context", "Composition",
        "examples/components/ReturningContextCallback.gsx", "/demos/returning-context-callback",
        "Resolve a pure returning callback from the nearest ancestor and keep captured parent state reactive.",
        "Default synchronous from callbacks support the same bounded scalar signatures as returning props. Nearest rendered ancestry wins and the original declaring component retains ownership; keyed and async profiles, escaping callbacks and helper/resource calls remain unsupported.", "B011", "", "", "tests/returning_context_callbacks.py");
    add("returning-callback-scalars", "ExampleReturningCallbackScalars", "Scalar returning projections", "Composition",
        "examples/components/ReturningCallbackScalars.gsx", "/demos/returning-callback-scalars",
        "Project integers, booleans and owned UTF-8 strings, including calculations with no explicit argument.",
        "Synchronous scalar inputs/results with one pure return expression. Native-image resumption and exact Wasm binding updates are checked; Escaping functions, helper/resource calls, event projections and async callbacks remain unsupported; imported-enum and declared-record inputs have separate examples.", "B011", "", "", "tests/returning_callback_scalars.py");
    add("returning-record-projections", "ExampleReturningRecordProjection", "Record-input returning projections", "Composition",
        "examples/components/ReturningRecordProjection.gsx", "/demos/returning-record-projections",
        "Project nominal nested record inputs into scalar, boolean and owned UTF-8 child output while the parent retains captured signals.",
        "Synchronous pure one-return callbacks accept the declared record type and preserve captured threshold dependencies. Native-image resumption, exact Wasm updates and nominal mismatch rejection are checked; helper calls, escaping functions, event projections and async callbacks remain unsupported.", "B009, B011", "", "", "tests/returning_record_projection.py");
    add("returning-enum-projections", "ExampleReturningEnumProjection", "Enum-input returning projections", "Composition",
        "examples/components/ReturningEnumProjection.gsx", "/demos/returning-enum-projections",
        "Project a nominal imported enum into scalar child output while retaining a captured parent dependency.",
        "Synchronous pure one-return callbacks accept a nominal imported fieldless enum and return an existing scalar. Native-image resumption, enum/equal-assignment updates, captured offset updates and nominal mismatch rejection are checked; helper calls, escaping functions, event projections and async callbacks remain unsupported.", "B011", "", "examples", "tests/returning_enum_projection.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("components/ReturningEnumProjection.gsx");
    entries[entries.len - 1].files[1] = gs::store("server_enums/messages.goose");
    add("returning-enum-results", "ExampleReturningEnumResult", "Enum-result returning projections", "Composition",
        "examples/components/ReturningEnumResult.gsx", "/demos/returning-enum-results",
        "Return a nominal imported enum from a pure child projection while retaining parent dependencies.",
        "Synchronous pure one-return callbacks accept a nominal imported fieldless enum as the result. Native-image resumption, enum/equal-assignment updates, captured dependency updates and nominal mismatch rejection are checked; helper calls, escaping callbacks, event projections and async callbacks remain unsupported.", "B011", "", "examples", "tests/returning_enum_result.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("components/ReturningEnumResult.gsx");
    entries[entries.len - 1].files[1] = gs::store("server_enums/messages.goose");
    add("effect-captured-cleanup", "ExampleEffectCapturedCleanup", "Registration-time cleanup captures", "Reactivity",
        "examples/reactivity/EffectCapturedCleanup.gsx", "",
        "Retain integer and boolean helper arguments from the registration that created each cleanup handle.",
        "Code-only support-module example with native inert SSR and actual Wasm lifecycle proof. Reverse cleanup, equal-trigger suppression and DOM-before-effects remain; bounded text captures have a separate example, while record and async captures remain unsupported.", "B008", "", "examples/reactivity", "tests/effect_captured_cleanup.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("EffectCapturedCleanup.gsx");
    entries[entries.len - 1].files[1] = gs::store("effect-captured-support.goose");
    add("effect-text-cleanup", "ExampleEffectTextCleanup", "Owned text cleanup captures", "Reactivity",
        "examples/reactivity/EffectTextCleanup.gsx", "",
        "Retain owned Unicode cleanup arguments from registration even when an ambient label changes before the effect runs again.",
        "Code-only support-module example with native inert SSR and executed Wasm lifecycle proof. Changed triggers release saved arguments in reverse order; disposal releases each active registration once. Async profiles, record captures and general escaping closures remain unsupported.", "B008", "", "examples/reactivity", "tests/effect_text_cleanup.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("EffectTextCleanup.gsx");
    entries[entries.len - 1].files[1] = gs::store("effect-text-support.goose");
    add("fragments", "ExampleFragments", "Fragments and sibling returns", "Reactivity",
        "examples/reactivity/Fragment.gsx", "/fragments",
        "Group sibling elements with <>...</> and return the group directly without adding a wrapper node.",
        "Anonymous fragments in supported GSX rendering paths, including nested and parenthesized forms. This example compares native/Wasm state and verifies sibling DOM structure; no keyed or attributed Fragment API is supplied.", "B198", "", "", "tests/core_examples.mjs", "build/example-verification/fragments.json", "fragments", "wasm-browser");
    add("effect-cleanup", "ExampleEffectCleanup", "Effect calls and cleanup", "Reactivity",
        "examples/reactivity/EffectCleanup.gsx", "/effect-cleanup",
        "Call ordinary Goose helpers from an effect and retain a scalar handle for cleanup before rerun or disposal.",
        "Synchronous triggers support multiple explicit scalar-handle cleanup registrations. They run in reverse registration order before a changed apply or disposal; equal writes retain the active resources. Effects run after DOM publication, not during native SSR. Async cleanup, general captures and dynamic ownership remain separate.", "B194, B294, B008", "", "", "tests/core_examples.mjs", "build/example-verification/effect-cleanup.json", "effect-cleanup", "wasm-browser");
    add("effect-bool-cleanup", "ExampleEffectBoolCleanup", "Typed cleanup payloads", "Reactivity",
        "examples/reactivity/EffectBoolCleanup.gsx", "",
        "Retain a boolean cleanup payload with an explicit type annotation and release it before the next effect or disposal.",
        "Code-only support-module example with actual native/Wasm lifecycle proof. Uses the existing explicit cleanup block; text/record payloads, arbitrary captures and async cleanup remain unsupported.", "B008", "", "examples/reactivity", "tests/effect_bool_cleanup.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("EffectBoolCleanup.gsx");
    entries[entries.len - 1].files[1] = gs::store("effect-bool-support.goose");
    add("effect-support", "ExampleEffectSupport", "Goose effect support module", "Reactivity",
        "examples/reactivity/effect-support.goose", "",
        "The ordinary Goose resource table used by the effect cleanup example.",
        "Supporting module, not a standalone application. It is compiled and exercised by the effect-cleanup example's native/Wasm/browser proof; this page displays the exact shared file rather than a second copy.", "B194, B008");
    add("conditional-memo", "ExampleConditionalMemo", "Selected memo dependencies", "Reactivity",
        "examples/reactivity/ConditionalMemo.gsx", "/conditional-memo",
        "A synchronous conditional memo observes its selector and selected branch; inactive edits leave that memo unevaluated.",
        "Direct and directly nested conditional masks retain conservative unions for schemas. Wrapped, opaque and async expressions keep their existing conservative path. This is not a general dynamic reactive graph.", "B195, B006", "", "", "tests/core_examples.mjs", "build/example-verification/conditional-memo.json", "conditional-memo", "wasm-browser");
    add("wrapped-conditional-memo", "ExampleWrappedConditionalMemo", "Wrapped conditional memo dependencies", "Reactivity",
        "examples/reactivity/WrappedConditionalMemo.gsx", "",
        "Track selected branch dependencies through unary, eager, logical, opaque-helper and short-circuit expressions.",
        "Code-only default synchronous proof. Wrapped conditional expressions preserve selected-branch evaluation counts; opaque helper calls remain conservative, and logical short-circuiting guards an unsafe division. Scalar native/Wasm host checks are included; this example makes no DOM or browser-runtime claim and is not a general dynamic reactive graph.", "B006", "", "examples/reactivity", "tests/wrapped_conditional_memo.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("WrappedConditionalMemo.gsx");
    entries[entries.len - 1].files[1] = gs::store("conditional_helpers/conditional_helpers.goose");
    add("untracked-conditional-memo", "ExampleUntrackedConditionalMemo", "Untracked conditional memo safety", "Reactivity",
        "examples/reactivity/UntrackedConditionalMemo.gsx", "",
        "Preserve conservative dependency unions when conditional selectors use untrack or arrive through live component props and context.",
        "Code-only default synchronous proof. Active masks are disabled for untracked and live prop/context expressions so delayed mask reevaluation cannot select a stale branch; pure source/memo conditionals retain bounded masks. Native/Wasm lifecycle checks cover direct, forwarded, context and opaque-helper paths; this is not a general dynamic reactive graph or browser-runtime claim.", "B006", "", "examples/reactivity", "tests/untracked_conditional_memo.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("UntrackedConditionalMemo.gsx");
    entries[entries.len - 1].files[1] = gs::store("conditional_helpers/conditional_helpers.goose");
    add("logical-conditional-memo", "ExampleLogicalConditionalMemo", "Short-circuit memo dependencies", "Reactivity",
        "examples/reactivity/LogicalConditionalMemo.gsx", "",
        "Keep boolean RHS dependencies inactive until the left operand needs them, including nested logical and guarded expressions.",
        "Code-only synchronous fixed-owner proof. Native and executed O2 Wasm check exact values/evaluations, checked SSR text, queued publication, disposal and conservative untrack/prop/context/helper guards. Reuses existing masks without a dynamic graph, async-view change or measured performance claim.", "B006", "", "examples/reactivity", "tests/logical_conditional_memo.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("LogicalConditionalMemo.gsx");
    entries[entries.len - 1].files[1] = gs::store("conditional_helpers/conditional_helpers.goose");
    add("string-store", "ExampleStringStore", "Strings in record stores", "Reactivity",
        "examples/reactivity/StringStore.gsx", "/string-store",
        "Update owned UTF-8 fields in a flat record draft and pass the live record to a typed child component.",
        "Default resumable flat records with bounded strings, integers and booleans; committed reads and whole-record publication remain. No nested stores, field-level tracking or general collection drafts.", "B196, B009, B013", "", "", "tests/core_examples.mjs", "build/example-verification/string-store.json", "string-store", "wasm-browser");
    add("props", "ExampleProps", "Live component props", "Composition",
        "examples/reactivity/examples/ReactiveProps.gsx", "/solid/examples/props",
        "A parent signal stays live through nested components and expression props.",
        "Runnable GSX with read-only integer props. Static synchronous fn(i64) owner callbacks are covered by the callbacks example; keyed-row, async, dynamic and general inherited/context APIs are outside this example.", "B042, B011", "", "", "tests/solid_examples.mjs", "build/example-verification/props.json", "props", "wasm-browser");
    add("callbacks", "ExampleCallbacks", "Typed callback props", "Composition",
        "examples/reactivity/examples/Callbacks.gsx", "/solid/examples/callbacks",
        "A typed callback prop is specialized into the owning component's event graph.",
        "Static callback props forward through the owning component and are covered by native/Wasm host checks. Keyed, async and collection callback forwarding remain rejected in this bounded slice.", "B011", "", "", "tests/component_callbacks.mjs", "build/example-verification/callbacks.json", "callbacks", "wasm-host");
    add("keyed", "ExampleKeyed", "Keyed records and local state", "Composition",
        "examples/reactivity/examples/KeyedUsers.gsx", "/solid/examples/keyed",
        "Edit and reorder records while retaining keyed child state and browser input.",
        "Runnable bounded GSX slice: eight slots per list, scalar records and whole-item tracking. No nested lists or general async row ownership.", "B009, B010", "", "", "tests/keyed.mjs", "build/example-verification/keyed.json", "keyed", "wasm-browser");
    add("keyed-enum-fields", "ExampleKeyedEnumFields", "Enum fields in keyed rows", "Composition",
        "examples/server_enums/KeyedEnum.gsx", "",
        "Render and update a nominal fieldless enum as ordinary keyed-row data while integer keys retain row identity.",
        "Code-only bounded keyed source. Enum fields use existing validated ordinal storage and whole-record reconciliation; the key selector remains i64-only in this example. Native and actual Wasm proof covers enum update, row-local state, reorder retention and stale-generation rejection.", "B009, B010", "", "examples/server_enums", "tests/enum_keyed.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("KeyedEnum.gsx");
    entries[entries.len - 1].files[1] = gs::store("messages.goose");
    add("keyed-text-keys", "ExampleKeyedTextKeys", "Unicode keys retaining row state", "Composition",
        "examples/reactivity/KeyedTextKeys.gsx", "",
        "Use a direct string field as keyed row identity, retaining local state and DOM nodes across reordering.",
        "Code-only source with native, executed-Wasm and Chromium/Firefox checks. Live UTF-8 bytes determine identity; duplicate keys reject transactionally and a renamed key receives a fresh generation. Eight slots per list remain bounded; nested lists, dynamic async rows and arbitrary key expressions are outside this slice. The integer-only diagnostic group_key accessor asserts for text groups.", "B010, B009", "", "", "tests/keyed_text_keys.py");
    add("stores", "ExampleStores", "Owner-controlled draft updates", "Composition",
        "examples/reactivity/StoreUpdate.gsx", "/solid/examples/stores",
        "Edit a source through a scoped working draft while normal readers retain committed values until publication.",
        "First bounded default-backend draft-update slice. Supported edits are checked by the compiler; this is not general nested stores, field-level tracking, asynchronous draft work or arbitrary helper ownership analysis.", "B013, B009, B010", "", "", "tests/store_updates_runtime.mjs", "build/example-verification/store.json", "store", "wasm-host");
    add("forms", "ExampleForms", "Select, radio and submission", "Composition",
        "examples/forms/Preferences.gsx", "/forms",
        "Edit text, select a plan and choose a radio option, then submit the current signal values without navigating away.",
        "Default static profile with owned strings, direct static options, named radio groups and native required validation. Submit saves local signal state; this is not a server mutation, persistence layer, FormData API or general async/keyed form system.", "B151, B152, B153, B012", "", "", "tests/forms_browser.mjs", "build/example-verification/forms.json", "forms", "wasm-browser");
    add("focus-events", "ExampleFocusEvents", "Focus and blur state", "DOM and forms",
        "examples/forms/Focus.gsx", "/focus-events",
        "Track a focused field and touched state with no-argument onFocus/onBlur handlers.",
        "Bounded synchronous DOM-events increment: focus and blur stage ordinary signal writes, publish through the existing microtask commit, and retain the input DOM node. Typed event payloads, async owners, keyed rows and collections remain unsupported.", "B323, B012", "", "", "tests/focus.mjs", "build/focus-events/checks.json", "focus-events", "wasm-browser");
    add("checkbox", "ExampleCheckbox", "Typed checkbox events", "Composition",
        "examples/reactivity/examples/Checkbox.gsx", "/solid/examples/checkbox",
        "A native checkbox passes a typed checked value to Goose; staged source writes update the checked property and dependent text.",
        "First default-profile checkbox slice, not general forms. Static checkbox types and checked property bindings only; text inputs, submit handling, async/collection events and general browser event objects remain unsupported.", "B012", "", "", "tests/checkbox_events.mjs");
    add("bool-callbacks", "ExampleBoolCallbacks", "Boolean props and callbacks", "Composition",
        "examples/reactivity/examples/BoolCallbacks.gsx", "/solid/examples/bool-callbacks",
        "A reusable checkbox reads a boolean prop and passes typed changes back to its owning component.",
        "Static read-only bool props and compiler-specialized fn(bool) callbacks. No escaping closures, keyed-row, async or collection callbacks are supplied.", "B009, B011, B012", "", "", "tests/bool_callbacks.mjs", "build/example-verification/bool-callbacks.json", "bool-callbacks", "wasm-browser");
    add("modules", "ExampleApplicationModules", "Shared components and Goose helpers", "Composition",
        "examples/modules/app.gsx", "/demos/modules",
        "Import a shared component, its record type and an ordinary Goose arithmetic helper.",
        "Local GSX imports share components and record types; ordinary Goose package imports expose checked scalar, enum and bounded text helpers on native and Wasm. The example renders an imported Card and a helper result. Relative pure Goose helper closures are checked transitively; native capabilities and richer signatures remain outside this slice.", "B099", "", "examples/modules", "tests/application_features_browser.mjs", "build/example-verification/modules.json", "modules", "wasm-browser");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("app.gsx");
    entries[entries.len - 1].files[1] = gs::store("shared/card.gsx");
    entries[entries.len - 1].files[2] = gs::store("helpers/math.goose");
    add("imported-record", "ExampleImportedRecord", "Goose helpers returning records", "Composition",
        "examples/modules/record-result/App.gsx", "/demos/imported-record",
        "Return related values from an ordinary Goose helper and use the result as a live readonly component prop.",
        "The compiler calls the helper once and copies its flat integer/boolean result into normal GSX record storage. Module-qualified record identities remain distinct. Text/nested result fields and native/transitive package capabilities are outside this slice. The record-arguments example demonstrates passing these values back to Goose helpers.", "B099, B009", "", "examples/modules/record-result", "tests/application_features_browser.mjs", "build/example-verification/imported-record.json", "imported-record", "wasm-browser");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("App.gsx");
    entries[entries.len - 1].files[1] = gs::store("helpers/metrics.goose");
    add("imported-enum-record", "ExampleImportedEnumRecord", "Imported enum fields in Goose records", "Modules",
        "examples/async_imports/EnumRecord.gsx", "",
        "Return a nominal imported fieldless enum inside a bounded Goose record and render its owned fields through a synchronous helper.",
        "Default synchronous profile only. Imported fieldless enums retain nominal identity alongside bounded integer and UTF-8 fields; malformed tags and same-shaped foreign enums are rejected before publication. Async-view, server-action, collection and RPC combinations remain outside this slice.", "B009, B099", "", "examples/async_imports", "tests/imported_enum_record.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("EnumRecord.gsx");
    entries[entries.len - 1].files[1] = gs::store("enum_record_helpers.goose");
    add("imported-record-text", "ExampleImportedRecordText", "Goose records with text results", "Composition",
        "examples/modules/record-text/App.gsx", "/imported-record-text",
        "Return a bounded UTF-8 name with scalar fields from an ordinary Goose helper.",
        "Literal u8[..N] fields with N from 1 through 256 copy their live bytes into owned Gander strings after capacity and UTF-8 checks. The default synchronous bridge preserves nominal record identity and calls the helper once. Text-bearing record parameters use the checked copy bridge shown in the record-text-arguments example. Nested fields, raw arrays and slices are unsupported.", "B099, B009", "", "examples/modules/record-text", "tests/imported_record_text_browser.mjs", "", "", "wasm-browser");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("App.gsx");
    entries[entries.len - 1].files[1] = gs::store("helpers/people.goose");
    add("record-arguments", "ExampleRecordArguments", "Goose helpers accepting records", "Composition",
        "examples/modules/record-args/App.gsx", "/demos/record-arguments",
        "Pass typed records to ordinary Goose helpers and use their record or scalar results in reactive expressions.",
        "Flat integer/boolean records preserve module-qualified nominal identity. Generated adapters construct owned foreign values and invoke each helper once; ordinary memo equality retains unchanged work. Mixed scalar, enum and text signatures remain supported. Bounded text fields also cross through checked owned copies; nested values and collections remain outside this slice.", "B293, B099, B009", "", "examples/modules/record-args", "tests/application_features_browser.mjs", "build/example-verification/record-arguments.json", "record-arguments", "wasm-browser");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("App.gsx");
    entries[entries.len - 1].files[1] = gs::store("helpers/summaries.goose");
    add("record-text-arguments", "ExampleRecordTextArguments", "Goose helpers accepting text records", "Composition",
        "examples/modules/record-text-args/App.gsx", "/demos/record-text-arguments",
        "Copy owned UTF-8 fields into the imported nominal Goose record before invoking a helper.",
        "Flat records with literal u8[..N] fields, N from 1 through 256, retain live byte length. A capacity guard fails before the helper call rather than truncating or borrowing. This example uses safe exact-capacity and empty values; oversized input is a checked assertion failure, not recoverable UI validation.", "B099, B009", "", "examples/modules/record-text-args", "tests/imported_record_text_parameters.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("App.gsx");
    entries[entries.len - 1].files[1] = gs::store("helpers/people.goose");
    add("keyed-checkbox", "ExampleKeyedCheckbox", "Checkbox state in keyed rows", "Composition",
        "examples/reactivity/examples/KeyedCheckbox.gsx", "/demos/keyed-checkbox",
        "Keep checkbox state with each task key while rows move, disappear and return.",
        "A row owns its boolean signal and receives checked events with generation validation. Reordering retains its state and DOM; a removed row rejects late events. This is the bounded default keyed profile, with flat records and up to eight rows. Async/keyed and experimental collection form events remain unsupported.", "B012, B010", "", "", "tests/application_features_browser.mjs", "build/example-verification/keyed-checkbox.json", "keyed-checkbox", "wasm-browser");
    add("nested-records", "ExampleNestedRecords", "Nested record values", "Composition",
        "examples/records/NestedProfile.gsx", "/demos/nested-records",
        "Pass a nested record as a live readonly prop and replace a nested member through an owner draft.",
        "Default synchronous value records support previously declared nested types, whole-object dependencies and whole-member replacement. Nesting and expanded shape are bounded. Recursive/reference graphs and nested async/RPC/keyed collections are unsupported.", "B009, B013", "", "", "tests/application_features_browser.mjs", "build/example-verification/nested-records.json", "nested-records", "wasm-browser");
    add("nested-draft", "ExampleNestedDraft", "Nested record draft updates", "Composition",
        "examples/records/NestedDraft.gsx", "/nested-draft",
        "Update nested text, boolean and integer fields in one synchronous record draft.",
        "Declared nested record paths preserve current-draft reads and stage one whole-record replacement. Dependency tracking stays whole-record. Indexed nested list paths and async drafts are unsupported.", "B009, B013", "", "", "tests/nested_draft_browser.mjs", "", "", "wasm-browser");
    add("nested-collection-draft", "ExampleNestedCollectionDraft", "Nested fields in a collection draft", "Composition",
        "examples/records/NestedCollectionDraft.gsx", "/demos/nested-collection-draft",
        "Update a selected record's nested text and boolean fields in one transactional list draft.",
        "The synchronous bounded record-list profile supports draft[index].record.leaf paths and whole-list publication. Nested lists, variable-size shapes and per-property subscriptions remain unsupported.", "B009, B013", "", "", "tests/nested_collection_draft.py");
    add("indexed-draft", "ExampleIndexedDraft", "Indexed draft edits", "Composition",
        "examples/stores/IndexedDraft.gsx", "/demos/indexed-draft",
        "Edit a selected record field through an indexed draft while keyed rows retain their identity and local state.",
        "Bounded record store slice with checked indexed draft access and keyed reconciliation. Draft edits are checked before publication; invalid indexes trap. Nested record leaf paths are also supported in the synchronous profile; nested lists, arbitrary shapes and async collection producers remain unsupported.", "B013", "", "", "tests/application_features_browser.mjs", "build/example-verification/indexed-draft.json", "indexed-draft", "wasm-browser");
    add("reactive-counter", "ExampleReactiveCounter", "A counter across components", "Composition",
        "examples/components/ReactiveCounter.gsx", "/demos/reactive-counter",
        "Follow x through live props, derive x * 2 in a child, and forward an increment callback back to the owner.",
        "Four synchronous components share one parent-owned signal. Props remain live and read-only; the button forwards a typed fn() operation without copying state. This example does not introduce async or loading boundaries.", "B011, B015", "", "", "tests/component_callbacks.py");
    add("zero-argument-callbacks", "ExampleZeroArgCallbacks", "Zero-argument component callbacks", "Composition",
        "examples/callbacks/ResetButton.gsx", "/demos/callback-reset",
        "A reusable ResetButton invokes a typed callback while the parent owns the count signal.",
        "Synchronous fn() callbacks need no dummy argument. The same parent-owned staged-update and lifetime rules apply as typed scalar/text callbacks. Async callbacks and general effect bodies remain unsupported.", "B011", "", "", "tests/application_features_browser.mjs", "build/example-verification/callback-reset.json", "callback-reset", "wasm-browser");
    add("nested-record-effect", "ExampleNestedRecordEffect", "Nested record effect values", "Reactivity",
        "examples/reactivity/NestedRecordEffect.gsx", "/nested-record-effect",
        "Compare a whole nested record effect with an effect on one integer field.",
        "Nested semantic equality compares live UTF-8, boolean and integer leaves. Effects run after DOM publication and suppress equal triggers. Field expressions retain whole-record dependencies; this does not add property-level subscriptions. Output appears in the browser console.", "B008, B009", "", "", "tests/nested_record_effect_browser.mjs", "", "", "wasm-browser");
    add("record-effect", "ExampleRecordEffect", "Whole-record effects", "Reactivity",
        "examples/reactivity/RecordEffect.gsx", "/demos/record-effect",
        "Observe committed profile records, suppress equal replacements and react when only a text field changes.",
        "Synchronous effects compare semantic flat-record fields and run after DOM publication. The console shows the effect. Nested records, async effects and record arguments to ordinary support helpers remain unsupported.", "B008", "", "", "tests/application_features_browser.mjs", "build/example-verification/record-effect.json", "record-effect", "wasm-browser");
    add("enum-effects", "ExampleEnumEffects", "Imported enum effects", "Reactivity",
        "examples/server_enums/EnumEffect.gsx", "/demos/enum-effects",
        "Trigger a synchronous effect from a nominal imported fieldless enum and suppress equal-member assignments.",
        "Two-file source group using the real messages enum. Native SSR is inert; generated Wasm checks DOM-before-effect ordering, changed/equal assignment behavior, disposal and fail-closed invalid-state handling. Enum cleanup arguments and async/collection effects remain unsupported.", "B008, B009", "", "examples/server_enums", "tests/enum_effect.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("EnumEffect.gsx");
    entries[entries.len - 1].files[1] = gs::store("messages.goose");
    add("nested-record-callback", "ExampleNestedRecordCallback", "Nested record callbacks", "Composition",
        "examples/components/NestedRecordCallback.gsx", "/nested-record-callback",
        "Send an owned nested value from a typed child callback into its parent-owned signal.",
        "Static synchronous fn(Profile) callbacks preserve declared nested string, boolean and integer fields with exact nominal types. Writes stage until commit and equal values suppress publication. Async, keyed-row and escaping callbacks remain unsupported.", "B011, B009", "", "", "tests/nested_record_callback_browser.mjs", "", "", "wasm-browser");
    add("record-callback", "ExampleRecordCallback", "Typed record callbacks", "Composition",
        "examples/components/RecordCallback.gsx", "/demos/record-callback",
        "A child sends a complete typed profile to its parent-owned signal through fn(Profile).",
        "Synchronous flat-record callbacks preserve exact type identity and owned text. Async handlers, keyed-row callbacks and escaping functions remain unsupported.", "B011", "", "", "tests/application_features_browser.mjs", "build/example-verification/record-callback.json", "record-callback", "wasm-browser");
    add("enum-callback", "ExampleEnumCallback", "Typed enum callbacks", "Composition",
        "examples/components/EnumCallback.gsx", "/demos/enum-callback",
        "A reusable locale picker reports a generated Goose enum without converting it to an integer.",
        "Synchronous callbacks use the exact imported enum type for both child and parent. The generated message package supplies the same enum on native and Wasm. Different enum types and scalar handlers are rejected.", "B011, B099", "", "", "tests/application_features_browser.mjs", "build/example-verification/enum-callback.json", "enum-callback", "wasm-browser");
    add("async-signals", "ExampleAsyncSignals", "Async signals in a component", "Async and streams",
        "examples/async/Signals.gsx", "/async-signals",
        "A changing signal starts independent async computations. The component retains its previous view until the new results and derived values are ready together.",
        "Bounded scalar async-view profile: one static component owner, completed native SSR/resumption and owned refresh. Functions come from Parallel.gsx with a separate Goose capability adapter. Dynamic children, Loading/Errored boundaries and richer values are outside this example.", "B004, B002, B007");
    add("async-capacity", "ExampleAsyncCapacity", "Bounded async signal capacity", "Async and streams",
        "examples/async/WideSignals.gsx", "",
        "Keep eight independent async signals in one static owner and publish their completed values coherently.",
        "Source-backed capacity proof for the current async-view profile. The static page and generated job table remain bounded by the 63-field limit; this is code-only until a live preview route is published.", "", "", "", "tests/async_capacity_browser.mjs");
    add("async-record-args", "ExampleAsyncRecordArgs", "Flat records as async arguments", "Async and streams",
        "examples/async_record_args/Component.gsx", "",
        "Pass one declared flat record through local async functions and read the forwarded fields after suspension.",
        "Source-backed bounded record-argument proof. It uses the existing numeric external capability through local async calls; collections, nested records and rich codecs remain outside this slice.", "", "", "examples/async_record_args", "scripts/build-async-record-args.py");
    entries[entries.len - 1].file_count = 4;
    entries[entries.len - 1].files[0] = gs::store("Component.gsx");
    entries[entries.len - 1].files[1] = gs::store("Functions.gsx");
    entries[entries.len - 1].files[2] = gs::store("support.goose");
    entries[entries.len - 1].files[3] = gs::store("conformance.goose");
    add("streaming-output", "ExampleStreamingOutput", "Compiler-generated streaming", "Async and streams",
        "examples/streaming/Component.gsx", "/demos/compiler-streaming",
        "Stream static HTML immediately, fill pending slots as results arrive, then resume completed state in browser Wasm.",
        "Actual GSX-generated typed producers and native HTTP. This initial read-only profile supports six static intrinsic tags, scalar values and at most 32 output regions. Dynamic children, streaming UI boundaries and partial-state activation remain unsupported.", "", "", "examples", "tests/streaming_http.mjs");
    entries[entries.len - 1].file_count = 7;
    entries[entries.len - 1].files[0] = gs::store("streaming/Component.gsx");
    entries[entries.len - 1].files[1] = gs::store("async/Parallel.gsx");
    entries[entries.len - 1].files[2] = gs::store("streaming/support.goose");
    entries[entries.len - 1].files[3] = gs::store("streaming/conformance.goose");
    entries[entries.len - 1].files[4] = gs::store("streaming/native-main.build");
    entries[entries.len - 1].files[5] = gs::store("streaming/native-main.goose");
    entries[entries.len - 1].files[6] = gs::store("streaming/native-server.goose");
    add("streaming-loading", "ExampleStreamingLoading", "Loading in a streamed boundary", "Async and streams",
        "examples/streaming/LoadingComponent.gsx", "/demos/loading-streaming",
        "Keep a static Loading fallback in its output position while the compiled stream continues and later fills that same boundary.",
        "Bounded compiler-generated stream integration: one static Loading child, a static intrinsic fallback and the shared initial deadline. Nested Loading, Show, Errored, dynamic children, partial activation and richer fallback values remain unsupported; direct Reveal ordering is a separate streaming example.", "B005, B020, B026");
    add("streaming-reveal", "ExampleStreamingReveal", "Ordering streamed boundaries", "Async and streams",
        "examples/streaming/RevealComponent.gsx", "",
        "Start sibling requests together while controlling when their streamed content becomes visible.",
        "Direct static Loading slots support sequential, together and natural ordering with visible pending fallbacks. Nested groups, collapsed fallbacks, dynamic membership and partial activation are unsupported.", "B005, B020, B026", "", "", "tests/stream_reveal.mjs");
    add("static-components", "ExampleStaticAsyncComponents", "Static async component composition", "Async and streams",
        "examples/async/StaticComponents.gsx", "/static-components",
        "A parent-driven async child and an independent sibling start requests as soon as their inputs are ready.",
        "Static instances have separate lifetimes; shared-input changes still publish coherently. Four total async signals and 63 fields. Completed SSR resumes without refetch; dynamic mounting, DOM removal, streaming and Loading/Reveal remain unsupported.", "B004, B007", "", "", "tests/static_async_components.mjs");
    add("independent-children", "ExampleIndependentChildren", "Independent async children", "Async and streams",
        "examples/async/IndependentChildren.gsx", "/independent-children",
        "Two instances of the same component start requests independently. Separate updates can publish independently; one shared change stays coherent.",
        "Bounded static child lifetimes: four total async signals, 63 fields and 64 instances. Compiler-generated cancellation and retired-event guards are exercised through lifecycle interop. No dynamic mounting, DOM removal, slot reuse, shared-task cache, Loading/Errored/Reveal or streaming SSR yet.", "B007, B004", "", "", "tests/independent_children.mjs");
    add("conditional-children", "ExampleConditionalChildren", "Conditional async children", "Async and streams",
        "examples/async/ConditionalChildren.gsx", "/conditional-children",
        "Mount one async child only when a synchronous Show condition is true while an independent sibling remains live.",
        "First bounded Show slice: one component child, up to eight nonnested branches, fresh generations on remount and cancellation plus DOM removal on hide. No fallback or render-function child; literal keyed Show replay is a separate extension. This example uses one Show level; nested boolean branches have their own example. Errored/Reveal and streaming combinations remain outside this example. Native/Wasm lifecycle and focused browser evidence are tracked separately from canonical documentation receipts.", "B007, B010, B011", "", "", "tests/conditional_children.mjs");
    add("nested-children", "ExampleNestedChildren", "Nested conditional async children", "Async and streams",
        "examples/async/NestedChildren.gsx", "/nested-children",
        "A conditional child can own another conditional child while the parent branch controls the nested lifetime.",
        "Nested unkeyed boolean Show uses always-live selectors and reserved child slots. Native/Wasm and browser checks cover fresh lifetimes, cancellation and late-result rejection; keyed nested branches, branch-local selectors and arbitrary dynamic component types are unsupported.", "B007, B010, B011");
    add("failure-runtime", "ExampleFailureRuntime", "Owned failure and retry state", "Async and streams",
        "examples/async/FailureRecovery.goose", "",
        "Ordinary Goose retains a safe failure across a retry and rejects a reset capability after recovery.",
        "Internal runtime foundation, not Errored GSX syntax or error rendering. The demonstration completes scope-owned tasks manually; a real adapter would settle them on later event-loop turns. The exact native output is checked during the site build. Generated async owners use the same per-job state, with native/Wasm lifecycle coverage.", "B052, B124", "doc-failure-runtime");
    add("loading", "ExampleLoading", "First readiness and retained refresh", "Async and streams",
        "examples/async/Loading.gsx", "/loading-boundaries",
        "Loading gives a new async child a fallback, then retains its ready content through input changes and refresh. Independent siblings keep progressing.",
        "First bounded nonnested Loading slice: one child owning its async values, static intrinsic fallback, conditional remount reset and completed-only SSR resumption. No nested Loading, reactive/component fallback, external async props, on/reset, Errored/Reveal, pending indicators or streaming SSR. Focused native/Wasm/browser evidence is separate from documentation receipt coverage.", "B005, B004, B007", "", "", "tests/loading.mjs");
    add("boundary-children", "ExampleBoundaryChildren", "Direct built-in boundary children", "Async and streams",
        "examples/async/BoundaryChildren.gsx", "/boundary-children",
        "Nest Loading and Reveal directly, without empty helper components. Zero-field wrappers expose the nearest pending leaf fallback.",
        "Static boundary normalization over existing task ownership, nearest readiness and coherent refresh. Initial native SSR still waits for completed state; pending work is not resumed or streamed.", "B129, B005", "", "", "tests/boundaries_browser.mjs", "build/example-verification/boundary-children.json", "boundary-children", "wasm-browser");
    add("loading-errored", "ExampleLoadingErrored", "Loading around handled errors", "Async and streams",
        "examples/async/LoadingErrored.gsx", "/loading-errored",
        "A handled error is output: Loading reveals the typed error fallback. Retry preserves the fallback and guarded local state; independent siblings continue.",
        "One static Errored; safe completed-error/success resumption, scoped reset and ancestor-gated ranges. No nested errors, Show/For on the page, server-function errors or streaming SSR.", "B130, B005, B052", "", "", "tests/boundaries_browser.mjs", "build/example-verification/loading-errored.json", "loading-errored", "wasm-browser");
    add("reveal-errored", "ExampleRevealErrored", "Reveal with handled errors", "Async and streams",
        "examples/async/RevealErrored.gsx", "/reveal-errored",
        "A handled failure counts as ready output for its Loading slot. Reveal still controls first visibility, then retains released output through retry.",
        "One static Errored can compose with Loading/Reveal, including an outer error guard. Direct Reveal members remain Loading/Reveal; Errored severs membership. First pending-slot ordering is tested in native/Wasm owners; native HTTP resumes completed state only. No Show/For, nested error escalation or streaming.", "B131, B005, B052", "", "", "tests/boundaries_browser.mjs", "build/example-verification/reveal-errored.json", "reveal-errored", "wasm-browser");
    add("nested-reveal", "ExampleNestedReveal", "Nested Reveal groups", "Async and streams",
        "examples/async/NestedReveal.gsx", "/nested-reveal",
        "Three matching four-item sections: sequential shows 1 then 2/3/4, together reveals all four, and natural reveals each as it arrives. Reset each independently.",
        "Bounded direct Loading/Reveal children, eight total groups and sixteen async signals/Loading boundaries. Every request starts eagerly; ancestor holds, collapsed tails, retained refresh and keyed reset remain compiler controlled. Loading severs group membership. No arbitrary component discovery, dynamic slots or streaming SSR. Single-error composition is demonstrated separately.", "B005, B128", "", "", "tests/nested_reveal.mjs");
    add("reveal", "ExampleReveal", "Concurrent work and Reveal ordering", "Async and streams",
        "examples/async/Reveal.gsx", "/reveal-boundaries",
        "Compare together, sequential and natural with four identical items and delays. Reset each group independently; the fast third item exposes the difference.",
        "Bounded Reveal: static sequential/together/natural order, collapsed sequential tails, direct Loading slots, nested Loading readiness and keyed whole-group replay. Sixteen async signals/Loading boundaries; non-Reveal limits remain four/eight. Direct nested Reveal is shown separately; keyed/dynamic slots and streaming SSR are outside this example. Single-error composition has a separate example. Completed images resume without refetch; focused evidence is separate from documentation receipt coverage.", "B005, B126, B127", "", "", "tests/reveal.mjs");
    add("nested-errored", "ExampleNestedErrored", "Nested error recovery", "Async and streams",
        "examples/async/NestedErrored.gsx", "/nested-errored",
        "Inner, outer and sibling failures recover independently. Parent retries retain their fallback and revoke hidden descendant reset authority.",
        "Up to eight static Errored scopes with named pure fallbacks and safe FailureInfo values. Input changes follow dependencies; parent reset retries failed or unfinished descendants. Loading/Reveal and completed-only SSR compose. No failing fallback code, Show/For, rich domain errors or streaming. The nested demo uses local HTTP capabilities; multi-error RPC composition is not validated.", "B145, B146, B147, B005, B052", "", "", "tests/nested_errors_browser.mjs", "build/example-verification/nested-errored.json", "nested-errored", "wasm-browser");
    add("errored", "ExampleErrored", "Typed async failure recovery", "Async and streams",
        "examples/async/Errored.gsx", "/errored-boundaries",
        "A typed Errored boundary replaces a failed async subtree with a safe fallback and retries it through an explicit scoped reset.",
        "First bounded Errored slice: one named pure Failure(error: FailureInfo, reset: fn()) fallback, safe error projection, retained content during refresh and generation-checked retry. No Show/For, arbitrary fallback components, rich RPC errors or streaming SSR. A separate nested-error example covers multiple static boundaries.", "B005, B052, B007", "", "", "tests/errored.mjs");
    add("nested-loading", "ExampleNestedLoading", "Nested async readiness", "Async and streams",
        "examples/async/NestedLoading.gsx", "/nested-loading",
        "Outer and inner work starts together. The outer content can reveal with an inner fallback, or include an inner result that is already ready.",
        "Nearest-boundary readiness in the bounded async-view profile. Four async signals, eight total boundaries; static fallbacks and one component child per boundary. Completed SSR resumes without refetch. No external async props, on/reset, Errored/Reveal or streaming SSR.", "B005, B004, B007", "", "", "tests/nested_loading.mjs");
    add("branch-dependencies", "ExampleBranchDependencies", "Selected async dependencies", "Async and streams",
        "examples/branch_dependencies/App.gsx", "/branch-dependencies",
        "A tracked boolean chooses one async call. Inactive source changes do not fetch or restart the selected pending work.",
        "One static owner and one conditional async signal, with source/constant selector and argument expressions. Branch switches retire old exclusive work and reject late completion; refresh targets only the selected branch. Completed SSR resumes without refetch. Nested/UI boundaries, memo/async selector inputs and a general dynamic graph remain unsupported; no implicit branch cache.", "B184, B006, B004", "", "examples/branch_dependencies", "tests/branch_dependencies_browser.mjs", "build/example-verification/branch-dependencies.json", "branch-dependencies", "wasm-browser");
    add("independent-branches", "ExampleIndependentBranches", "Independent selected requests", "Async and streams",
        "examples/branch_dependencies/Independent.gsx", "/independent-branches",
        "Price and stock independently select an async request. Switching one selection cancels its obsolete request while the other keeps running.",
        "Two conditional async signals in one static component, with synchronous source selectors and arguments. Inactive edits do not fetch; simultaneous changes publish coherently and completed SSR resumes without refetch. Nested selectors, UI boundaries and a general dynamic dependency graph remain unsupported.", "B006, B004", "", "examples/branch_dependencies", "tests/independent_branches.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("Independent.gsx");
    entries[entries.len - 1].files[1] = gs::store("IndependentFunctions.gsx");
    add("async-refresh", "ExampleAsyncRefresh", "Async refresh and retry", "Async and streams",
        "examples/async/Refresh.gsx", "/refresh-async",
        "Retry an async signal with unchanged inputs while retaining the last coherent view, including a zero-argument request.",
        "Bounded fire-and-forget refresh(target) action under one page owner. Transitive dependent work is invalidated; unrelated work is retained. Returned refresh promises, general async UI boundaries and dynamic children remain unsupported.", "B004", "", "", "tests/refresh_async.mjs", "build/example-verification/async-refresh.json", "async-refresh", "wasm-host");
    add("async-string-args", "ExampleAsyncStringArgs", "Text arguments through async work", "Async and streams",
        "examples/async_string_args/Component.gsx", "/async-string-args",
        "A text signal calls an async function that retains its owned UTF-8 argument across two independent requests.",
        "Defined async functions and async-view owners support bounded text arguments. Completed native output resumes without refetch and refresh retains the previous view. External adapters and the standalone diagnostic entry remain integer-only.", "B219, B004", "", "examples/async_string_args", "tests/async_string_args_browser.mjs");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("Component.gsx");
    entries[entries.len - 1].files[1] = gs::store("Functions.gsx");
    entries[entries.len - 1].files[2] = gs::store("capabilities.goose");
    add("async-checkbox", "ExampleAsyncCheckbox", "Checkbox-driven async reads", "Async and streams",
        "examples/async_checkbox/Component.gsx", "/async-checkbox",
        "A typed checked event updates a boolean source and starts its dependent async read.",
        "The static async-view profile retains coherent source/result publication and resumes completed SSR without refetch. Checked payloads are strict booleans. Static select/radio controls have a separate example; keyed/collection async checkbox events remain outside this slice.", "B012", "", "examples/async_checkbox", "tests/application_features_browser.mjs", "build/example-verification/async-checkbox.json", "async-checkbox", "wasm-browser");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("Component.gsx");
    entries[entries.len - 1].files[1] = gs::store("Functions.gsx");
    add("async-submit", "ExampleAsyncSubmit", "Submit an async form", "Forms and events",
        "examples/async_submit/Component.gsx", "/demos/async-submit",
        "Keep editing separate from submitted data; a valid form submission starts its dependent async read.",
        "Static async forms reuse ordinary onSubmit handlers, native required validation and the existing component event dispatcher. Button and Enter submit without navigation or extra requests. Domain/server validation, files, form serialization and mutations are outside this slice. The preview uses a build-time completed native snapshot, not per-request async SSR.", "B012", "", "examples", "tests/async_submit_browser.mjs");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("async_submit/Component.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_submit/Functions.gsx");
    entries[entries.len - 1].files[2] = gs::store("async_constants/capabilities.goose");
    add("async-keyboard", "ExampleAsyncKeyboard", "Keyboard-driven async reads", "Forms and events",
        "examples/async_keyboard/Component.gsx", "/demos/async-keyboard",
        "Typed key text drives an async read while native typing remains enabled.",
        "Static async text controls reuse the bounded event_text ABI and ordinary owner scheduling. Named keys such as Enter are owned UTF-8 data; keyed rows, collections, event modifiers and key prevention are outside this slice. The preview starts from a build-time completed native snapshot, not per-request async SSR.", "B012", "", "examples", "tests/async_keyboard_browser.mjs");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("async_keyboard/Component.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_keyboard/Functions.gsx");
    entries[entries.len - 1].files[2] = gs::store("async_constants/capabilities.goose");
    add("async-helpers", "ExampleAsyncTextHelpers", "Text helpers after async work", "Async and streams",
        "examples/async_helpers/Component.gsx", "/demos/async-helpers",
        "Synchronous helpers return bounded owned text and compose after an async argument becomes ready.",
        "Helpers support pure locals, if/else with typed returns, and UTF-8 text parameters/results. Arguments wait before a synchronous invocation; transparent suspension inside its body is not implemented. The preview uses a build-time native snapshot, then the controlled numeric endpoint for updates. Native/Wasm and both browsers exercise owned completion and resumption.", "B004", "", "examples", "tests/async_helpers_browser.mjs");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("async_helpers/Component.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_helpers/Functions.gsx");
    entries[entries.len - 1].files[2] = gs::store("async_constants/capabilities.goose");
    add("async-focus", "ExampleAsyncFocus", "Focus and blur with async data", "Async and streams",
        "examples/async_focus/Component.gsx", "/demos/async-focus",
        "Focus handlers update local state while an unrelated async read is retained, including during an explicit refresh.",
        "No-argument handlers use the ordinary async owner queue and component-generation event checks. Keyed rows, collections and typed focus event objects remain unsupported. The teaching preview uses a build-time completed native snapshot; native/Wasm and both browsers check pending-work retention.", "B012, B002", "", "examples", "tests/async_focus_browser.mjs");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("async_focus/Component.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_constants/Functions.gsx");
    entries[entries.len - 1].files[2] = gs::store("async_constants/capabilities.goose");
    add("async-constants", "ExampleAsyncConstants", "Async reads with fixed arguments", "Async and streams",
        "examples/async_constants/Component.gsx", "/demos/async-constants",
        "Fixed arguments start async work once; unrelated state updates retain its result, while an explicit refresh repeats the request.",
        "The teaching preview starts from a build-time native completed snapshot and uses the controlled numeric backend on refresh. Native/Wasm and Chromium/Firefox checks cover retention, refresh and no-refetch resumption. This is not general function-parameter suspension or a per-request async SSR demo.", "B004", "", "examples/async_constants", "tests/async_constants_browser.mjs");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("Component.gsx");
    entries[entries.len - 1].files[1] = gs::store("Functions.gsx");
    entries[entries.len - 1].files[2] = gs::store("capabilities.goose");
    add("async-choice", "ExampleAsyncChoice", "Select-driven async choices", "Async and streams",
        "examples/async_choice/Choice.gsx", "/async-choice",
        "A controlled string select and radio group update one source and its dependent async confirmation.",
        "The bounded async-view profile uses a validated string value and resumes completed SSR without refetch. This slice covers static select/radio controls only; dynamic options, collections and richer async boundaries remain outside it.", "B012, B004", "", "examples/async_choice", "tests/application_features_browser.mjs", "build/example-verification/async-choice.json", "async-choice", "wasm-browser");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("Choice.gsx");
    entries[entries.len - 1].files[1] = gs::store("Functions.gsx");
    add("async-functions", "ExampleAsyncFunctions", "Compiled async functions", "Async and streams",
        "examples/async/Parallel.gsx", "/compiled-async",
        "Ordinary async functions start independent requests and resume dependent computations through compiler-generated Goose frames.",
        "First scalar async-function profile, compiled for native and Wasm. The extern declaration is a provisional capability-binding form; its ordinary-Goose adapter and the diagnostic host harness are separate. Async signals use the separate async-view example; richer values and local recovery are outside this example.", "B004, B003");
    add("server-record-parameters", "ExampleServerRecordParameters", "Typed record server arguments", "Async and streams",
        "examples/server_functions/RecordParametersComponent.gsx", "",
        "Pass a shared flat record through a generated browser request and a server-only implementation.",
        "Code-only source with a controlled generated serializer/decoder/dispatch/completion proof on native and Wasm. Flat integer, boolean and bounded UTF-8 fields use owned request storage. This entry does not provide a live HTTP preview; nested records, collections and rich error codecs are unsupported.", "B016, B009", "", "examples/server_functions", "tests/server_record_parameters.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("RecordParametersComponent.gsx");
    entries[entries.len - 1].files[1] = gs::store("RecordParameters.gsx");
    entries[entries.len - 1].files[2] = gs::store("RecordParametersServer.gsx");
    add("record-rpc-round-trip", "ExampleRecordRpcRoundTrip", "Record RPC round trip", "Async and data",
        "examples/server_records/RoundTrip.gsx", "",
        "Round-trip a bounded Profile record through a generated typed server-function request and response.",
        "Code-only source group. A pure public Profile-to-Profile echo uses the v5 typed request/result path with owned UTF-8 and boolean fields; native and generated Wasm checks cover SSR resumption, malformed responses and disposal. Nested or enum records, production RPC/auth/HTTP and browser-engine behavior are outside this slice.", "B016", "", "examples/server_records", "tests/server_record_round_trip.py");
    entries[entries.len - 1].file_count = 4;
    entries[entries.len - 1].files[0] = gs::store("RoundTrip.gsx");
    entries[entries.len - 1].files[1] = gs::store("Functions.gsx");
    entries[entries.len - 1].files[2] = gs::store("Server.gsx");
    entries[entries.len - 1].files[3] = gs::store("support.goose");
    add("async-dependencies", "ExampleAsyncDependencies", "Async dependency ordering", "Async and streams",
        "examples/async_dependencies/Wrapped.gsx", "",
        "A synchronous helper waits for its arguments while independent work continues; dependent pipelines advance without waiting for unrelated siblings.",
        "Code-only examples with controlled native/Wasm execution checks, not a timed HTTP trace or interactive preview. Six standalone GSX programs and matching executable JavaScript files show helper arguments, pipelines, multi-argument joins, explicit await, selected branches and owned completion. Synchronous helpers receive resolved values; their bodies do not suspend at parameter reads.", "B256, B004", "", "examples/async_dependencies", "tests/async_dependencies.py");
    entries[entries.len - 1].file_count = 12;
    entries[entries.len - 1].files[0] = gs::store("Wrapped.gsx");
    entries[entries.len - 1].files[1] = gs::store("Pipeline.gsx");
    entries[entries.len - 1].files[2] = gs::store("Arguments.gsx");
    entries[entries.len - 1].files[3] = gs::store("Sequenced.gsx");
    entries[entries.len - 1].files[4] = gs::store("Branch.gsx");
    entries[entries.len - 1].files[5] = gs::store("Joined.gsx");
    entries[entries.len - 1].files[6] = gs::store("Wrapped.js");
    entries[entries.len - 1].files[7] = gs::store("Pipeline.js");
    entries[entries.len - 1].files[8] = gs::store("Arguments.js");
    entries[entries.len - 1].files[9] = gs::store("Sequenced.js");
    entries[entries.len - 1].files[10] = gs::store("Branch.js");
    entries[entries.len - 1].files[11] = gs::store("Joined.js");

    add("tasks", "ExampleTasks", "Typed parallel tasks", "Async and streams",
        "packages/runtime/tasks/job_model.goose", "/typed-tasks",
        "The shared Goose job model starts independent work and handles typed outcomes, joins, failure and deadlines.",
        "Runtime-library demo with explicit job state and host adapters. This is not compiler-generated async GSX. The preview also includes controls supplied by the demo harness.", "B003");
    add("streams", "ExampleStreams", "Time and event streams", "Async and streams",
        "packages/runtime/streams/demo.goose", "/streams",
        "Explore interval, debounce, per-event delay, sampling, latest-value joins, bounded zip and latest-only work.",
        "Ordinary Goose runtime-library demo with explicit wiring. Event occurrences differ from signal values; general Stream<T> and automatic GSX wiring are not implemented.", "B047, B048");
    add("native-stream-wake", "ExampleNativeStreamWake", "Internal native stream wake bridge", "Async and streams",
        "packages/runtime/streams/native_wake/stream_native_wake.goose", "",
        "Inspect the internal Goose/libuv bridge that advances stream deadlines on a loop supplied by a native host.",
        "Code-only host integration library. Requires explicit loop attachment, cancellation and fault handling; the current HTTP server does not wire it automatically. Native ownership, clock limits, queue overflow and sanitizers are tested; no browser or stream resumption support is supplied.", "B047", "", "packages/runtime/streams", "tests/stream_native_wake_stress.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("native_wake/stream_native_wake.goose");
    entries[entries.len - 1].files[1] = gs::store("native_wake/stream_native_wake.build");
    entries[entries.len - 1].files[2] = gs::store("native_wake.c");
    add("output", "ExampleOutput", "Progressive component output", "Async and streams",
        "packages/runtime/output/demo.goose", "/regions",
        "Owned producers publish early content, defer pending children and respect bounded output and I/O admission.",
        "Runtime demo with handwritten producer frames. Output scopes are distinct from Goose memory regions; general compiled output producers and native streaming SSR are outside this example.", "B054, B004, B020");
    add("dynamic-task-children", "ExampleDynamicTaskChildren", "Bounded dynamic child task ownership", "Async and streams",
        "examples/ownership/DynamicTaskChildren.goose", "",
        "Inspect the bounded internal registry that connects reusable child lifetimes to canonical typed task ownership.",
        "Code-only ordinary Goose runtime proof. Native and O2 Wasm cover flat and bounded nested keyed slots, optional parent handles, global keys, exact-token subtree cancellation, join-pinned ancestor reclaim, queue-drained reuse, fresh generations and full 32-level capacity. This is not dynamic GSX For, nested output, effect cleanup, SSR handoff or a browser preview.", "B007", "", "examples", "tests/dynamic_task_children.py");
    entries[entries.len - 1].file_count = 1;
    entries[entries.len - 1].files[0] = gs::store("ownership/DynamicTaskChildren.goose");
    add("async-view-effect-helpers", "ExampleAsyncViewEffectHelpers", "Async-view effect helpers", "Async and streams",
        "examples/async_effects/Component.gsx", "",
        "Call a bounded Goose capability helper from a private static async-view effect after a coherent result publishes.",
        "Code-only private one-owner async-view source group. i64 and bool effect triggers may call scalar i64/bool helpers from the declared support namespace; native and generated Wasm checks cover DOM-before-effect ordering, initial resumption, retained equal refreshes and disposal. Cleanup locals, UI/keyed boundaries, actions, server functions and stream output remain outside this slice.", "B008", "", "examples/async_effects", "tests/async_view_effect_helpers.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("Component.gsx");
    entries[entries.len - 1].files[1] = gs::store("Functions.gsx");
    entries[entries.len - 1].files[2] = gs::store("capabilities.goose");
    add("server-functions", "ExampleServerFunctions", "Typed server functions", "Full-stack",
        "examples/server_functions/Server.gsx", "/server-functions",
        "One server-only function body becomes a native call during SSR and a generated typed POST reference in browser Wasm.",
        "Public bounded prototype. Component.gsx calls these functions through async signals; Functions.gsx supplies shared composition and a separate native Goose capability adapter supplies controlled backend lookups. Zero to four i64/bool arguments and scalar/bounded string/flat record results are supported. The zero-argument application name runs once per owner and resumes without refetch; ID, multiplier and include-all signals drive the other results. No real database, auth integration, mutations, nested values or rich parameter codecs yet.", "B016, B004, B023");
    add("async-records", "ExampleAsyncRecords", "Async records and strings", "Full-stack",
        "examples/async_records/Component.gsx", "/async-records",
        "An ordinary async signal receives a shared typed User record with Unicode text from a generated server call.",
        "Bounded flat records (up to eight scalar fields) and owned UTF-8 strings (256 bytes). Shared declarations and wrappers are in Functions.gsx; native implementations are in Server.gsx. Completed SSR resumes without refetch. Collections, nested records, rich parameters/errors, database and auth integrations are outside this example.", "B009, B004, B016");
    add("async-foreign-enum-records", "ExampleAsyncForeignEnumRecords", "Goose enum-record adapters", "Async and data",
        "examples/async_imports/ForeignEnumRecords.gsx", "",
        "Call ordinary Goose helpers with nominal enum fields inside owned flat and nested async records.",
        "Code-only standalone async source group. Explicit member mapping preserves enum identity and checked ordinal cells; bounded UTF-8 fields copy into owned values. The focused native/Wasm proof covers two awaits, invalid flat/nested tags, capacity rollback and indexed temporary names. Async-view, actions, collections and public RPC remain excluded from this adapter extension.", "B009, B004, B099", "", "examples", "tests/async_foreign_enum_records.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("async_imports/ForeignEnumRecords.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_imports/enum_record_bridge.goose");
    entries[entries.len - 1].files[2] = gs::store("async/capabilities.goose");
    add("async-view-foreign-enum-records", "ExampleAsyncViewForeignEnumRecords", "Foreign enum records in async-view", "Async and data",
        "examples/async_imports/ForeignEnumView.gsx", "",
        "Resume a private async-view owner from SSR state and publish nominal enum-bearing records returned by ordinary Goose helpers.",
        "Code-only private App async-view proof. Native and generated Wasm cover cold-to-warm enum publication, bounded UTF-8/count fields, SSR no-refetch, held refresh, disposal, invalid child/enum payloads and transactional capacity rollback. This is a one-owner bridge; Shell/multi-owner boundaries, actions, collections, public RPC and browser-engine claims remain outside this slice.", "B009, B004", "", "examples", "tests/async_foreign_enum_view.py");
    entries[entries.len - 1].file_count = 4;
    entries[entries.len - 1].files[0] = gs::store("async_imports/ForeignEnumView.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_imports/ForeignEnumViewFunctions.gsx");
    entries[entries.len - 1].files[2] = gs::store("async_imports/enum_record_bridge.goose");
    entries[entries.len - 1].files[3] = gs::store("async/capabilities.goose");
    add("computed-keys", "ExampleComputedKeys", "Keyed selectors and nested identity", "Composition",
        "examples/reactivity/ComputedKeys.gsx", "",
        "Build stable integer keys from nested owned record fields and show a static empty-list fallback.",
        "Code-only synchronous source group. Native/executed Wasm prove nested-record arithmetic keys, static empty fallback, readonly list forwarding and transactional key rejection. A separate native-SSR/O2 Chromium trace proves two-level nested For with two rows per list, parent-qualified generations, retained DOM/local state, fresh child state after parent remount and scoped focus/blur deferral. Flat lists retain eight slots; all pages retain the 63-field bound. General dynamic ownership, array-valued record fields, async nested lists and collection SSR are outside this slice.", "B010, B011", "", "examples/reactivity", "tests/computed_keyed_keys.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("ComputedKeys.gsx");
    entries[entries.len - 1].files[1] = gs::store("NestedKeyed.gsx");
    add("number-inputs", "ExampleNumberInputs", "Controlled number inputs", "Forms and controls",
        "examples/forms/NumberInput.gsx", "",
        "Control an HTML number input through its string value while preserving native browser constraints.",
        "Code-only default and private async-view source group. The proof covers string-controlled empty/negative/decimal values, static min/max/step/required attributes, native normalization, key-only keyboard handling, SSR state, and an async string submission path. Browser validation remains native; no numeric coercion, valueAsNumber, files, keyed rows, collections or domain validation are claimed.", "B012, B004", "", "examples", "tests/number_input.py");
    entries[entries.len - 1].file_count = 4;
    entries[entries.len - 1].files[0] = gs::store("forms/NumberInput.gsx");
    entries[entries.len - 1].files[1] = gs::store("forms/NumberInputAsync.gsx");
    entries[entries.len - 1].files[2] = gs::store("forms/number_input_functions.gsx");
    entries[entries.len - 1].files[3] = gs::store("async/capabilities.goose");
    add("selected-record-projection", "ExampleSelectedRecordProjection", "Selected-record projections", "Composition",
        "examples/records/SelectedRecordProjection.gsx", "",
        "Project a selected record from a bounded list while retaining conservative list and index dependencies.",
        "Code-only source group with separate default resumable and synchronous client-collection profiles. Read-only selected records follow index and list changes with conservative dependencies. Default eager formulas and inline bindings share named-index bounds guards; lazy formulas retain their existing assertion behavior. Runtime collection bounds reject invalid edits before replacing queued work and update dependent row bindings in the same publication. Pure props forward owned record/scalar/Unicode text selections through child levels; integer/boolean row memos track root selection changes. Readonly/type violations and callable getters reject early. Mutable lenses, general reactive graphs, async projections and collection SSR remain outside this slice.", "B013", "", "examples", "tests/selected_record_projection.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("records/SelectedRecordProjection.gsx");
    entries[entries.len - 1].files[1] = gs::store("reactivity/CollectionSelectedProjection.gsx");
    entries[entries.len - 1].files[2] = gs::store("reactivity/collection-selected-projection-support.goose");
    add("action-text-prefix", "ExampleActionTextPrefix", "Owned text action proposals", "Forms and controls",
        "examples/actions/StringProposal.gsx", "",
        "Copy a bounded Unicode proposal before submitting committed arguments while newer draft edits remain independent.",
        "Code-only static action group. Native and Chromium/Firefox O2 Wasm checks cover exact typed request bytes, queued text copies, busy rejection, failure/retry, 256-byte UTF-8 bounds and disposal. Existing scalar action results and single-busy settlement remain; no automatic rollback or concurrent reconciliation is added.", "B014", "", "examples/actions", "tests/action_text_prefix.py");
    entries[entries.len - 1].file_count = 4;
    entries[entries.len - 1].files[0] = gs::store("StringProposal.gsx");
    entries[entries.len - 1].files[1] = gs::store("StringProposalFunctions.gsx");
    entries[entries.len - 1].files[2] = gs::store("StringProposalServer.gsx");
    entries[entries.len - 1].files[3] = gs::store("StringProposalBackend.goose");
    add("pending-action-proposals", "ExamplePendingActionProposals", "Pending action proposals", "Forms and controls",
        "examples/actions/Optimistic.gsx", "",
        "Keep an editable draft separate from a pending proposal and the last server-confirmed result.",
        "Code-only static action source group. Scalar preparation is queued before one final action call; arguments use committed entry values and a busy lane rejects the entire handler. Failure retains the confirmed result and newer draft edits. Concurrent optimistic graphs, automatic retry/read revalidation and backend transaction rollback remain outside this slice.", "B014", "", "examples/actions", "tests/optimistic_action_reconciliation.py");
    entries[entries.len - 1].file_count = 4;
    entries[entries.len - 1].files[0] = gs::store("Optimistic.gsx");
    entries[entries.len - 1].files[1] = gs::store("OptimisticServer.gsx");
    entries[entries.len - 1].files[2] = gs::store("OptimisticBackend.goose");
    entries[entries.len - 1].files[3] = gs::store("OptimisticFunctions.gsx");
    add("async-record-enum-fields", "ExampleAsyncRecordEnumFields", "Enum fields in async records", "Async and data",
        "examples/async_records/EnumFields.gsx", "",
        "Carry a nominal fieldless enum inside an owned async record while preserving its value across awaited work.",
        "Code-only standalone async source group. This example uses the existing ordinal enum cells alongside bounded UTF-8 and integer fields; its async-view exclusion is specific to this standalone source. Authored enum fields in the private async-view profile have a separate async-view-enum-fields example; actions, collections, RPC codecs and foreign enum-record adapters remain outside this slice.", "B009, B004", "", "examples", "tests/async_enum_record_fields.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("async_records/EnumFields.gsx");
    entries[entries.len - 1].files[1] = gs::store("async_records/enum_modes.goose");
    entries[entries.len - 1].files[2] = gs::store("async/capabilities.goose");
    add("database-reads", "ExampleDatabaseReads", "SQLite server reads", "Extensions · Database",
        "examples/database_reads/DatabaseReads.gsx", "/database-reads",
        "Use a typed native SQLite lookup for server-rendered content and browser refresh through the same generated server function.",
        "Bounded in-memory demo: one SQLite connection and two native jobs attached to the shared reactor loop. Completed SSR resumes without refetch; browser requests contain only the public ID and receive copied UTF-8/flat-record values. Missing rows are explicit data. No durable storage, pooling, migrations, authorization policy, write rollback or complete ORM.", "B180, B181, B182, B025, B016", "", "examples/database_reads", "tests/database_reads_browser.mjs", "build/example-verification/database-reads.json", "database-reads", "wasm-browser");
    add("authenticated-reads", "ExampleAuthenticatedReads", "Authenticated async reads", "Extensions · Authentication",
        "examples/auth_reads/AuthReads.gsx", "/auth-reads",
        "Use trusted request identity in the same async reads during native SSR and browser refresh, including ordinary shared wrappers.",
        "Bounded loopback proof. Sign in at /auth-app, then reload this example. Context is native-only and absent from public calls; direct and wrapped reads deliberately suspend. Personalized SSR is no-store and completed state resumes without refetch. No cross-tab identity synchronization, permission framework, production deployment or streaming SSR.", "B178, B173, B169, B016", "", "examples/auth_reads", "tests/context_reads_browser.mjs", "build/example-verification/auth-reads.json", "auth-reads", "wasm-browser");
    add("auth-application", "ExampleAuthApplication", "Authenticated application", "Extensions · Authentication",
        "examples/auth_app/AuthApp.gsx", "/auth-app",
        "Enroll a local account, sign in through a generated action, read protected server data and sign out with reactive public session state.",
        "Loopback HTTP developer-preview proof. Actual password verification runs on bounded native workers attached to the reactor. An HttpOnly development cookie holds the private ticket; browser state contains only public values. Personalized SSR is no-store and resume does not sign in. The protected action declares a native-only RequestContext supplied by generated dispatch. Login/signup/logout retain the provider adapter. Process-memory accounts, no email ownership verification or production TLS/proxy profile; the separate authenticated-read example covers request-owned async SSR.", "B169, B172, B177, B176, B168, B170", "", "examples/auth_app", "extensions/auth/tests/http_browser.mjs", "build/example-verification/auth-application.json", "auth-application", "wasm-browser");
    add("email-password", "ExampleEmailPassword", "Native email and password", "Extensions · Authentication",
        "extensions/auth/examples/email/EmailPassword.goose", "",
        "Enroll a local account, verify its password with libsodium Argon2id on bounded workers, issue a session and sign out.",
        "Real native credential verification in an ephemeral store. Demonstration credentials stay local; email inbox ownership is not verified. The same source runs during the documentation build and its verified output is shown. Goose owns account/task logic; a small C capability uses libsodium/libuv. The worker loop is standalone, not the HTTP reactor. There is no browser login, cookie/CSRF middleware, durable account database or production auth claim.", "B168, B171, B169, B170", "doc-auth-email-password", "extensions/auth/examples/email", "extensions/auth/check_email.py");
    add("auth-sessions", "ExampleAuthSessions", "Typed native sessions", "Extensions · Authentication",
        "extensions/auth/examples/Sessions.goose", "",
        "Create, inspect, expire and revoke an opaque session after a trusted-identity fixture. Public user/session data is separate from native bearer tokens.",
        "Native session foundation, not real sign-in. The example explicitly supplies an already-verified identity fixture and deterministic test times; no password, OAuth or passkey provider runs. Source tabs expose the actual model and server module; the documentation build executes this exact program and verifies stdout without displaying tokens. No HTTP authentication, cookie/CSRF middleware, persistent store or reactive login UI is supplied.", "B167, B168, B169, B170", "doc-auth-sessions", "extensions/auth", "extensions/auth/check.py");
    add("i18n-variants", "ExampleI18nVariants", "Typed plural and select messages", "Extensions · Internationalization",
        "extensions/i18n/examples/Variants.goose", "",
        "Generate typed Goose calls for exact counts, English/Spanish integer plurals and string selects from one message contract.",
        "Native and executed-Wasm library proof. This exact source runs during the documentation build; the displayed output is verified. Bounded ICU-style syntax, explicit locale and raw integer # substitution; no fractional/ordinal plurals, nested choices, general locale formatting or reactive GSX locale integration.", "B174, B164, B165, B166", "doc-i18n-variants", "extensions/i18n/examples", "extensions/i18n/check.py");
    add("database-tasks", "ExampleDatabaseTasks", "Owned async database tasks", "Extensions · Database",
        "extensions/db/async/AsyncSQLite.goose", "",
        "Start bounded native SQLite work and receive owned typed results through the common task model.",
        "Native-only package proof using generated SQL/schema metadata and libuv workers. The documentation build runs this actual program and verifies terminal output. Delivery cancellation does not roll back an already running write. General HTTP/GSX integration, durable application storage, migrations, pooling and a full query builder remain open.", "B175, B025, B162", "doc-database-tasks", "extensions/db/async", "extensions/db/check_async.py");
    add("i18n-messages", "ExampleI18nGsx", "Reactive translated messages", "Extensions · Internationalization",
        "examples/i18n_gsx/Component.gsx", "/demos/i18n",
        "Switch locale and update plural messages with ordinary generated Goose function calls.",
        "App owns a typed locale and count; MessagePanel receives readonly live props. Messages come from the same generated Goose package used by the native library examples. Native SSR, Wasm resumption and browser updates are checked. Text is bounded to 256 UTF-8 bytes; automatic locale negotiation, localized routing and general locale formatting are outside this slice.", "B229, B099", "", "", "tests/application_features_browser.mjs", "build/example-verification/i18n-gsx.json", "i18n-gsx", "wasm-browser");
    add("i18n", "ExampleI18n", "Typed translated messages", "Extensions · Internationalization",
        "extensions/i18n/examples/Messages.goose", "",
        "Call generated Goose functions with typed locale, text and integer arguments. English and Spanish share one message contract.",
        "Native/Wasm package proof. The website compiles and executes this exact source and shows its verified terminal output. The source tabs expose the actual declaration and locale catalogs. No browser UI preview, plural rules, locale-aware formatting, implicit locale context or reactive GSX integration is supplied.", "B163, B164, B165, B166", "doc-i18n-messages", "extensions/i18n", "extensions/i18n/check.py");
    add("database", "ExampleDatabase", "Typed database queries", "Extensions · Database",
        "extensions/db/smoke.goose", "",
        "A native Goose example uses generated schema types, a checked predicate, a parameterized SQLite insert and a typed result projection.",
        "Native-only package proof. Run python3 extensions/db/check.py to generate the API and execute this exact source with its SQLite adapter. The example prints typed sqlite proof passed. This explorer is source-only: there is no browser preview or linked native-output receipt. The adapter is synchronous, uses an in-memory database and is not connected to the HTTP reactor. General query composition and Gom integration are outside this example.", "B162, B025", "", "", "extensions/db/check.py");
    add("bindings", "ExampleBindings", "Generated browser bindings", "Browser integration",
        "bindings/examples/dom.goose", "",
        "Ordinary Goose calls generated browser bindings using checked outcomes and scoped host handles.",
        "Code only in this explorer. The raw SDK fixture executes in the dedicated bindings test harness, not a standalone site preview. It requires generated bindings and its host adapter.", "B080");
    add("async-animation", "ExampleAsyncAnimation", "Async execution illustration", "Async and streams",
        "website/routes/demos/async-execution.gsx", "/demos/async-execution",
        "Follow a vertical component tree, named responses and a separate rendering cursor. Play, pause or step through the timeline.",
        "Educational simulation authored in GSX. No real requests or timing claims. The optional slot/patch scene is a streaming-design illustration, not completed compiler-driven streaming SSR.", "B210", "", "website", "tests/async_animation.mjs");
    entries[entries.len - 1].file_count = 5;
    entries[entries.len - 1].files[4] = gs::store("routes/demos/async-execution.css");
    entries[entries.len - 1].files[0] = gs::store("routes/demos/async-execution.gsx");
    entries[entries.len - 1].files[1] = gs::store("site.css");
    entries[entries.len - 1].files[2] = gs::store("visualizations/async-player.gsx");
    entries[entries.len - 1].files[3] = gs::store("public/document-clock.js");
    add("async-comparison", "ExampleAsyncComparison", "JavaScript and GSX concurrency", "Async and streams",
        "examples/compilation/Requests.gsx", "",
        "Compare sequential await, explicit Promise.all and automatic GSX async let scheduling using actual tested source files.",
        "The JS cases use controlled deferred requests; the GSX function is compiled and executed by the native/Wasm dispatch fixture. Solid2 can also parallelize with eager memos; this is a language authoring comparison, not a speed claim.", "B211", "", "examples/compilation", "tests/compilation_requests.mjs");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("Requests.gsx");
    entries[entries.len - 1].files[1] = gs::store("sequential.js");
    entries[entries.len - 1].files[2] = gs::store("parallel.js");
    add("compiler-output", "ExampleCompilerOutput", "From GSX to Goose", "Tooling",
        "build/compilation/sync/project/src/App.gsx", "",
        "Read a counter beside the actual generated Goose model and browser entry emitted from it.",
        "Generated during the site build from the canonical counter. Native execution checks count3 and doubled6; generated source is not a separately maintained translation. Code-only compiler walkthrough.", "B208, B001", "", "build/compilation/sync/project", "scripts/check-compilation-examples.py");
    add("async-dispatch", "ExampleAsyncDispatch", "How async requests start", "Tooling",
        "build/compilation/async-static/project/src/App.gsx", "",
        "Follow a parent, two Metric instances and a Profile from GSX to generated task setup and request dispatch before rendering.",
        "Actual generated Goose and controlled execution traces. Ready inputs enable independent requests; dependent calls and branch decisions still wait. This static four-signal walkthrough is code-only, not a general streaming renderer.", "B208, B004, B007", "", "build/compilation/async-static/project", "scripts/check-compilation-examples.py");
    add("development-reload", "ExampleDevelopmentReload", "Automatic development rebuilds", "Tooling",
        "examples/development-reload/src/App.gsx", "",
        "Keep a scalar counter while local component and imported-helper edits rebuild automatically.",
        "Local CLI workflow: GANDR_DEV_STATE=1 enables rebuild coordination and the existing typed scalar browser replacement. Failed builds retain the previous backend and values; app.css uses its independent refresh path. The actual browser proof checks repeated edits, failures, repairs and one final click. Code-only here because editing and rebuilding requires a local Gandr process. Async, effects, keyed/rich state and backend-resource migration are outside this slice.", "B292, B120", "", "examples/development-reload", "tests/dev_coordinator_browser.mjs");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("src/App.gsx");
    entries[entries.len - 1].files[1] = gs::store("helpers/scales.goose");
    entries[entries.len - 1].files[2] = gs::store("README.md");
    add("formatting", "ExampleFormatting", "Formatting GSX", "Tooling",
        "examples/formatting/Readable.gsx", "",
        "The Goose-written gsxfmt tool and VS Code Format Document keep GSX markup and code readable without changing rendered text.",
        "Code-only tooling example. Run scripts/gsxfmt on this actual file or use Format Document in a trusted VS Code workspace. Formatter checks verify token/text preservation, stable layout and equivalent generated native/Wasm application code; there is no browser formatter or live preview for this tool.", "B059");
    add("documentation", "ExampleDocumentation", "Executable documentation", "Tooling",
        "examples/documentation/Samples.goose", "",
        "Fenced examples in these real Goose documentation comments are extracted, compiled and checked by the Goose-written documentation tool.",
        "Code-only tooling example. Selected Markdown/comment sources and the site's shared snippet files are verified during the site build. Run cases can assert exact native output; GSX cases build native and Wasm artifacts. This does not execute every historical document or replace browser UI tests.", "B001");
    add("diagnostics", "ExampleDiagnostics", "Structured compiler diagnostics", "Tooling",
        "tests/diagnostics.py", "",
        "The source-backed CLI checks show how agents can consume precise errors, supported repair hints and profile-aware compiler feedback.",
        "Code-only tooling example. The test invokes gsxc with --diagnostics json and validates the actual format-1 output, locations, hints and quiet profile builds. It is not GSX syntax and does not claim an editor/LSP or complete semantic source provenance.", "B084");
    add("async-diagnostic-locations", "ExampleAsyncDiagnosticLocations", "Locate an async type error", "Tooling",
        "examples/tooling/async-diagnostics/Invalid.gsx", "",
        "Compare a rejected integer argument with the corrected boolean expression; compiler errors identify the actual argument token.",
        "Code-only async-function profile examples, not UI components. Actual compiler checks reject Invalid.gsx, accept Correct.gsx and verify Unicode codepoint columns, source excerpts and originating function files. No browser preview or full semantic editor analysis applies.", "B084", "", "examples/tooling/async-diagnostics", "tests/async_diagnostic_locations.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("Invalid.gsx");
    entries[entries.len - 1].files[1] = gs::store("Correct.gsx");
    add("sync-helper-diagnostics", "ExampleSyncHelperDiagnostics", "Repair a local helper type restriction", "Tooling",
        "examples/tooling/sync-helper-diagnostics/Invalid.gsx", "",
        "Compare a rejected local synchronous record helper with the supported async helper repair.",
        "Code-only async-profile inputs, not UI components. The compiler points to the unsupported record operation in standalone and private server helpers, preserves the last valid output, and accepts ordinary scalar/text helper locals. The corrected source executes through existing async record lowering. Ordinary imported Goose helpers have a separate conversion contract.", "B084", "", "examples", "tests/sync_record_helper_rejection.py");
    entries[entries.len - 1].file_count = 3;
    entries[entries.len - 1].files[0] = gs::store("tooling/sync-helper-diagnostics/Invalid.gsx");
    entries[entries.len - 1].files[1] = gs::store("tooling/sync-helper-diagnostics/Correct.gsx");
    entries[entries.len - 1].files[2] = gs::store("async_constants/capabilities.goose");
    add("async-cycles", "ExampleAsyncCycles", "Named async cycle diagnostics", "Tooling",
        "tests/async_cycles.py", "",
        "The actual CLI checks exercise named direct, mutual and helper call-cycle errors in the Goose-written async compiler.",
        "Code-only Python test orchestration. The embedded GSX cases are the real compiler inputs; no browser UI applies. This covers static async call graphs, not runtime reactive cycles, deadlock freedom or complete scheduler safety.", "B051", "", "", "tests/async_cycles.py");
    add("typed-frontmatter", "ExampleTypedMeta", "Typed Markdown metadata", "Content",
        "examples/content/typed-meta.md", "/demos/typed-content",
        "Pass required string, boolean and integer frontmatter into an ordinary typed GSX layout.",
        "Actual native static content output from these two files. Missing or mismatched required fields fail during compilation. No runtime YAML parser, optional/default fields or rich nested metadata.", "B227, B098", "", "examples/content", "tests/typed_frontmatter.py");
    entries[entries.len - 1].file_count = 2;
    entries[entries.len - 1].files[0] = gs::store("typed-meta.md");
    entries[entries.len - 1].files[1] = gs::store("TypedMeta.gsx");
    add("markdown", "ExampleMarkdown", "Markdown pages and layouts", "Tooling",
        "docs/learn/routing.md", "/learn/routing",
        "A real Markdown page supplies typed frontmatter and content to its matching GSX layout.",
        "Native rendered preview of the exact authored source. Required string metadata and static layout slots work; general YAML, reactive/async children, automatic content catalogs and SSG export are outside this example. Use Source in the preview to inspect Markdown and its template.", "B098, B017, B011");

    add("zero-arguments", "ExampleZeroArguments", "Async functions without arguments", "Tooling",
        "examples/async/ZeroArguments.gsx", "",
        "Zero-argument helpers and async calls compose with keyed I/O through the existing owned task frames.",
        "Compiled native/Wasm parity fixture. The standalone diagnostic entry still takes one integer; internal calls and typed server functions accept zero arguments. The live server-functions example also shows a source-less async signal restored without refetch.", "B004, B016");

    add("server-actions", "ExampleServerActions", "Explicit server actions", "DOM and forms",
        "examples/actions/Component.gsx", "/server-actions",
        "Edit local field signals, then explicitly submit a typed native backend write. isPending(response) follows the owned request; only the confirmed result updates the response.",
        "One static component, up to four scalar action result targets and bounded integer/boolean/string arguments. The public demo stores preferences in process memory. No database durability, auth, optimistic updates, automatic retry or general async handlers.", "B157, B158, B159, B016, B014", "", "examples/actions", "tests/actions_browser.mjs", "build/example-verification/server-actions.json", "server-actions", "wasm-browser");
    add("owned-text", "ExampleOwnedText", "Owned text signals", "Reactivity",
        "examples/text/OwnedText.gsx", "/owned-text", "Writable text, a derived value and a live read-only string prop use ordinary signal reads and staged writes.",
        "Bounded 256-byte UTF-8 values with canonical pointer-free storage. Equality, conditional selection and byte len are supported; general string operators and string collections remain open.", "B137, B009", "", "", "tests/text_browser.mjs", "build/example-verification/owned-text.json", "owned-text", "wasm-browser");
    add("text-inputs", "ExampleTextInputs", "Text input and textarea", "DOM and forms",
        "examples/text/TextInputs.gsx", "/text-inputs", "Bind value and use a typed onInput event. Equal values preserve selection, composition waits until it finishes, and text is checked before publication.",
        "Static text/search inputs and textarea in this preview. Values are bounded to 256 UTF-8 bytes; overflow is rejected rather than truncated. Keyed/collection controls, other input types, general forms and preactivation event replay remain open.", "B138, B012", "", "", "tests/text_browser.mjs", "build/example-verification/text-inputs.json", "text-inputs", "wasm-browser");
    add("server-loading", "ExampleServerLoading", "Loading server functions", "Async and streams",
        "examples/server_boundaries/LoadingServer.gsx", "/server-loading",
        "Independent server reads start together. Native SSR calls in process; browser refresh uses typed RPC and retains the previous coherent panel.",
        "Completed-only SSR, static Loading scopes and scalar arguments/results in this teaching example. Source-backed server/shared files are included in the dashboard sample; no database, auth or streaming.", "B133, B005, B016", "", "", "tests/server_boundaries_browser.mjs", "build/example-verification/server-loading.json", "server-loading", "wasm-browser");
    add("server-errored", "ExampleServerErrored", "Recovering server-function failures", "Async and streams",
        "examples/server_boundaries/ErroredServer.gsx", "/server-errored",
        "A native backend or browser RPC failure selects the safe Errored fallback; explicit scoped retry retains output and source repair recovers.",
        "One static error scope. Failed retries renew reset authority; unrelated panels retain their DOM. No rich/domain error codec, nested errors, Show/For error pages, auth or streaming.", "B134, B052, B016", "", "", "tests/server_boundaries_browser.mjs", "build/example-verification/server-errored.json", "server-errored", "wasm-browser");
    add("server-two-errored", "ExampleServerTwoErrored", "Independent server-function failures", "Async and streams",
        "examples/server_boundaries/TwoErroredServer.gsx", "",
        "Keep two sibling server panels independent while either panel fails, retries or recovers.",
        "Code-only bounded two-scope proof. Manifest-derived native/O2 and Chromium/Firefox checks cover isolated and simultaneous failures, sibling retention and recovery. Nested server error trees, rich errors, auth and production transport remain unsupported.", "B016", "", "examples/server_boundaries", "tests/server_two_errored.py");
    entries[entries.len - 1].file_count = 4;
    entries[entries.len - 1].files[0] = gs::store("TwoErroredServer.gsx");
    entries[entries.len - 1].files[1] = gs::store("TwoErroredFunctions.gsx");
    entries[entries.len - 1].files[2] = gs::store("TwoErroredFunctionsServer.gsx");
    entries[entries.len - 1].files[3] = gs::store("two_errored_capabilities.goose");
    add("server-reveal", "ExampleServerReveal", "Reveal over server functions", "Async and streams",
        "examples/server_boundaries/RevealServer.gsx", "/server-reveal",
        "Eager server calls and handled failure output use the same Reveal ordering and ownership as local async functions.",
        "Static sequential/together/natural policies are checked with the error in either slot. This preview resumes completed native SSR; first-pending ordering is native/Wasm-tested, not a pending-work browser handoff.", "B135, B005, B016", "", "", "tests/server_boundaries_browser.mjs", "build/example-verification/server-reveal.json", "server-reveal", "wasm-browser");
    add_sample("filesystem-site", "ExampleFilesystemSite", "Filesystem website", "Applications",
        "examples/apps/filesystem-site/build.goose", "",
        "Build a complete website with Goose configuration, filesystem routes, nested layouts, typed Markdown, shared navigation, component callbacks and retained keyed counters.",
        "Downloadable installed-CLI project. Source tabs show every authored file. Run gandr check, build or dev with this project directory. The seven-route native host, Markdown/layout chains and counter Wasm are executed in focused checks; this explorer is source-only and does not launch a second website inside its Preview tab. Synchronous GSX/Markdown layouts and one shared stylesheet are supported; dynamic routes, server functions and streaming are outside this sample.", "B082, B017", "", "examples/apps/filesystem-site", "tests/site_filesystem_browser.mjs");
    entries[entries.len - 1].download = gs::store("/downloads/samples/filesystem-site-source.zip");
    entries[entries.len - 1].file_count = 13;
    entries[entries.len - 1].files[0] = gs::store("build.goose");
    entries[entries.len - 1].files[1] = gs::store("routes/index.gsx");
    entries[entries.len - 1].files[2] = gs::store("routes/about.gsx");
    entries[entries.len - 1].files[3] = gs::store("routes/blog/(blog).gsx");
    entries[entries.len - 1].files[4] = gs::store("routes/counter.gsx");
    entries[entries.len - 1].files[5] = gs::store("components.gsx");
    entries[entries.len - 1].files[6] = gs::store("app.css");
    entries[entries.len - 1].files[7] = gs::store("README.md");
    entries[entries.len - 1].files[8] = gs::store("routes/learn.gsx");
    entries[entries.len - 1].files[9] = gs::store("routes/learn/(learn).gsx");
    entries[entries.len - 1].files[10] = gs::store("routes/learn/counter.gsx");
    entries[entries.len - 1].files[11] = gs::store("routes/learn/article.gsx");
    entries[entries.len - 1].files[12] = gs::store("routes/learn/article/(article).md");
    add_sample("dashboard", "ExampleDashboard", "Operations dashboard", "Applications",
        "examples/apps/dashboard/App.gsx", "/apps/dashboard/",
        "A complete native-SSR/browser-Wasm dashboard with concurrent server functions, retained refresh, safe error/retry and independent panels.",
        "An editable metric lookup uses owned UTF-8 arguments, cancellable server RPC and stale-response guards. All authored application files, configuration, standalone native host and CSS are shown. Build inside a Gandr checkout; the deterministic HTTP service is not a database or authenticated production API. No persistence, mutations, streaming or pending resumption.", "B136, B140, B022, B001, B104", "", "examples/apps/dashboard", "tests/server_boundaries_browser.mjs", "build/example-verification/dashboard.json", "dashboard", "wasm-browser");
    entries[entries.len - 1].download = gs::store("/downloads/samples/dashboard-source.zip");
    add_sample("todo", "ExampleTodo", "Gandr Todo application", "Applications",
        "examples/apps/todo/App.gsx", "/apps/todo/",
        "A complete browser-persistent Todo application built from the experimental client collection profile.",
        "Runnable client-only application. The Code view includes the actual App.gsx plus its helpers, configuration, build script, README and stylesheet. Persistence uses browser storage. The source archive builds inside a Gandr checkout using its Goose toolchain. There is no SSR, database, backend or general store claim.", "B009, B010, B013, B022", "", "examples/apps/todo");
    entries[entries.len - 1].download = gs::store("/downloads/samples/todo-source.zip");
    // One public walkthrough per concept family; no copied source or mixed-profile app.
    chapter("text-inputs", "Controlled text and multiline input", "Connect text fields and a textarea to the same owned value. Start with shared edits, then explore multiline text, Unicode and controlled reset behavior.", [gs::store("textarea")]);
    chapter("static-loading-fallback", "Composing static Loading fallbacks", "Build a reusable waiting view in stages: a pure component, literal props and finally Children. These fallbacks are expanded at compile time and do not create another reactive owner.", [gs::store("static-loading-props"), gs::store("static-loading-children")]);
    chapter("effect-cleanup", "Effects, cleanup and captured values", "Follow one effect lifetime: acquire a handle after publication, release it before rerun or disposal, then capture scalar and owned text values safely.", [gs::store("effect-captured-cleanup"), gs::store("effect-bool-cleanup"), gs::store("effect-text-cleanup")]);
    chapter("callbacks", "Component callbacks and typed values", "Keep state in the owner and pass an operation to a child. Progress from intent-only callbacks through forwarded bool/text values to nominal record and enum payloads. Returning projections and keyed ownership have separate contracts.", [gs::store("zero-argument-callbacks"), gs::store("bool-callbacks"), gs::store("string-callbacks"), gs::store("record-callback"), gs::store("nested-record-callback"), gs::store("enum-callback")]);
    chapter("helper-imports", "Importing helpers and repairing diagnostics", "Follow a portable helper from a valid import to actionable repairs for paths, namespaces, value shapes and dependency graphs. Each case keeps its compiler guide and source; the final async helper case uses a separate profile.", [gs::store("direct-helper-imports"), gs::store("module-packages"), gs::store("imported-record-diagnostics"), gs::store("import-boundaries"), gs::store("helper-import-graphs"), gs::store("helper-body-literals"), gs::store("sync-helper-diagnostics")]);
    chapter("async-mutable-assignment", "Saved locals and owned mutation across awaits", "Start with a mutable scalar and an immutable snapshot, then replace text and whole records before editing nested fields. The sources remain separate standalone async cases, with explicit await, ownership and bounded failure rules.", [gs::store("async-var-initializer"), gs::store("async-mutable-text"), gs::store("async-mutable-record"), gs::store("async-record-compound"), gs::store("async-mutable-updates"), gs::store("async-mutable-enum-record")]);
}
