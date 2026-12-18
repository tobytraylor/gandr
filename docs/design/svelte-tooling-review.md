# Svelte tooling and add-on review

Initial review: December 10, 2026. This is a focused review of the current
official Svelte CLI add-on catalog and its documented editor/AI/tooling model.
It is not a survey of every npm package, VS Code extension or community add-on.
The official catalog says that its add-ons are maintained by the Svelte team;
community add-ons are npm packages and are not reviewed by Svelte maintainers.
See the [Svelte CLI overview](https://svelte.dev/docs/cli/overview), [`sv add`](https://svelte.dev/docs/cli/sv-add), and the [community add-on guide](https://svelte.dev/docs/cli/community).

URL verification: the community guide is a live primary Svelte CLI page whose
navigation labels it “create your own” and links from the Add-ons section. The
Tailwind add-on is likewise a live primary page at
[`/docs/cli/tailwind`](https://svelte.dev/docs/cli/tailwind), while its
navigation label remains `tailwindcss`; this is why the inventory uses the
short `tailwind` URL. The review was checked against those pages on December
10, 2026.

The useful question for Gandr is which capabilities help an LLM reliably author,
check, format, test and deploy a full-stack app. The presence of an Svelte
integration is not a reason to copy its JavaScript, Vite or package-manager
architecture. Gandr keeps Goose-native compilation, ordinary CSS, the existing
Goose-written `gsxfmt`, and the small first-party API direction. Less, Sass,
SCSS and an automatic Tailwind authoring path remain excluded.

## Inventory of official add-ons

| Svelte add-on | What it sets up | Gandr status and discussion |
| --- | --- | --- |
| `ai-tools` | An AI plugin or individual MCP configuration, agent README/`AGENTS.md`, skills and optional sub-agents for supported clients. Options include VS Code, Cursor, Claude Code, OpenCode, Pi and others. [Official page](https://svelte.dev/docs/cli/ai-tools) | High relevance to the LLM goal. Gandr already has compiler guardrail assertions, `AGENTS.md`, executable docs and backlog B084 diagnostics. Discuss whether a Gandr-specific agent rules/diagnostics package, MCP adapter or generated repair context is worth its cost under B084/B106; do not copy Svelte prompts or require an MCP server. |
| `better-auth` | Better Auth with a SvelteKit/Drizzle setup, email/password defaults and optional demo password/GitHub pages. [Official page](https://svelte.dev/docs/cli/better-auth) | Gandr has no auth integration. B083 records security/auth requirements; B105/B016 cover future mutation/server semantics. Discuss a supported auth adapter and security contract before any docs or example. |
| `drizzle` | Drizzle ORM setup, environment file, optional Docker database and selectable PostgreSQL/MySQL/SQLite/client combinations. [Official page](https://svelte.dev/docs/cli/drizzle) | Gandr has no database adapter. B025 is the database milestone and B083 covers secrets/auth. Discuss Goose-native async drivers or a narrow adapter boundary; do not introduce a TypeScript ORM solely to mirror Svelte. |
| `enhanced-img` | Vite image plugin, transformed image tags and `sharp` build support for AVIF/WebP, responsive sizes and intrinsic dimensions. [Official page](https://svelte.dev/docs/cli/enhanced-img) | Gandr serves static assets but has no image transformation pipeline. Discuss this under B018/B082 as an optional build asset feature, with measurable output and host-specific dependencies. |
| `devtools` | Vite DevTools dock, Svelte inspection panels for components/reactivity/routing/performance, direct devtools endpoint and MCP diagnostics; configurable Vite/Rolldown/Vitest/OXC plugins. [Official page](https://svelte.dev/docs/cli/devtools) | Gandr has no browser devtools integration. B084/B027 cover diagnostics/observability. Discuss an inspectable signal/task/owner panel and source locations only after stable runtime identities exist; do not add a generic JavaScript devtools runtime. |
| `eslint` | ESLint packages, `eslint-plugin-svelte`, an `eslint.config.js`, VS Code recommendations and optional Prettier integration. [Official page](https://svelte.dev/docs/cli/eslint) | Gandr's compiler and `gsxfmt` are the canonical checks today; the VS Code extension is lexical plus formatting, not an LSP. B084 can decide whether a Goose/Gandr lint command and editor diagnostics share one rule catalog. Avoid an ESLint-compatible JavaScript layer unless a concrete interoperability need appears. |
| `experimental` | Configuration flags for Svelte/SvelteKit experiments: component `async`, remote functions and fork preloads. [Official page](https://svelte.dev/docs/cli/experimental) | These are Svelte implementation flags, not a reusable plugin contract. Gandr's async functions/server functions and owned tasks are separately specified in B004/B016; compare behavior during compatibility discussions, never publish these as Gandr features. |
| `mdsvex` | Markdown-as-Svelte-component transformation, `.svx`, first-party plugins for callouts/TOC/page data/anchors/figures/code/external links, a VS Code extension recommendation and a Prettier plugin. [Official page](https://svelte.dev/docs/cli/mdsvex) | Gandr already has a bounded Markdown-to-GSX template slice (B098), typed frontmatter and source-backed examples. Folder collections, richer directives and general component/async children remain open. Discuss which content features belong in B098/B104; preserve Markdown/GSX single-source checking rather than adopting MDX expression semantics. |
| `paraglide` | Inlang project settings, compiler-based tree-shakable i18n message functions, Vite plugin, SvelteKit hooks, language attributes and optional demo. [Official page](https://svelte.dev/docs/cli/paraglide) | Gandr has no i18n feature. Add to a future batteries-included review (B093/B104) only if internationalization is a preview requirement; define native/Wasm message loading and route metadata first. |
| `playwright` | Package scripts/config, ignore rules, an end-to-end example and optional demo page. [Official page](https://svelte.dev/docs/cli/playwright) | Gandr already uses Playwright for browser correctness checks and keeps fixed ports. B082/B086 can turn this into a supported project test command and starter convention; no Svelte-specific runner is needed. |
| `prettier` | Prettier scripts, `.prettierignore`, `.prettierrc` and ESLint updates when ESLint is present. [Official page](https://svelte.dev/docs/cli/prettier) | Gandr has a Goose-written structural `gsxfmt` with source-preservation tests and a VS Code Format Document adapter (B059). Discuss whether a stable Prettier-compatible bridge helps mixed Markdown/CSS/JSON projects, but keep GSX formatting in Goose and avoid a second formatter that creates competing output. |
| `storybook` | `storybook init` for SvelteKit or Svelte/Vite, default config, SvelteKit module mocks and link handling. [Official page](https://svelte.dev/docs/cli/storybook) | Gandr has no component workshop. B087's source-backed examples and B093's batteries-included direction are the current foundation. Discuss a Gandr-native component/example harness after component ownership and async boundaries stabilize; do not claim Storybook compatibility. |
| `sveltekit-adapter` | Official Node, static, Vercel, Cloudflare, Netlify and auto adapters, configured in `svelte.config.js`; Cloudflare Workers/Pages target selection. [Official page](https://svelte.dev/docs/cli/sveltekit-adapter) | Gandr's B027 explicitly targets native, server-side Wasm and Cloudflare Workers, but adapters are not implemented. Discuss host capability manifests and a Goose-native deployment command; do not copy `svelte.config.js` or promise Vercel/Netlify. |
| `tailwindcss` | Tailwind Vite plugin, CSS/layout setup and optional typography/forms plugins, with Prettier integration. [Official page](https://svelte.dev/docs/cli/tailwind) | Gandr selected ordinary CSS, semantic classes, cascade and CSS tokens for concise agent authoring. Tailwind remains unselected; this review does not reopen that decision. |
| `vitest` | Vite-native unit/component test packages and scripts, client/server-aware Vite config and demo tests. [Official page](https://svelte.dev/docs/cli/vitest) | Gandr has Goose/native/Wasm conformance, browser checks and executable documentation. B082/B084 can discuss a single user-facing test command and whether a JS test runner belongs at the boundary; no Vitest dependency is selected. |

## Editor, formatter and language-service lessons

Svelte's official add-ons compose a formatter, linter, VS Code recommendations,
AI rules/MCP, component devtools and test runners. Its `mdsvex` add-on is a
particularly relevant example because one content integration also recommends
an editor extension and installs a Prettier plugin.

Gandr already has a narrower, native-first foundation:

- `editors/vscode` provides GSX/Goose/Markdown-fence TextMate grammars and a
  thin executable GSX formatter adapter. It is not a language server and does
  not claim semantic completion or full type diagnostics.
- `scripts/gsxfmt` is the Goose-written formatter. Its tests protect comments,
  literal bytes, Unicode positions, cancellation, stale edits and output
  stability.
- The compiler already provides source locations and profile-specific
  rejection diagnostics. B084 is the place to decide stable diagnostic codes,
  repair guidance, JSON/structured output, lint rules and eventual editor
  integration.
- The project has executable documentation, native/Wasm parity, Chromium and
  Firefox checks, and a source-backed example explorer. Treating those
  compiler-backed checks as the primary agent feedback loop is a deliberate,
  unmeasured design preference—not a claim that they improve LLM productivity
  more than JavaScript plugins. The workflow still needs a packaged developer
  CLI under B082.

The relevant Svelte editor/tooling sources are separate from the add-on list:

- [Svelte language-tools](https://github.com/sveltejs/language-tools) is the
  official repository for the Language Server Protocol implementation and the
  extensions that use it. Its packages include `svelte-check`, the language
  server and the official VS Code extension.
- [Svelte for VS Code](https://marketplace.visualstudio.com/items?itemName=svelte.svelte-vscode)
  is the official marketplace extension. It provides diagnostics, completion,
  navigation and formatting through the Svelte language server; formatting is
  supplied by the bundled Prettier integration.
- [`prettier-plugin-svelte`](https://github.com/sveltejs/prettier-plugin-svelte)
  is the official Svelte organization repository for the standalone Prettier
  plugin. It is also bundled by the VS Code extension. These are useful
  references for capability coverage, not a recommendation to add a Node LSP
  or Prettier dependency to Gandr.

The open question is whether Gandr needs one unified `gandr check`/`gandr fmt`
toolchain with editor adapters, or whether separate compiler, formatter and
test commands remain clearer. A second formatter or a JavaScript LSP should be
added only if it solves a concrete supported-language gap and has a source of
truth shared with the Goose compiler.

## Community add-ons and publishing model

Svelte documents a community add-on convention (`sv-add` packages) and a
template for creating, testing, bundling and publishing an add-on. It warns that
community packages are not reviewed for malicious code. Gandr should not copy
an unrestricted package execution model into the compiler or build by default.

For Gandr, a future add-on contract should specify whether an integration may
write source/configuration, invoke a compiler, register a host capability,
extend deployment output or only contribute documentation. Each integration
needs version compatibility, reproducibility, source allowlists, diagnostics,
test evidence and an explicit native/browser/server capability boundary. B082,
B085 and B106 should decide whether a Gandr add-on registry is needed at all.

## Prioritized discussion order

1. B084/B106: one diagnostic/check contract and LLM repair guidance, including
   how VS Code consumes it.
2. B059/B107: package the existing VSIX, grammar and `gsxfmt` instructions for
   download; then decide Marketplace/Open VSX publication and signing.
3. B082: one developer CLI that runs build, format, docs, native/Wasm checks and
   browser tests with the reserved port policy.
4. B098/B104: Markdown/content tooling only where Gandr's existing typed GSX
   template model can support it without speculative MDX semantics.
5. B027/B093: deployment adapters, database/auth integrations, i18n and image
   processing only after the preview's core application contracts are stable.
6. B087/B093: a component workshop or devtools integration after dynamic
   ownership, async boundaries and source mapping have real contracts.

This ordering deliberately favors compiler-backed feedback and one canonical
workflow. It does not make a feature decision for the user, and it does not
authorize installing any Svelte add-on in the Gandr repository.


## Internationalization API discussion — December 14

Toby asks which well-liked JavaScript i18n API should guide Gandr, rather than
inventing a new authoring model. No universal satisfaction ranking was
established. Recommended reference, not accepted implementation: Paraglide's
compiled typed message functions, with Lingui's extraction/catalog workflow as
an alternative authoring reference. i18next supplies mature key/namespace lookup
and also supports generated types/selectors; do not describe it as inherently
untyped. next-intl/FormatJS are useful references for ICU message grammar and
locale formatting, without adopting React or Node runtime dependencies.

For a minimal Gandr direction, evaluate compiling one canonical message catalog
into ordinary Goose functions with typed parameters, compile-time unknown-key/
argument diagnostics, defined missing-translation policy, locale-aware plural
selection and number/date formatting. Server locale must be request-owned; client
locale changes should participate in reactive updates. Server/browser catalogs
and locale/time-zone choices must agree for resumption. Keep whole-message
translation and translator-controlled grammar; do not assemble sentences by
concatenating translated fragments or encode English-only plural rules.
Catalog format/ICU version, rich component slots, explicit locale/context API,
translation extraction versus catalog-first authoring, locale-data backend and
loading/splitting remain open. Ordinary function calls are the initial suggested
API; no new keyword, tagged-template syntax or implementation is selected.

Primary sources checked:
- [Paraglide](https://paraglidejs.com/en): generated typed functions and unused-message elimination.
- [Lingui](https://lingui.dev/introduction): macros, extraction and compiled catalogs.
- [i18next typed keys](https://www.i18next.com/overview/typescript).
- [FormatJS ICU syntax](https://formatjs.github.io/docs/core-concepts/icu-syntax/).
- [Unicode CLDR plural rules](https://www.unicode.org/cldr/charts/49/supplemental/language_plural_rules.html).


Decision follow-up, December 14: Toby selects the Paraglide-style typed-function
approach and authorizes the beginnings of packages/i18n (B163). The independent
Goose compiler now emits explicit-locale functions for simple interpolation,
with native/Wasm checks and a source-backed terminal example. Earlier research
proposals above remain historical; the working contract and limits are in
[the package guide](../../extensions/i18n/README.md). Plurals/formatting, framework
locale integration and catalog/delivery workflow remain B164–B166, not implemented
by accepting this API direction.
