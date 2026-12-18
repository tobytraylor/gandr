# Content pages, shared libraries and rendering modes

Requirements recorded December 10, 2026. Toby requests Markdown-authored pages
rendered through GSX templates, reusable project libraries, and a mixture of
request-rendered and build-generated routes. B098–B100 track these requirements
alongside routing B017, delivery B018, deployment B027 and executable docs B001.
The static first slice powers documentation and the filesystem-site sample; see [the implemented contract](markdown-content.md). Sections below preserve the broader design and open choices, not a claim that all requirements are implemented.

## Markdown pages with GSX templates — B098

Use ordinary Markdown for content-heavy pages. A shared GSX template supplies
navigation, layout, typography, document metadata and supported interactive
components. Learn/Reference documentation is an intended use; application
interfaces can remain GSX.

Specify one discovery convention, typed document metadata and a template
content/children contract. Handle headings/anchors, links/assets, semantic HTML,
highlighted code fences and original source locations. Decide raw HTML policy
explicitly. A code fence is content; testing/executing an example remains an
explicit trusted-build operation through B001.

Preserve one authored source for code and live examples. Generate code/output
from the same files/blocks that are compiled and tested, rather than pasting
copies into Markdown. Start with plain Markdown and deliberate component/example
references; a general MDX-like expression language is not selected. Exact
metadata/directive syntax remains open. Parsing/template lowering belongs in
Goose, with host tools only orchestrating builds.

### Typed frontmatter as layout input — B098/B011

December 10 accepted requirements: the ordinary `children` parameter works for
layout composition; Markdown frontmatter must also be available to its template,
with a way to require fields and report missing data as a build error. This is
design agreement, not working Markdown/compiler support.

Proposed spelling (not accepted syntax or a currently compilable example):

```gsx
struct ArticleMeta { title: string, description: string }

fn Layout(children: Children, page: ArticleMeta) {
    return (
        <article>
            <h1>{page.title}</h1>
            <p>{page.description}</p>
            {children}
        </article>
    );
}
```

Illustrative Markdown input (YAML spelling remains a proposal):

```markdown
---
title: Signals
description: Values that update their dependents.
---

The page body goes here.
```

The route/content build parses frontmatter as data, checks it against the
declared metadata contract and supplies the typed value as an ordinary layout
input. Required means present and correctly typed; it does not automatically
mean a nonempty string or another application-specific constraint. Report a
missing required title, incompatible value or absent block with required fields
at the original Markdown path/location and point to the required schema field.
Do not emit a partial successful site or defer these source errors until an
HTTP request. An absent block can only be valid when the contract requires no
fields or explicitly supplies defaults. This is a build diagnostic, not a new
Goose exception mechanism.

Optional fields/defaults must be explicit; their exact Goose-compatible type
syntax remains open. Metadata belongs to the matched leaf page, including named
indexes, and is separate from its content output. Nested layouts must receive
their declared inputs through a statically checked contract; required fields
must not silently appear through ambient inheritance or spelling-based lookup.
The exact shared-schema/composition rule and how a GSX page supplies equivalent
typed metadata still need discussion. Validate authored frontmatter during both
SSR and SSG builds; this does not require request-time data to be build-time.

Use ordinary data/record access rather than introducing reactive frontmatter or
another keyword. Avoid automatic duplication between frontmatter and head tags:
the design must specify how layouts can deliberately feed existing Title/Meta
components, without claiming current static head extraction already supports
that input. Source inspection must retain the original frontmatter text and
resolved template/schema provenance. Frontmatter format, supported value kinds,
unknown-key policy and validation/default spelling remain open.

## Folder content collections — B098/B017

December 10 requirement: expose the Markdown pages within a folder as a typed
collection so applications can generate an index, sidebar, previous/next links
or other navigation. Each page must independently receive its applicable layout
chain. Recording this requirement does not start implementation; exact API
details below remain proposals. Toby accepted the collection defaults after
this discussion: direct members by default, explicit nested/tree selection and
optional frontmatter ordering with deterministic fallback.

