# Learn and Reference website

B088 first implementation, December 10. Native Learn/Reference navigation and
curated topic groups use shared GSX. The new Learn and keyword/API Reference
pages are Markdown inputs to the existing typed GSX documentation template.
The GSX overview and existing routing/Leptos guides remain available. Code
examples use the checked source-display components, not handwritten copies.

## Navigation and outline

The left tabs are real page links, so selecting Reference works without browser
JavaScript or an application Wasm module. The native Goose document helper
(src/lib/docs_navigation.goose) selects the section/page and derives the right-hand
outline from the actual rendered h1–h3 headings. It preserves authored IDs,
generates collision-safe IDs where missing, flattens inline heading markup and
leaves escaped code examples out of the inventory. The helper handles normal
compiler-generated data attributes without depending on attribute order.

The generic site presentation host measures the heading positions and updates
aria-current=location. It uses a single scheduled animation frame for scroll,
resize, font/layout and pageshow updates; it does not reuse Solid's code.
Anchors are native links and remain useful without scripting. The desktop
sidebars are sticky with bounded independent scrolling; smaller screens retain
native topic navigation and hide the right rail. Reduced motion is respected.
This is document presentation, not a client application router or a JavaScript
reactive model.

## Content scope

Only supported features/slices have published guides. Limits on partial async,
collections, ownership, metadata and tooling behavior stay explicit. Missing
features and their future Learn/Reference/example/test work are recorded for
discussion in [the coverage matrix](documentation-coverage.md), B104 and existing
feature IDs. In particular, no speculative Deployment guide is published.

The outline takes organizational guidance from [Solid Learn](https://docs.solidjs.com/)
and [Solid Reference](https://docs.solidjs.com/reference/), while describing
Gandr's actual syntax rather than reproducing its JavaScript API surface.

## Benchmarks naming

/benchmarks is now the saved complete comparison, and /benchmarks/history retains
the run archive and reproduction information. The former /performance URL is a
native compatibility entry to the comparison. Raw /benchmarks/data URLs and
immutable measured artifacts are unchanged. No timing rerun accompanies this
presentation change.

## Verification

scripts/check-docs-navigation.py checks native heading inventory, escaping,
collision handling and native section/page selection; --sanitize instruments
those cases with ASan/UBSan (LeakSanitizer disabled). The --docs-navigation-only
prototype suite also checks native destinations, both browser engines, real
scrolling in both directions, direct hashes, history restoration, no-JavaScript
navigation, exact source provenance and responsive layouts. The existing site
suite retains the saved benchmark matrix/history, source fidelity and all live
example checks.

The private VS Code extension already exists (B058/B059). Download/publication
work is B107; the Svelte integration/tooling discussion inventory is B106.
