# GSX formatting

B059 adds the Goose-written `scripts/gsxfmt` CLI and GSX **Format Document** support in the private VS Code extension (introduced in 0.0.2; current package 0.0.7). The layout engine is [formatter.goose](../../packages/formatting/formatter.goose); [format.goose](../../tools/format.goose) handles command-line input/files. The shell launcher builds the native tool only when its source dependencies change. No user GSX is executed while formatting.

```sh
scripts/gsxfmt examples/formatting/Readable.gsx
scripts/gsxfmt --print-width 60 examples/formatting/Readable.gsx
scripts/gsxfmt --check examples/formatting/Readable.gsx
scripts/gsxfmt - < examples/formatting/Readable.gsx
```

Named `.gsx` files are formatted in place using the Goose atomic-write helper. Unchanged files are not rewritten. `--check` leaves source files unchanged and lists files requiring formatting. No arguments or `-` reads stdin and writes the result to stdout; `--stdin-filepath PATH` supplies a diagnostic name for unsaved editor content. `--indent-width 1..8` defaults to four spaces; `--tabs` selects tabs. Exit codes are 0 for success/already formatted, 1 for a check difference and 2 for invalid structure, bounds, options or I/O failures. The launcher may build its cached executable even in check mode; build messages go to stderr.

The [source-backed formatting example](../../website/routes/docs/examples/formatting.gsx) at `/examples/formatting` shows the actual [Readable.gsx](../../examples/formatting/Readable.gsx). This is a tooling example, with no browser formatter or embedded preview. The compiler-equivalence checks compile that same source.

## Layout and preservation

A short returned element and its semicolon fit on one line, as in
`return <p>{result}</p>;`. Longer markup and intervening comments keep
their structural layout.

The approach follows upstream Goose's token-preserving formatter, implemented here in Goose with GSX-specific structure. It uses four-space indentation by default, conservative token spacing, aligned nesting, element-only child lines and long/multiline attribute lists. Most authored code line breaks remain. Short elements fit beside `return` and their semicolon. A returned fragment opens beside `return`, keeps its children indented, and closes with `</>;`. Multiline mixed-content closing tags align with the opening tag when that preserves compiler-normalized text. A multiline child moves to its own line at an existing mixed-text whitespace boundary. Tight inline text stays adjacent to the tag. The formatter does not add significant spaces between adjacent words/elements or reflow prose. Quoted attributes, string escapes, raw multiline strings and comment contents remain data. Line endings outside literal contents follow the input's LF/CRLF style.

A single attribute stays on the opening-tag line, even when child prose exceeds
the preferred width or the attribute was previously on its own line. A structured
attribute value can still contain indented code or markup. Child width no longer
forces an otherwise short opening tag into multiple lines. Existing multiline
text is indented one level inside its parent, and closing-tag alignment considers
line breaks in the opening tag as well as its children. Significant trailing
inline text remains attached when moving the closing tag would add a text space.

December 19 reuse review: consulted Awesome Goose and Goose Index for formatting
alternatives. Adapt the existing Goose-written GSX formatter and its shared
community UTF-8 dependency; native Goose formatting remains upstream. No new
dependency or parser is needed for these layout rules.

The follow-up passes 33 checks normally and under ASan/UBSan, including
idempotence across 333 authored GSX files and seven compiler-output equivalence
profiles. Dependency hashes are checked against the actual before/after source
bytes before comparing manifests. Editor highlighting, formatting-adapter and
LSP-client checks also pass. Current evidence is under `build/formatter-review`;
immutable historical results are unchanged.

`--print-width 40..240` sets a preferred line width (default 80). Layout counts indentation, tabs at the chosen indentation width and Unicode codepoints. Long opening tags/attributes, argument lists, statement blocks and binary continuations wrap at token-safe breaks; mixed-content child tags may wrap at existing whitespace boundaries. This is a target rather than a hard cap: literals, comments, prose and indivisible tokens remain intact even when longer. Source tabs always show the real formatted file, rather than a separately wrapped code copy. In VS Code, `gsx.format.printWidth` supplies the same setting.

Before returning or writing a result, the tool reparses its layout and compares a structural signature: the same tokens, comments, literal bytes, tag/attribute structure and template text normalized by the compiler's existing text rule. Whitespace-only template nodes are ignored exactly as the compiler ignores them. If canonical code spacing changes tokenization, it retries with conservative spacing. It also checks that formatting its output produces the same output. Failure leaves the file/editor unchanged.

This is a structural formatter, not a language server or a substitute for `gsxc`. It rejects unclosed/mismatched delimiters, tags, comments and strings and invalid UTF-8; it does not validate every statement, name, type or feature/profile restriction. Recognizing formatting structure does not make design-only syntax executable. Declaration-column alignment, complete native Goose parser roles, selection/range formatting and Markdown-fence formatting are not supplied. Use upstream `scripts/goose format` for `.goose` files; this extension registers a formatter only for GSX.

Formatting changes source bytes and thus source-derived schema fingerprints/cache keys. Builds may regenerate affected artifacts even when application behavior is equivalent. The tests compare actual compiler outputs before and after formatting, allowing only those fingerprints and the corresponding RPC endpoint schema to differ.

