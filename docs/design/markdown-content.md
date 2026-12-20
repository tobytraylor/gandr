# Static Markdown pages and GSX templates

Implemented first slice December 10, 2026. The Goose compiler now lowers a
bounded Markdown format and static templates into its existing GSX AST and
native renderer. Python orchestrates the build. This is not general async/reactive
children, a complete YAML/CommonMark implementation, content catalogs or SSG.

## Authored inputs

The site now uses:

```text
website/routes/
  docs/index.gsx                 Existing GSX introduction, /docs
  (content)/                    Pathless group, isolates the static content branch
    docs.gsx                    Layout for docs/ below
    docs/
      routing.md                /docs/routing
      leptos.md                 /docs/leptos
```

A matching file/directory pair declares a static layout. Nested pairs compose
outer-to-inner. Parenthesized page stems are named indexes: `(overview).md` or
`(home).gsx` contributes no last URL segment. Existing `index` spelling works.
Duplicate leaf URLs fail, including multiple named indexes or an index plus a
named index; the enclosing layout branch is not a competing page.

A static layout declares exactly one metadata struct and one function:

```gsx
struct PageMeta { title: string, description: string }
fn Layout(children: Children, page: PageMeta) {
    return (
        <main>
            <Title>{page.title}</Title>
            <Meta name="description" content={page.description} />
            <h1>{page.title}</h1>
            {children}
        </main>
    );
}
```

The compiler currently requires that parameter order/naming, required string/bool/i64
fields, no local declarations and exactly one `{children}` insertion per layout.
String metadata is substituted as escaped literals; booleans/integers become typed AST constants; the slot is an AST subtree,
not unescaped HTML. Both parameters are erased at build time. Shared ordinary
components referenced by the template still use the existing include mechanism.
A layout may require a subset of frontmatter fields; the chain collectively
validates all supplied fields. Missing/duplicate/unknown fields and values with a mismatched declared type
fail. Optional/default metadata, complex records and general dynamic slots
remain future work. B200 adds one-parameter ordinary GSX wrappers to these layout chains; they may
have reactive state. Metadata-only templates still reject GSX leaves that cannot
supply frontmatter. See [matched GSX layouts](route-layouts.md).

Frontmatter starts at the first line with `---` and ends with another `---`.
It accepts flat `name: value` lines with plain or JSON-style double-quoted strings, bare true/false booleans and decimal i64 integers.
It deliberately does not claim general YAML parsing. Quote numeric/boolean-looking
strings. Metadata is build-time data, separately from the rendered Markdown body.
An absent block is currently rejected. Required-field errors name the Markdown
source and declaring template; parser errors identify the template source.

## Content and examples

Supported blocks are paragraphs, headings (levels one through six, with generated
ASCII anchors), unordered lists and triple-backtick fences. Inline text supports
code, strong/emphasis and simple links. Raw HTML is displayed as text. Link safety
is checked by the ordinary GSX compiler. This bounded parser does not implement
all CommonMark constructs, rich link destinations, tables, embedded expressions
or user-authored raw HTML. Duplicate generated heading slugs are rejected.
List items currently occupy one source line; indented continuation lines are
not folded into that item. Website comparison prose should use single-line
list items rather than unsupported pipe tables.

`:::example ComponentName` includes an already supplied code-display component
inside a preformatted block, or an explicitly source-backed generated Player.
Players use a div root with data-example-player naming an included code component;
other roots are rejected. This is a bounded interactive embed, not general MDX.
The site uses Players for complete runnable catalog examples with existing live
previews. Fragments, design-only code and native-only output remain plain blocks.
On this site those names reference generated, verified source-backed snippets:
`RoutePage.gsx` and `RouteHead.gsx` are compiled during the documentation build and
supply their exact displayed source. A code fence itself is content, not automatic
execution. B001 continues to govern selected executable documentation inputs.

The site's `/examples/markdown` entry shows the actual Markdown and a native-page
preview. The primary intro, interactive examples and benchmark/roadmap sections
remain GSX where their structured or interactive content benefits from it.

## Builds and source inspection

```sh
python3 scripts/build-site.py
python3 website/build.py
scripts/goose build --debug -o build/reactor website/host/reactor.goose
make run
```

The router supplies repeated `--layout` options to `gsxc` for `.md` inputs.
Page cache keys cover the Markdown and every ancestor layout, compiler, shared
includes and verified snippet data. Editing a nested template invalidates only
its dependent subtree. The site build checks authored inputs for concurrent edits
before and after emitting dispatch; changed inputs fail the build. Removed routes
remain unreachable even when older artifact files exist.

Generated route dispatch embeds exact authored route/template source snapshots.
The navigation's Source link resolves to `/source/page` plus the current route URL
and shows Markdown first, then its outer-to-inner layout inputs, with a link to
shared components. Routing exposes only discovered sources, not arbitrary file
paths. Clickable component definitions/transitive semantic source navigation are
still B096 work. Static Markdown output has no page Wasm/state activation; this
still renders through the native server and does not export SSG HTML.

Limits: 1 MiB Markdown input, 32 layout levels, inline depth 32, plus existing
route/AST/rendering bounds. The supplied root `website/public/logo.png` is served unchanged as
`image/png` on `/logo.png`, under the 1 MiB asset limit, and used by GSX navigation,
hero and favicon. On the landing page a larger logo crosses the navbar region;
the sticky bar reveals the compact mark after scrolling. The generic site-chrome
host publishes scroll position as a CSS custom property; CSS controls placement
and opacity. It is a starter asset, not a finalized identity or an image API.

## Verification

`python3 scripts/check-content.py` checks real native rendering, metadata errors,
escaping/highlighting, slot validation, nested discovery, selective rebuilds,
unsupported mixed layouts, collisions and compiled source snapshots.
`python3 scripts/check-content-sanitizers.py` runs compiler cases with ASan/UBSan
(LeakSanitizer disabled for the environment). The normal prototype suite includes
the content tests and browser website/explorer checks. See
[content checks](../../results/content-checks.json),
[sanitizer checks](../../results/content-sanitizer-checks.json) and
[site checks](../../results/site-checks.json).
