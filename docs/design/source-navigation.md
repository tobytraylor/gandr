# Source navigation

Gandr's Source views display the exact authored files captured by the current
site build. GSX source uses the presentation lexer and preserves the source
text in the rendered `code` element. For the bounded component-navigation
slice, a GSX tag links to a definition only when the captured source set
contains a matching top-level `fn Name(...)`. Resolution is local-first: a
definition in the displayed route/layout source shadows a shared definition;
otherwise the shared website definitions are used. Shared definitions are
available at `/source/components#component-Name`; a component defined in a
route or layout source links to that route's captured source at a generated
unique anchor such as `/source/page/<route>#component-file1-Name`.

Unknown capitalized tags remain ordinary highlighted text. Tags inside strings,
comments and prose are never treated as component references. Definition
anchors are emitted at the corresponding function declaration. Route, layout,
Markdown and stylesheet snapshots continue to come from the route provenance
manifest and are shown in source order.

Captured imported GSX/Goose files are also indexed by the route Source view.
The compiler's route manifest supplies the closure; the source viewer does not
walk the filesystem or search unrelated names. A unique imported definition
links to its exact captured file and anchor. If two captured files define the
same component name, the viewer leaves that use as highlighted text until a
semantic import binding can disambiguate it. Local definitions always shadow
closure candidates, and names in strings/comments are not links.

The example generator emits a checked alias map from the catalog's real
component/source entries. A generated display component links to a dedicated
`/source/example/<name>` endpoint. That endpoint is keyed only by the generated
map, embeds the exact authored bytes and their build-time SHA-256, and exposes an
explicit generated-wrapper anchor before showing the authored file. It never
reads a source path or discovers a component by searching request-time bytes.
Generated wrappers are labeled as generated references rather than presented as
the authored implementation. The map is source metadata, not a second module
resolver, and its paths remain restricted to checked catalog inputs.
For registered multi-file examples, the map also carries the complete checked
file group and every generated `Source`, `Player`, and `FileNSource` alias. The
endpoint renders each captured file in order, so a child component can be
followed recursively without exposing the generated aggregate wrapper.

This is not a complete semantic language server. Arbitrary package graphs,
re-exports, dynamic component values and unresolved generated aliases remain
future work. The browser check exercises exact route/import source bytes and
back navigation in Chromium and Firefox; generated build artifacts must be
refreshed when the shared syntax library or catalog changes.

December17 implementation qualification uses the shared lexer for declaration
collection, local/shared lookup and definition anchors, including triple strings,
nested comments and GSX child text. The shared component file is taken from the
compiled landing-page source closure. Registered generated aliases include the
entry, Source, Player and FileNSource names; their endpoint carries the complete
registered project-file group. This is a frozen source viewer, not an LSP or a
resolver for language constructs unsupported by the compiler. Focused commands:
`python3 tests/source_navigation_map.py`, `python3 tests/api_links.py`, and
`node tests/source_navigation_imports.mjs` against the rebuilt local website.
