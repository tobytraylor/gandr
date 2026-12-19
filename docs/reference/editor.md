---
title: "Editor and language server / Gandr"
description: "Use compiler-owned GSX diagnostics and formatting from VS Code or another LSP client."
eyebrow: "TOOLING REFERENCE"
---

# Editor and language server

The native GSX compiler has a stdio language-server mode. The VS Code extension
is a thin client: it forwards edited text and displays the compiler's diagnostics.
It also provides TextMate highlighting and the existing Goose-written formatter.

## Start the server

An installed tool bundle exposes:

```sh
gandr lsp
```

For a contributor checkout, use `scripts/gandr lsp`, or invoke the compiler
endpoint directly. Explicit shared definitions and an entry name can be supplied
to the direct endpoint:

```sh
scripts/gsxc --lsp --include components.gsx --root Page
```

The endpoint uses normal LSP Content-Length framing on standard input/output.
Compiler/bootstrap messages stay on standard error. It is not an HTTP service.
The installed native endpoint needs no separately installed Node or Python.

## VS Code

For a local checkout, build and install the private VSIX:

```sh
python3 scripts/package-vscode.py
code --install-extension build/gandr-gsx-0.0.9.vsix
```

The same versioned package is available from the running Gandr site at
[`/downloads/vscode/gandr-gsx.vsix`](/downloads/vscode/gandr-gsx.vsix). The
download manifest at [`/downloads/vscode/manifest.json`](/downloads/vscode/manifest.json)
contains the package version, byte count and SHA-256 checksums for the VSIX and
the portable Goose/GSX/Markdown grammar files. Download the manifest with the
package and verify the recorded hash before installing it:

```sh
curl -fsSLO https://your-gandr-host.example/downloads/vscode/gandr-gsx.vsix
curl -fsSLO https://your-gandr-host.example/downloads/vscode/manifest.json
sha256sum gandr-gsx.vsix
```

The public download is a private, unsigned VSIX rather than a Marketplace or
Open VSX publication. It contains the extension client and grammars, but not
the native compiler or `gsxfmt`; install the Gandr tool bundle or point
`gsx.formatter.path` at a trusted formatter executable.

The [extension guide](../../editors/vscode/README.md) covers installation and
formatter settings. Reload the VS Code window after changing server configuration. In a trusted
workspace it looks for `scripts/gsxc`, then falls back to installed [`gandr lsp`](compiler.md#compiler-owned-gsx-language-server).
For an explicit native compiler path:

```json
{
  "gsx.languageServer.path": "/path/to/gandr/bin/gsxc",
  "gsx.languageServer.enable": true
}
```

The client sends complete GSX document text with its version. The server reads
unsaved buffers instead of overwriting files; an edited imported component also
rechecks open consuming roots. Results for an older editor version are ignored.
Closing a document clears its diagnostics and restores disk content for imports.
The **Gandr language server** output channel contains launch/protocol errors.

## A diagnostic and its repair

The first file intentionally names an undeclared component. The second uses a
supported intrinsic button and ordinary signal reads/writes. The documentation
build checks the intended rejection and compiles the correction; the LSP proof
sends these same files as unsaved document text.

<!-- gandr:example {"ref":"ExampleLanguageServerPlayer"} -->

**`Invalid.gsx`**

```gsx
fn App() {
    return <>
        <p>🦢</p>
        <Missing />
    </>;
}
```

**`Correct.gsx`**

```gsx
fn App() {
    signal count = 0;
    return
    <button onClick={() => count++}>{count}</button>
    ;
}
```
<!-- /gandr:example -->

This is a source viewer, not a browser-hosted editor. Try the native language
server through an installed editor to see the diagnostics while typing.

## Current analysis profile

The server uses the same GSX parser, import resolver and lowerer as compilation.
It checks a synchronous zero-prop entry named `Page`, `App` or an explicit root.
A component requiring props is parsed alone and semantically checked through an
open consuming root. Diagnostic positions use LSP UTF-16 coordinates, including
characters outside the basic multilingual plane. A compiler error without a
trustworthy position is anchored at the document start; an imported error names
its originating file rather than claiming that its position belongs to the root.

The first Linux native profile supports 16 open documents, 256 KiB of UTF-8 per
document and 1 MiB protocol messages. Each check uses an isolated analysis worker
with a three-second limit. A failed check does not terminate the language server.
Editor checks do not run `build.goose`, fetch dependencies, emit model files or
invoke a C/Wasm build. Normal compile commands retain their existing diagnostics.

This profile advertises full-document synchronization, diagnostics, bounded
component-name completion, exact component hover, exact component
definition locations, a component outline and document formatting. Completion is triggered by `<`; hover and definition use
compiler AST component declarations/tags in the active synchronous GSX source
and imported unsaved overlays. Unsupported contexts return no result.
Async/capability build context, incremental edits, references, rename, semantic
tokens and multiple-error recovery remain pending. Ordinary Goose files use
upstream [goose lsp](https://github.com/aardappel/goose/blob/master/docs/command_line.md#10-the-language-server).

## Component outline

Clients can request `textDocument/documentSymbol` to list the component functions
in the open document. VS Code uses this standard capability for its Outline view.
The compiler returns function symbols with exact UTF-16 identifier locations,
including after non-BMP text. Unsaved edits update the list. Imported component
declarations stay in their own file instead of appearing as local definitions.

The current response is a flat component list from successful compiler analysis.
It does not include a nested outline of local signals, record fields or all
ordinary Goose declarations, and it is not workspace-symbol search. Failed
analysis and closed documents return an empty list. The extension needs no
second symbol parser or additional user-installed runtime.

## Document formatting

LSP clients can request `textDocument/formatting` for an open GSX document. The
compiler passes the unsaved text to the SDK's native `gsxfmt` peer, the same
Goose-written formatter used by the [format command](compiler.md#formatting-and-documentation).
It returns a whole-document edit with a UTF-16 range, or no edit when the text
already has the requested layout. The request never overwrites the source file.

Standard LSP options `tabSize` (1–8) and `insertSpaces` select indentation. The
optional `printWidth` setting accepts 40–240 columns and defaults to 80. Like
the CLI formatter, this is structural formatting rather than semantic checking:
an unknown component can still be formatted. Unsafe or failed formatting returns
no edit and a server log message; diagnostics remain a separate request path.

The formatter runs in a private worker under the existing three-second limit.
Keep `gsxfmt` beside `gsxc` when relocating the native SDK. No shell, generated
application build or separately installed Node/Python runtime is involved.
VS Code retains its single existing CLI-backed formatting provider; other LSP
clients can use this standard endpoint.
