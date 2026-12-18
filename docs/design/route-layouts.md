# Matched GSX route layouts

B200 extends B017 through B199's ordinary required Children slots. A sibling
file/folder pair (`blog.gsx`, `blog/`) defines a branch layout. The file contains
one `fn Layout(children: Children)` component; shared component/record definitions
belong in the configured shared include. Leaf files define `fn Page()` and no
required route props. Named indexes and physical pathless-group discovery retain
their existing URL rules. Layout branches do not compete with their index leaves.

The Goose compiler parses each layout as a real component, gives layout/leaf
entries private names, and composes invocations outer-to-inner beneath the
selected root. This preserves independent reactive state, ordinary handler scopes,
exact-once child placement and static head declaration order. No runtime template
interpreter or new scheduler is added. The compiler --layout list is outer-to-inner;
source hashes include ordered, length-framed layout bytes. routeLayouts:1 and
layoutCount annotate the manifest; existing Children schema pairing remains.
Async/collection/action profiles reject --layout in this slice.

A one-parameter layout can surround Markdown, including a nested typed static
frontmatter template. Metadata templates retain their previous required string
fields, exact static substitution and validation rules. A metadata-only layout
rejects a GSX leaf with an explicit frontmatter contract diagnostic. Markdown
still requires a frontmatter block; unknown/unconsumed fields remain errors.

Discovery, code generation, semantics and layout diagnostics are Goose. Python
only runs the existing build plan. The page cache already tracks every matched
layout, so leaf edits rebuild one page, inner layout edits rebuild descendants,
and unrelated routes remain cached. A layout event makes each descendant leaf
interactive. Every leaf gets its own whole-chain state/Wasm; full-document route
navigation resets the chain. Persistent layout state, public client routing,
async route configuration, root-shell declarations and dynamic URL inputs remain
separate work. Native SSR and Source use exact authored snapshots, not live reads.

The four-file website demo lives at website/routes/demos/route-layouts.gsx and
route-layouts/, exposed at /demos/route-layouts and /demos/route-layouts/details.
The catalog's explicit Goose file list reuses the existing multi-file viewer;
there is no extra application JSON manifest or copy of the demonstrated code.
Its Code/Preview entry is /docs/examples/route-layouts and Learn guide is
/docs/building/layouts.

Focused checks: npm test -- --route-layouts-only and node
tests/route_layouts_browser.mjs against the current preview. Native/Wasm tests
assert actual byte-state parity, targeted DOM writes, reactive/metadata ordering,
invalidation and required slot diagnostics; browser tests verify serving, source
chain order, separate modules, live controls and actual documentation players.
Legacy routing/content tests retain broader existing behavior; reports belong
under build. Full-suite and precision benchmark runs remain deferred.
