# Gandr (GSX) for VS Code

The private extension provides TextMate highlighting for `.gsx`, `.goose` and
Goose/GSX Markdown fences, plus **Format Document** through native `gsxfmt`. A
thin client connects to the compiler-owned language server for diagnostics,
completion, hover, definitions, bounded references, signature hints and document
outlines. The current source maps enum variants, enum/member outlines and scoped
record, component-binding and function-local symbols; completion triggers include `.` and `:` for qualified values. The
compiler owns all parsing, types and source ranges. These source increments
require a matching compiler and are not a newly published VSIX. Workspace
indexing, rename, semantic tokens and general incomplete-source recovery remain
open.

## Install

From the project root:

```sh
python3 scripts/package-vscode.py
code --install-extension build/gandr-gsx-0.0.12.vsix
```

Alternatively use **Extensions → … → Install from VSIX…**. In a remote workspace, install in its remote extension host. After updating, use **Developer: Reload Window** if the existing host has not activated the new version. The language indicator should say **Gandr (GSX)** for `.gsx` files. This private extension is not published to the Marketplace.

## Format GSX

Use **Format Document** (or select **Gandr (GSX)** under **Format Document With…**). A trusted workspace is required to run the local formatter. Formatting starts only when requested. Opening GSX in a trusted workspace can separately start the native language server.

The extension finds `scripts/gsxfmt` within the document's workspace. The script builds its native Goose formatter when needed. For another project, put the installed formatter on `PATH` and select it by command name:

```json
{
  "gsx.formatter.path": "gsxfmt",
  "gsx.format.printWidth": 80,
  "[gsx]": { "editor.defaultFormatter": "gandr.gsx" }
}
```

Paths are passed without a shell and can contain spaces. Unsaved contents travel through stdin. Tab size and space/tab preferences are respected. `gsx.format.printWidth` sets the preferred line width (40–240, default 80); unbreakable literal/text bytes may exceed it. A failed/cancelled/timed-out format or a document edited during formatting yields no edit. `gsx.format.enable` disables the provider. The formatter executable is not bundled with the VSIX; use the repository launcher or a configured executable. See [the formatter contract](../../docs/design/formatting.md) for preservation, bounds and supported layout. Use upstream `goose format`/its own provider for native `.goose`; this extension does not replace that formatter. Range/selection and Markdown-fence formatting are not implemented.

Highlighting, comment/bracket commands, basic indentation and region folding remain declarative. The executable code is a thin formatting adapter and LSP client; the native compiler supplies language analysis. The VSIX ships the three `.cjs` runtime files, grammars, configuration, package manifest and this README, without development dependencies.

## Develop and verify

```sh
npm test --prefix editors/vscode
python3 scripts/check-formatter.py
python3 scripts/package-vscode.py
```

Grammar checks use real VS Code TextMate/Oniguruma, from local development dependencies or the installed VS Code Remote tokenizer modules. If neither is present, run `npm install --prefix editors/vscode`. `VSCODE_SERVER_PATH` selects another server. These test dependencies are not shipped. TextMate remains lexical; highlighting design syntax does not make it compiler-supported.

Formatter adapter checks exercise the real Goose CLI and a mock VS Code provider API, covering Unicode positions, process arguments, errors, output bounds, cancellation, timeout, trust and stale edits. They do not claim an extension-host UI test. The packager uses Python's ZIP/XML libraries, requires no publisher account and marks the executable extension metadata appropriately.

The extension identifier is `gandr.gsx`. Install the current Gandr VSIX and select that formatter identifier; upstream Goose highlighting remains available.

VSIX 0.0.10 enables on-type formatting for GSX. After `>`, the compiler can insert
a missing matching closing tag, including `</>` for a fragment; void,
self-closing and already-closed elements receive no duplicate. Set
`editor.formatOnType` to false for GSX to disable these edits. Expanded typed
completion requires the current native compiler; SDK 0.1.0-beta.1 predates it.

## Compiler diagnostics

The extension finds workspace `scripts/gsxc --lsp`, or uses installed `gandr lsp`.
Set `gsx.languageServer.path` to a native `gsxc` executable or a `gandr` launcher
(including `${workspaceFolder}/.pixi/gandr/bin/gandr`) in another project;
set `gsx.languageServer.enable` to false to disable it. Reload the VS Code
window after changing language-server configuration. This runs inside the VS
Code extension host with no separately installed Node/Python runtime. A source
checkout's bootstrap scripts still use contributor tooling.

Async editor analysis can use the same compiler profile through the workspace
window setting `gsx.languageServer.arguments`, for example:

```json
{
  "gsx.languageServer.arguments": [
    "--async-view", "--functions", "${workspaceFolder}/Functions.gsx",
    "--support", "${workspaceFolder}/capabilities.goose"
  ]
}
```

The thin client accepts only the compiler's bounded profile flags and launches
them with `shell:false`; unsupported flags, malformed values and oversized
argument lists are rejected before a process starts. Workspace trust is still
required. Profile analysis remains compiler-owned and emits no application
artifacts or executes application code. Reload the VS Code window after changing
the profile arguments; one compiler profile is used for the workspace window.

The server uses the real parser, module loader and lowerer. Unsaved local GSX
buffers, including imported components, overlay disk without writing files.
Full-text changes carry versions; the client ignores stale results. Diagnostics
use UTF-16 positions for the editor and are cleared on close. The first native
profile allows 16 open files and 256 KiB per document, and checks each document in
a bounded isolated analysis worker. It does not execute `build.goose`, fetch
packages, emit generated code or compile native/Wasm applications during typing.

Semantic checks currently cover a synchronous zero-prop entry (`Page`, `App` or
an explicit root). Components requiring props are parsed alone and checked in
an open consuming root. Diagnostics originating in an import identify that file;
without a span in the edited root they appear as a document-level diagnostic.
The documented `gsx.languageServer.arguments` flags provide async/capability
profile context to the same compiler. Bounded references and symbol queries
use the analyzed source closure; broader multi-error recovery, workspace
indexing, rename and semantic tokens remain open. Signature help currently
requires a complete parsed imported-helper call. Outline entries retain the
compiler's symbol kind and record/component container. Ordinary `.goose` analysis stays with upstream `goose lsp`.
Workspace trust is required before launching executable code. The **Gandr
language server** output channel records launch/protocol errors.

VSIX 0.0.12 preserves compiler-supplied completion replacement ranges. Partial
tag and attribute names, including a suffix after the cursor, are replaced
using UTF-16 positions from the original buffer. The compiler still owns the
completion rules; the extension maps the edit and retains stale/cancel guards.
The client discards cancelled results. Native compiler builds with B312
cancellation also stop a matching active analysis or formatting worker and skip
matching queued requests before they start. Other requests preserve arrival
order, with typed integer/string IDs. Older SDKs finish or reach the collection
deadline.