Bounds are 8 MiB input, 32 MiB output, one million structural items and nesting depth 256. These prevent unbounded formatter growth and do not extend the language/compiler's own limits.

Anonymous fragment tags (`<>...</>`) participate in the same structural formatting and preservation checks, including direct `return <>...</>;`.

## VS Code

Install the tested private VSIX as described in [the extension README](../../editors/vscode/README.md). In a trusted repository workspace, the provider discovers `scripts/gsxfmt` between the document and workspace root. For another project or an installed formatter, set `gsx.formatter.path` to its executable/script path. Choose **Gandr (GSX)** as the document language and use **Format Document**. Native Goose highlighting still works without a language server; its own formatting provider is not replaced.

The adapter passes unsaved text through stdin, respects tab size/space settings and returns one whole-document edit for normal undo. Paths are separate process arguments, never shell commands. Untrusted workspaces do not execute the formatter. Cancellation/timeout stop its process group on supported Unix hosts; failed output, invalid encoding, stale document versions and cancelled requests produce no edit. Limits, diagnostics and configured-executable failures are reported without modifying the document. The extension does not invoke a formatter simply because a file is opened.

The formatter is not bundled into the VSIX: the repository launcher uses the pinned Goose toolchain. The tested local setup is Linux with the existing VS Code Remote extension host. This does not establish a packaged cross-platform distribution.

## Verification

```sh
python3 scripts/check-formatter.py
python3 scripts/check-formatter-sanitizers.py
npm test --prefix editors/vscode
python3 scripts/package-vscode.py
node tests/formatter_site.mjs # against the running website after publication
```

The normal prototype regression workflow also runs the formatter checks (`npm test -- --formatter-only` selects them). [Formatter evidence](../../results/formatter-checks.json) covers layout, text/literal/comment preservation, rejection, file/check modes, corpus idempotence and actual compiler-output equivalence for scalar components, keyed records, async functions and shared/server record/string sources. [Native ASan/UBSan evidence](../../results/formatter-sanitizer-checks.json) runs the same suite with LeakSanitizer disabled in this environment.

[Editor evidence](../../results/editor-formatting-checks.json) uses the actual formatter process and a mock VS Code provider API to verify edits, Unicode offsets, arguments, diagnostics, trust, cancellation, timeout and stale-result rejection. This is not an extension-host UI test. Real TextMate/Oniguruma checks remain in the separate highlighting report. The private VSIX manifest/code payload is checked before installation.

Completed evidence: 22 formatter checks over 49 authored GSX sources, the same 22 under native ASan/UBSan, 14 editor-adapter checks, 13 TextMate checks and 48 HTTP/Chromium/Firefox site checks pass. Extension 0.0.7 is installed and its on-disk payload matches the tested VSIX. [Milestone summary](../../results/formatter-regression.json).

## Private editor downloads — December 11

The website development guide and Editor reference link the installable VSIX,
raw grammars and language configuration under `/downloads/vscode/`. The generated download
manifest records the version, exact byte sizes and SHA-256 hashes. Packaging
validates source bytes and archive structure, uses reproducible ZIP metadata,
and specializes the authored Goose serving template; the native server verifies
the selected bytes at startup and serves only explicit asset URLs.

This is private website distribution, not Marketplace/Open VSX publishing,
signing, a language server or a bundled formatter/toolchain. External projects
must point `gsx.formatter.path` at a trusted installed `scripts/gsxfmt` launcher.
Run `python3 scripts/package-vscode.py`, `python3 tests/vscode_downloads.py` and
`npm test --prefix editors/vscode`; website and relocated-distribution tests
also verify exact HTTP asset bytes.

## Closing tags and line width — December 11 follow-up

The landing Counter now aligns its multiline closing span with its opening span.
The Goose formatter and CLI provide the 80-column preferred width described above;
private VSIX 0.0.7 exposes the same setting. Forty example/snippet inputs were
checked and 19 canonical files formatted, including the complete ToDo sample.
No display-only source copies were introduced.

Twenty-eight formatter checks pass natively and under ASan/UBSan across 90
authored GSX files, including six compiler-profile equivalence cases. Seventeen
editor-adapter checks and 13 real TextMate checks pass. Selected starter/store/
keyed/bool/refresh verification records are refreshed against the formatted files.
The [selected evidence packet](../../results/batches/formatter-width-20261212T034735Z/manifest.json) records focused
publication results and retained attempts. Full suite and broad integration
sweeps remain deferred; LeakSanitizer is disabled, with no leak-free claim.


## Initial source snapshot formatting exclusions

The December18 final source check covers272authored Goose files and373GSXfiles.
Vendored third-party/browser inputs, generated outputs, immutable results and
historical examples under `examples/legacy` retain their original bytes.
Four raw native fixture templates require test-driver substitution before they
are valid standalone Goose input, so upstream formatting excludes them:

- `tests/fixtures/boundaries/edges.goose`
- `tests/fixtures/server-boundaries/dashboard.goose`
- `tests/fixtures/server-boundaries/loading.goose`
- `tests/fixtures/text/conformance.goose`

Their normal focused test drivers replace the placeholders before compilation.
These exclusions preserve test inputs; they are not failed application sources.