Keep three inputs conceptually distinct:

| Input | Meaning |
| --- | --- |
| `children` | The current matched page's rendered body, or the next nested layout's output |
| `page` | The current page's validated frontmatter |
| `pages` | A declared folder collection of page descriptors for navigation/listings |

For example, `docs.gsx` wraps `docs/(documentation).gsx`, `docs/signals.md`
and `docs/effects.md`. The index can list the Markdown entries with links; the
same collection can feed the sidebar on each individual article. Opening
`/docs/signals` renders that article through `docs.gsx`; listing it in the index
does not render its body or instantiate its component output.

Generate this catalog from the same route/content discovery and frontmatter
validation used to build the pages. A descriptor should expose its generated
route identity/URL and typed metadata, plus suitable hierarchy identity where
needed. Public URLs must follow named indexes, groups and route normalization,
not string concatenation with source filenames. Source references for public
inspection remain separately governed by B096's allowlist/provenance rules.
The generated catalog is data: importing or iterating it must not execute every
page, start each page's async requests or consume its output streams. It is not
a directory scan on each HTTP request, a reactive collection of mounted child
components, or an implicit request to bundle all page bodies into browser Wasm.

Accepted direction: direct folder members by default, with explicit descendant/tree
selection for multilevel documentation navigation. Preserve hierarchy rather
than silently flattening it. Define selection relative to a declared, build-known
content scope, including how pathless groups and nested layout branches behave;
avoid ambiguous ambient lookup by caller location. Keep stable deterministic
ordering, with an optional declared frontmatter order field and a stable fallback
tie-breaker; final field spelling/default remain open. Landing entries must be
identifiable so an index can deliberately omit itself. Menu visibility/filtering
is separate from whether a page exists or is exported; it is not access control.

Validate all selected entries against the declared collection metadata schema
and report malformed or missing required fields at the original Markdown source.
Nested scopes with different schemas need explicit checked composition, not
untyped metadata bags or silent inheritance. How templates/pages request the
catalog (ordinary generated module import versus explicit router input), generic
type spelling and optional page-body rendering APIs remain open.

Additions/removals, route moves, metadata edits and changed selection/order rules
must invalidate affected indexes/sidebars and their generated output, while
preserving unaffected page caches where dependencies permit (B045). SSR and SSG
must read matching published catalog/page versions (B100). Content discovery,
validation and catalog generation belong in Goose; Python only orchestrates.

## Folder layouts — B017/B098

B200 now implements matched GSX Children layouts in the default route profile,
including reactive wrappers around static Markdown templates. See
[the implemented contract](route-layouts.md). The requirements below retain
broader design context; persistent/async route composition and root-shell
declarations are not implied.

Toby requests automatic application of a GSX template to a folder of pages.
The current selected direction is **Solid-style matching layout files and
directories**: `docs.gsx` supplies the wrapper for pages in `docs/`. This
supersedes the earlier `+layout.gsx` selection following Toby's December 10
clarification: prefer Solid's routing conventions, consult TanStack for stronger
alternatives and Leptos for relevant ideas/Wasm engineering; use Svelte-specific
conventions only for a concrete gap in those references. This is selected design,
implemented for static Markdown in [the first slice](markdown-content.md), not general GSX/async layouts. Keep one canonical convention rather than
support both layout spellings.

Toby explicitly prefers descriptive page filenames over SvelteKit's repeated
`+page` files. Keep `about.gsx`, `docs/signals.md` and similar route names;
December 10 decision: adopt Solid-style **named index pages**. A filename whose
whole stem is parenthesized contributes no URL segment: `blog/(blog).gsx` maps
to `/blog`, `docs/(documentation).md` to `/docs`, and `(home).gsx` to `/`.
The descriptive label need not match the folder name. Parenthesized directories
remain pathless route groups, a separate use of the same URL-omission rule.
Existing `index.gsx` support is retained; prefer descriptive named indexes for
new examples. Duplicate resolved URLs must fail, including a named index plus
`index` or multiple named indexes in the same effective route. Do not introduce
a `+page.gsx`/`+page.md` requirement. A named index supplies landing content,
whereas a matching sibling file supplies the enclosing route layout.
Named index files are now implemented for GSX and Markdown routes.

