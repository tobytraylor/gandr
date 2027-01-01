# Goose/GSX code highlighting

[syntax.goose](syntax.goose) is a reusable Goose lexer that emits escaped HTML with `syntax-*` token spans. It highlights keywords (including `signal`, `effect` and `from`), types, functions, numbers, strings, comments, GSX tags/components and attributes. GSX child text stays text; expressions inside braces use code highlighting. It is presentation, not syntax validation or a claim that a highlighted feature is implemented.

In GSX, mark a **literal string** example with a language class:

```gsx
<pre><code class="language-gsx">{"signal count = 0;"}</code></pre>
```

The compiler bakes the highlighted HTML into native rendering. No highlighting code is included in the browser Wasm. Runtime expressions retain ordinary escaped text bindings; they are not re-highlighted. The landing page switches between two static highlighted examples using normal signal-driven visibility.

The landing comparison uses `language-tsx` and `language-rust` for the SolidJS
and Leptos fragments. These styles distinguish declaration keywords, calls and
literals in the displayed examples. Neither language is compiled by Gandr.

Native Goose callers use `syntax::code(out, source, syntax::GSX)` (or `GOOSE` / `MARKDOWN`). Root Goose programs must declare `import syntax from "../packages/highlight";` (as in `tools/highlight.goose`) using the appropriate relative path. Reuse the `syntax-*` CSS rules in [site.css](../../website/site.css).

Markdown mode preserves the raw Markdown source, colors headings/fence markers and highlights fenced `goose`, `gsx`, `g+` or `gandr` bodies. It recognizes backtick/tilde fences and keeps unknown languages escaped and uncolored. This is not a Markdown document renderer. Unknown language classes and ordinary code blocks are also left alone.

A standalone HTML-fragment CLI is available:

```bash
scripts/goose build --debug -o build/highlight tools/highlight.goose
build/highlight gsx website/components.gsx
build/highlight markdown README.md
```

The lexer uses bounded nesting and conservative tag-start heuristics; it is not a complete Goose/GSX parser or editor grammar. [11 lexer checks](../../docs/design/evidence-retention.md) exercise exact source preservation, escaping, token precedence, nested GSX, compact comparisons, fences and malformed input. [Site checks](../../docs/design/evidence-retention.md) verify no-JavaScript colors, native/Wasm activation, example switching and exact source-view text in Chromium and Firefox.
