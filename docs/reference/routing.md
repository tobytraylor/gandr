---
title: "Route files / Gandr"
description: "Filesystem routing conventions, layout matching and router-state status."
eyebrow: "TOOLING REFERENCE"
---

# Route files

Routes are relative to the application root. The configured route directory is routes/.

## Configuration entry points

Executable `build.goose` selects the filesystem-site profile and its `routes`
and `shared` inputs. Code-defined route arrays are not a public API yet (B351).
A prerender selection chooses an existing discovered URL; it does not register
one. Read [code and filesystem configuration](../learn/routing/configuration.md).

## Leaf pages

- `routes/about.gsx` serves `/about`; it declares `fn Page()`.
- `routes/docs/start.gsx` serves `/docs/start`.
- `routes/index.gsx` serves `/`.
- `routes/blog/index.gsx` or `routes/blog/(blog).gsx` serves `/blog`. Choose one.
- Markdown pages use the same path rules and require a matching static GSX layout.

Consumer projects select routes/shared inputs through `build.goose`; the website retains contributor-only `app.json` orchestration. Source views use application-relative names; `website/` is this repository's application folder, not a URL or required project prefix.

## Parenthesized names

A file `(name).gsx` or `(name).md` is a named index of its containing directory. A directory `(name)/` is a pathless organizational group. Names do not appear in the URL in either case. Duplicate resolved URLs fail the build, including collisions through different groups or index forms.

## Sibling layouts

`docs.gsx` beside `docs/` is a layout branch, not a leaf page. Ordinary layouts define `fn Layout(children: Children)` and may have their own signals and handlers. Matching ancestors compose outer to inner, and each required slot attaches once. A named index child supplies landing content. See [route layouts](../learn/building/layouts.md).

Typed Markdown templates additionally declare required string frontmatter through `page`. A normal GSX wrapper can surround such a template; a metadata-only template rejects a GSX leaf. Each leaf gets its own compiled layout state. Persistent layouts across navigation and async route configuration are unsupported.

## Matching and validation

The native router ignores query strings for pathname matching, accepts a single trailing slash and decodes supported unreserved ASCII escapes. Duplicate slashes, dot segments, malformed escapes and encoded separators reject. Dynamic parameters, optional/catch-all routes and Svelte-style special filenames are unsupported.

Interactive pages have matching page-specific Wasm/state. Noninteractive pages deliver HTML/CSS without a page Wasm module. Goose `build.goose` can select prerender URLs; other routes remain server rendered. [`gandr export`](compiler.md#build-and-check) emits selected synchronous GSX/Markdown routes and layout chains plus `hosting.json` for mixed hosting, or the whole supported site when there is no explicit selection. See [rendering modes](../learn/building/rendering.md#choose-static-routes). Hash-verified incremental builds reuse unchanged outputs; development watch builds publish successful route changes while retaining the last good served generation after failures. Production native builds produce a new executable.

## Active route and search state

The Docs site provides active-link presentation, outline tracking and compatible partial document navigation. These are website presentation capabilities. The [typed query codec](../learn/building/url-query.md) is shared by native and Wasm code; automatic query-bound signals and general reactive router bindings remain unsupported.

Read the [filesystem routing guide](../learn/routing/navigation.md#pathnames-and-query-values) for the supported behavior.

## Query codec and synchronization

The shared `packages/routing/query` codec accepts query text, optionally prefixed
by `?`, not a full URL. Its typed reads return Missing/Valid/Invalid/Duplicate;
setters replace occurrences of a key and retain unrelated pairs. `set_text` with
an empty string stores an empty value; the wrapper has no public delete helper.
Serialization adds neither a `?`, a pathname nor a fragment. Callers must check
parse validity and setter success.

Structural parsing permits at most 1024 nonempty pairs and 65,536 query bytes.
Typed text reads additionally require valid UTF-8 within 256 bytes; structural
parse validity alone does not validate text. Serialization has its own
65,536-byte encoded limit and returns empty bytes on overflow. Failed setters
leave the existing ordered pairs unchanged. See the [typed query guide](../learn/building/url-query.md)
for the distinction between raw bytes and typed text.

The codec does not read browser location, navigate, update history or bind GSX
signals. There is no public application push/replace, scroll/state, leave-guard,
reactive path-parameter or router cache API. See the
[query synchronization guide](../learn/building/url-query.md#synchronize-application-state-and-the-url).

## Documentation-host asset preloading

The documentation host warms allowlisted destination Wasm on hover or keyboard
focus after its configured intent delay. Compatible Docs navigation can join or
reuse that fetch. The preload does not request destination HTML, execute a
component or fetch application data. This is not a public application-router API.

## Related entries

Read [Markdown templates](markdown.md), [project structure](../learn/project-structure.md) and [the release roadmap](../design/release-plan.md).