```text
routes/
  (home).gsx                   /
  docs.gsx                     Layout for the docs/ branch
  docs/
    (documentation).md         /docs
    signals.md                 /docs/signals
    reference.gsx              Nested layout for docs/reference/
    reference/
      imports.md               /docs/reference/imports
```

A layout applies to pages in its matching directory and descendants, including both
Markdown and GSX pages. Nested layouts compose from outermost to innermost:
documentation frame, optional reference frame, then page content, inside the
application root shell. A matching file creates a layout branch; its named index
child supplies that branch's landing content. Thus `docs.gsx` plus
`docs/(documentation).md` is valid planned composition, not two competing pages.
Two index children resolving to the same URL must still fail. A descriptive GSX
file without a matching directory remains an ordinary page. Pathless route groups
can organize branches without adding URL segments. Exact root-shell and pathless
layout declarations remain open; do not invent another reserved filename yet.

Reuse the typed component/content-slot model rather than a separate Markdown
wrapper system. Exact layout function/content-slot syntax remains B011 design
work. Required inherited `from (...)` inputs should be checked against the
composed layout chain; ordinary CSS inheritance follows the resulting DOM.
Head collection, async ownership/disposal and SSR/SSG must use that same chain.
An SSG route cannot silently depend on request-only state in an ancestor layout.

Include every applicable layout and its transitive imports in build dependency
keys; editing a folder layout should invalidate the affected subtree. Record the
chain in routing/source manifests and diagnose malformed layouts, collisions,
missing required inputs and unsupported composition. Future client navigation
needs explicit shared-layout identity/lifetime behavior; current document-based
navigation does not already retain layout instances. Layout reset/escape syntax
is not selected for the first slice.

