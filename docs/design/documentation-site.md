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

## Dark visual direction — December 19

The shared site uses charcoal surfaces, orange accents drawn from the mascot,
bright headings, and a consistent sticky navigation bar across Learn,
Reference, samples, extensions, features, benchmarks and roadmap pages.
The landing hero reserves its background for the reaction animation and places
the large mascot on the left. Below that band, the title and intro occupy the
left column and the source-backed live Counter occupies the right. Smaller
screens stack the two columns.

`Hero` in `website/components.gsx` reserves `#hero-reactions` for the separately
authored decorative reaction visualization. This element fills the hero behind
its content, receives no pointer events, and is hidden from assistive technology.
A contrast overlay keeps the mascot clear. The integrated WebGL2 hero sizes
to this container, pauses offscreen and respects reduced motion. A separate
fixed quiet background serves the other site pages and stays mounted across
document navigation. The native shell serves the selected runtime modules
locally; static gradients remain the fallback. See [animation integration](website-animations.md).

The original PNG remains the served mascot asset, including a prominent
landing-page mascot above the intro, raised into the desktop navbar with a
soft local blur mask. The code panel is lifted into the hero/intro transition
to show a partial code preview before scrolling. The compact navigation brand is hidden
on the landing page until the large mascot has scrolled above the sticky header;
other pages show it immediately. The website presentation adapter measures the
actual image/header bounds and handles restored scroll positions and document
navigation. The navigation crops the image to emphasize the head while the clean
mascot artwork is revisited;
this does not modify the image or complete B090. Main-repository publication
remains pending visual review.

Focused validation: Chromium and Firefox passed 18 checks covering dark initial
rendering with JavaScript disabled, exact live CSS bytes, six shared-navigation
pages, desktop/mobile overflow, exact Counter source, and increment/reset.
Reports and screenshots are local under `build/dark-site-review`. The website
shell now uses the existing development CSS capability for the initial
`/site.css` response, avoiding a flash of an older embedded stylesheet before
CSS replacement runs. Production still serves its captured stylesheet.

## Reader navigation and content organization — December 19

Learn and Reference use collapsible sections and topic subgroups, with vertical
guides beside their contents. The selected article opens its ancestors and is
scrolled into view only when needed. Previous/Next article links derive their
titles and reading order from the sidebar, staying within the current section.
Getting Started keeps Why Gandr immediately after Overview; Why Goose is a
separate, attributed article. Framework/website setup and SDK packaging belong
under Contributing, while Quick Start and application development use installed
commands. Printed-result blocks consistently use an Output label; repeated
labels are bold paragraphs rather than duplicate heading anchors.

Prose links across content pages are visibly underlined. Inline-code lookup
terms retain their boxed treatment, without turning ordinary links into pills.
Teaching previews share the website theme and center without squeezing the
Counter's derived-value row; full sample applications retain their own styles.
Learn/Reference article backgrounds are transparent over the distant animation.
The landing reaction canvas covers the initial viewport independently of the
logo/intro/example layout, and the compact brand blurs in with a reduced-motion
alternative.

Development Source views show the same hot-reloaded root stylesheet as the
served page. This snapshot is obtained before parsing Source metadata, preserving
Goose's borrow checks; production retains captured bytes. The async illustration
starts in streaming mode and separates available shell output, shared-deadline
slots, and the subsequent deferred patch phase. It remains a teaching simulation.
Focused native and Chromium/Firefox reports are under `build/docs-ui-review`.

## December 19 reader-facing copy and footer README

The landing page now links to Samples rather than a dead in-page CTA. Its
remaining sections describe current authoring, compilation and navigation, with
Learn/Reference/Samples/Extensions entry points and Goose/Solid/Leptos/Qwik/Par
credits. tests/landing_content.mjs verifies navigation, Counter,19 destinations
and responsive widths in Chromium/Firefox.

A separate documentation reader-value review removed website-pipeline narration
from11 Learn/extension pages, replacing it with example behavior. The contributor
guide records this authoring rule. Source fences, directives, attribution and
supported-scope limits are preserved;39 selected documentation cases pass with2
explicit skips. See build/docs-reader-review/findings.md for the review.

The footer Project README now opens /readme, rendered from the unchanged root
README once at startup by pinned goose-markdown v1.1.1 with tables and heading
anchors. /source/readme remains its exact escaped source. The website adapter
resolves repository-relative links and maps Learn/Reference files to their local
articles. This does not change compiler Markdown/executable-fence support.
Native checks: tests/readme_render.py; browser publication: tests/readme_site.mjs.

## Beta notice

The shared SiteNav includes a Beta badge linking to the roadmap, separate from
the landing brand so the status remains visible while that logo is hidden.
README, Quick start and Installation identify Gandr as beta and explain that
APIs and supported features may change between SDK versions. This is release
status copy, not a change to the SDK versioning or supported feature contracts.

## Live preview output

Source-backed iframe viewers opt into program stdout/stderr capture through
data-gandr-capture-output. The existing browser bridge retains at most16KiB of
UTF-8-decoded output and coalesces notifications per microtask; no logging history
is retained for ordinary application mounts. The parent presentation helper
accepts only same-origin messages from its own preview frames and writes text
into an Output panel created when actual output arrives. This includes initial
effect output, preserves equal printed occurrences and leaves developer-console
logging intact. Clear only clears output; Code/Preview switching retains it.
This is a host presentation capability, not a second reactive application model.
The published0.1.0-beta.1 SDK remains immutable; this follow-up is Unreleased.

## Teaching-preview spacing

The injected website/public/preview-layout.css supplies spacing for class-free
teaching examples: root gaps, paragraph/group margins, control margins, label
gaps, bounded field widths and padded unstyled sections. Fragment text occupies
a separate row, and compact counter values retain an inline flex group. New
rules require gandr-teaching-preview; /apps/ full samples retain their own CSS.
Desktop/mobile Chromium and Firefox checks cover effect fragments, the nested
Counter, form labels/controls and sample exemption, with actual interactions.
Proof/screenshots: build/preview-spacing/proof.json. No framework/source example
changes, full-suite run, release rebuild or Git publication accompanies this CSS
change.