Reference comparison: [SvelteKit](https://svelte.dev/docs/kit/routing#layout)
uses `+layout.svelte` in a directory and nests layouts. Solid's
[nested convention](https://docs.solidjs.com/reference/filesystem-routing/conventions/)
uses a matching file/directory pair, such as `blog.tsx` and `blog/`. The latter
is now our direction; the former comparison records the superseded proposal.

SolidStart's legacy [named-index documentation](https://v1.solidjs.com/solid-start/v1/building-your-application/routing#renaming-index)
is the reference for the parenthesized page convention. Named index pages do
not become layouts; matching sibling files supply layouts.

[TanStack's conventions](https://tanstack.com/router/latest/docs/routing/file-naming-conventions)
support pathless layouts, nesting escapes, route groups and configurable index
and route tokens. Consult its route-tree/type-safety/navigation design without
adopting all equivalent filename syntaxes. The governing minimal-language goal
still applies. This routing reference preference does not change Solid 2.0 as
the general reactive API reference or Leptos as the Wasm engineering reference.

## Layout content slots — B011/B017

Current B199 implementation: ordinary components support one required `Children`
parameter, exact-once placement and forwarding, with lexical caller bindings and
existing runtime ownership. See [the implemented contract](children-slots.md).
Static Markdown already uses the same type name. Automatic runtime route-layout
application, dynamic first-class output values and the broader renderer-neutral
stream contract below are not implemented. The December10 proposal that follows
is historical design context; its ordinary-component unsupported statements are
superseded by B199.

December 10: Toby confirmed matching sibling layout files/directories and then
accepted an ordinary typed `children` parameter as the default slot direction.
Exact type/entry spellings and the detailed semantics below remain proposals,
not implemented compiler support. Keep this separate from the renderer's pending
HTML placeholder slots in B020.

Use an ordinary typed `children` parameter as the default content slot,
shared by route layouts and reusable components. `Children` below is a proposed
built-in composition type, not an existing Goose type or HTML string. No new
`slot` keyword or route-only outlet mechanism is selected.

```gsx
// Proposed routes/blog.gsx layout; not currently compilable.
fn Layout(children: Children) {
    return (
        <main class="blog">
            <BlogNavigation />
            <section class="blog-content">
                {children}
            </section>
        </main>
    );
}
```

The router resolves the matched branch and supplies the next layout/page as
`children`; an ordinary caller can supply nested GSX in the same position:

```gsx
// Proposed ordinary composition using the same contract.
<Frame>
    <Article />
</Frame>
```

Proposed semantics:

- Children represents an owned output position/sequence of component handles,
  potentially pending, not copied HTML or a promise of a fully rendered page.
  Placing `{children}` attaches that output; it does not reinvoke its components
  or synchronously consume their entire streams.
- Discover/admit eligible child work as early as its actual inputs and required
  provider context permit. Inserting children must not introduce a parent-wide
  await barrier or defer all work until the HTML renderer reaches the slot.
  Scope/admission/backpressure limits still apply; renderer reveal policies
  control publication separately.
- Forwarding through wrappers is allowed. For the initial contract, a child
  output has one active attachment. Diagnose provable duplicate insertion and
  a route layout dropping its required content; guard dynamic ownership cases
  at runtime. This is not a decision to expose Par-style linear types generally.
  Repeated independent rendering should instantiate components separately;
  render factories/callbacks remain a distinct later B011 design question.
- Preserve typed inherited `from (...)` requirements through the composed
  layout/child chain. A lexical parameter does not itself decide provider
  resolution or runtime ownership; those rules still need specification.
- Ordinary single-slot composition is the first target. Multiple named slots,
  optional/default content and render callbacks are open follow-ups, not added
  keywords or implemented APIs. Root-shell declaration and retained-layout
  navigation lifetimes remain separate routing decisions.

The public name `Children`, layout entry spelling `Layout`, exact representation,
return-type inference and placement diagnostics remain proposals. Ordinary GSX route
entries remain `fn Page()`; the static Markdown profile now supports the illustrated
layout contract, while general runtime children parameters remain unsupported.
For comparison, [TanStack's Outlet](https://tanstack.com/router/latest/docs/guide/outlets)
places the next matched child route; the proposed explicit parameter serves that
purpose while also working for ordinary component composition.

## HTTP endpoints and page loading — B016/B017

High-level direction accepted December 10; exact endpoint declarations, module
spelling and general routing implementation remain open:

- Keep typed server functions as the ordinary UI-to-backend call model: direct
  native calls during SSR and generated RPC references in browser Wasm. General
  async page/component code should not require separate page-loader sidecars.
  Route preloading and navigation cancellation still need explicit semantics.
- Provide raw HTTP endpoints for public APIs, webhooks, auth callbacks, downloads
  and custom responses. These differ from compiler-owned server-function RPC:
  the application controls the public URL, verbs, status, headers and body.
  Follow Solid's descriptive route filenames and named HTTP handlers; an
  ordinary Goose route such as `routes/api/users.goose` is a candidate. Exact
  exports, request/response types and route/UI co-location remain to decide.
- Do not copy Svelte's page/page.server/layout loader file family merely for
  parity. Use compiler-checked shared/server/browser capability boundaries;
  decide any additional file convention only for a demonstrated distinct need.

Reference: [SolidStart API routes](https://v1.solidjs.com/solid-start/v2/building-your-application/api-routes)
uses named HTTP method exports and the normal filesystem URL mapping. SvelteKit
uses `+server.ts` for raw endpoints; `+page.ts` and `+page.server.ts` are page
loaders, not equivalent API-route files. Its routing convention has no standard
`+page.client.ts` counterpart.

Remaining discussion order: layout content slots and typed inherited inputs;
dynamic/optional/catch-all parameters and typed links/search schemas; request
context/auth and server-only boundaries; navigation/preload/cancellation and
layout retention; error/redirect/404 handling; then exact SSR/SSG configuration
and Markdown metadata. These refine existing backlog items rather than authorize
implementing all routing features now.

## Source inspection — B096

Toby wants visitors to see the actual sources that produced a page. For a
Markdown-backed route, Source must show the Markdown and the applicable GSX
layout/template chain, with links into referenced components and shared
functions/modules. For GSX routes, show the authored route plus its layout chain
and dependencies. Keep original filenames, exact escaped source text and useful
source/definition anchors; support keyboard navigation and back/history.

Generate provenance from the same resolved build inputs used to render/package
the route, not a second handwritten source list. Bind displayed sources to the
published build so a source page cannot silently describe a different version.
Generated HTML/Goose/Wasm representations may be optional labeled views; they
must not replace the authored Markdown and GSX. Resolve the current page's Source
link to its actual route, not always the landing page. Retain explicit public
source allowlists and publish only intended site source assets, not arbitrary
filesystem paths. This extends queued B096; Markdown/template inspection depends
on those route features landing.

## Reusable project libraries — B099

Ordinary Goose already has modules/packages, and this repository uses shared
Goose code. GSX now has a bounded project-local import slice in
[application-modules.md](application-modules.md): `import "./shared.gsx";`
walks transitive GSX sources, preserves source locations, rejects cycles and
fingerprints every imported source. Static `--include` remains supported for
the site build and profile-specific helpers.

Support a conventional library area for shared ordinary functions, types and
components used by pages/templates and other modules. Extend Goose's existing
module/package model rather than introduce a competing system or copy helpers
into each route. Specify resolution, visibility/namespaces, cycle/duplicate
diagnostics, cross-target type/function boundaries and original source tracing.
The first import spelling is deliberately relative and file-based; `src/lib`
remains a possible convention, not a reserved directory. Explicit exports,
target visibility and package/remote resolution remain open.

The i18n package is a concrete B099 integration probe. Its generated
`messages.goose` module works for ordinary Goose callers, but the default GSX
profile cannot currently call a generated Goose function from a rendered
expression or bind its returned text to a signal. See the bounded blocker and
alternatives in [i18n GSX integration](i18n-gsx-integration.md); this does not
select an import spelling or add a new compiler ABI.

Preserve server-only, browser-only and shared dependency boundaries. Diagnose
unavailable host capabilities early; native dependencies/secrets must stay out
of browser artifacts. Track transitive imports for B045 rebuild invalidation.

## SSR, SSG and mixed hosting — B100

Separate when HTML is rendered from whether it has browser interactivity:

| Route behavior | When HTML is produced | What answers the page request |
| --- | --- | --- |
| Request SSR | At request time, potentially using request-specific inputs | Selected native or Wasm server profile |
| SSG/prerender | During the build for enumerated URLs | Hosting platform/CDN/static file server |
| Hybrid application | Per-route selection | Explicit static assets plus dynamic route dispatch |

Either kind of HTML can carry page-specific browser Wasm and validated initial
state. A prerendered interactive counter need not invoke a server renderer.
A later live server-function call still needs its endpoint somewhere; static
HTML does not eliminate that backend dependency.

Specify canonical typed route/build configuration for opting routes into SSG
and enumerating parameters. Reuse the same GSX/Markdown rendering path at build
time. Emit complete HTML, applicable state, versioned assets and a deployment
manifest. Validate output paths/collisions, base URLs, redirects/404 behavior and
schema/asset agreement; do not publish partial failed builds.

B027 adapters must configure static routing so generated pages can bypass the
application executable/Worker handler where the host supports it. Define static
asset, SSR fallback and API/RPC precedence; avoid catch-alls swallowing assets or
obsolete static files shadowing intended SSR routes.

Request/session-specific content must not accidentally become public build-time
output. Define build-time data access and reject unavailable request context.
Pure-static deployments must reject unresolved live server requirements unless
a separate backend is explicitly configured. Static and dynamic routes can
coexist; incremental regeneration/cache revalidation is a separate future choice.

**Current status:** the documentation website still uses the native reactor.
The bounded external `filesystem-site` profile supports matched GSX/Markdown
layouts and offline HTML export, including page Wasm for interactive routes.
Per-route prerender selection is implemented under B313. B100 also captures an
optional public/ directory for fixed native serving and static export; see
[the bounded public-asset contract](public-assets.md). Dynamic enumeration and
cloud deployment adapters remain planned.

## References and open choices

Solid's [rendering-mode guide](https://docs.solidjs.com/guides/choose-a-rendering-mode/)
distinguishes SSR, prerendered files and remaining live server-function needs.
[SolidStart route prerendering](https://v1.solidjs.com/solid-start/v2/building-your-application/route-prerendering)
describes producing HTML during a build for direct hosting. These are behavioral
references, not adopted JavaScript APIs.

Open choices: template metadata/catalog contracts, collection selection/order,
shared-module imports, per-route rendering
configuration, route enumeration and the first host's static/dynamic manifest.
Keep the minimal-language and source-backed-documentation decisions throughout.

## Component-rich Markdown requirement

Toby requests an MDX-equivalent authoring option that embeds typed Gandr
components in Markdown content (B119). Current static templates and
`:::example` source-display directives do not supply general executable
component embedding. Reuse GSX/shared imports, layouts, frontmatter and rendering
contracts; decide the extension, syntax, ownership and original-source
diagnostics before implementation. Keep Source provenance and executable
example associations tied to the actual files. This is recorded design work,
not an implemented MDX runtime or adoption of JavaScript MDX packages.


December17 B311 implementation: canonical Learn/Reference/extension articles now
live under `docs/learn`, `docs/reference` and `docs/extensions`. Normal Markdown
contains the actual headings, source fences, output and repository-relative
links. Optional HTML comments select checked Code/Preview/Output views. Generic
`gsroutes --mount ROOT PREFIX LAYOUT` discovery keeps their existing site URLs;
`-` selects no layout for generated inline previews. Site source views retain the
actual Markdown and GSX layout provenance. See [documentation testing](documentation-testing.md)
and [the contributor authoring guide](../contributing/documentation.md) for exact syntax,
source ownership and verification limits. This does not implement MDX or SSG.


## Per-route prerender selection — B100/B313

The supported synchronous consumer filesystem-site profile now accepts repeated
`prerender=/url` entries from executable `build.goose`; see the actual
[configuration source](../../examples/routing/prerender/build.goose) and
[user guide](../learn/building/rendering.md#choose-static-routes). This is an
extension of the existing Goose selection output, not a new authoring JSON file
or route-language keyword. Final discovered URLs are checked for membership and
duplicates; `*` selects all. Unselected routes remain request rendered.

Builds generate a rendering policy and selected HTML through the existing native
renderer. Native requests use preloaded hash-checked HTML for selected routes.
Selected static pages may still carry browser state/Wasm. Successful publication
atomically replaces only generated output. Failed builds preserve the previous
prerender tree; an old tree is not silently accepted under a different policy or native renderer.
The native link key includes the policy and shared SHA-256 implementation.

`gandr export` emits the selected files and `hosting.json`, with format1, policy
identity, native-renderer SHA-256, each route's static/server mode, static file SHA-256 and a backend
fallback flag. With no explicit selection it preserves the previous whole-site
export behavior. The native host can serve the mixed application itself; a real
hosting adapter must apply the manifest to bypass native request handling for
static paths. Dynamic parameters, live RPC/request-only routes, public-directory
configuration, production host adapters and incremental regeneration remain open.
No automatic CDN integration is claimed.

Reuse review: both Goose library directories were consulted. Existing Gandr
Goose route discovery, document rendering, SHA-256 and atomic export are the
reusable implementation; no qualified community SSG policy module was found.
A generic HTTP/Markdown migration would not provide this compiler-specific route
contract and remains a separate post-launch review.
