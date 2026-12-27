# Editor setup for the 0.1 SDK

The 0.1 SDK supports a private VS Code extension for GSX and Goose projects.
The extension is a client for the native Gandr compiler; it does not replace
the compiler with a JavaScript language service.

## Install the qualified VSIX

The qualified local artifact is the release VSIX asset (the local qualification
copy is under `build/dec25-release/readiness/editor/`). Download the versioned
VSIX from the release's editor-assets directory and install it with:

```sh
code --install-extension /path/to/gandr-gsx-0.0.12.vsix
```

The VSIX contains the GSX/Goose/Markdown grammars, configuration, formatter
adapter and language-server client. It contains no `node_modules`, test files,
or formatter/compiler binary. The archive must be distributed with its SHA-256
record from the release artifact manifest. Marketplace publication is a
separate decision.

## Configure a project

In a trusted workspace, the extension can find a workspace `scripts/gsxc`
launcher automatically. For an installed SDK, source the environment file
created by the installer so the managed `~/.gandr/bin/gandr` shim is on `PATH`,
or point the extension at that absolute shim:

```json
{
  "gsx.languageServer.path": "/home/USER/.gandr/bin/gandr",
  "gsx.formatter.path": "/home/USER/.gandr/versions/VERSION/bin/gsxfmt",
  "[gsx]": { "editor.defaultFormatter": "gandr.gsx" }
}
```

Replace `USER` and `VERSION` with the local account and the selected project
SDK. `gandr sdk current` reports the selected version; project `.gandr-version`
files take precedence when the shim resolves a project command. The formatter
adapter accepts a command name on `PATH` or an absolute path; the managed SDK
version path is the deterministic choice because the shim is not a formatter
command. Executables and arguments are passed without a shell, so paths
containing spaces remain literal. Reload VS Code after changing paths or
profile arguments.

For a bounded async-view analysis, pass the same profile inputs used by the
project build:

```json
{
  "gsx.languageServer.arguments": [
    "--async-view", "--functions", "${workspaceFolder}/Functions.gsx",
    "--support", "${workspaceFolder}/capabilities.goose"
  ]
}
```

## What feedback is available

The extension provides lexical highlighting, GSX formatting, diagnostics,
bounded completion, hover, definition, imported-helper navigation and a
component outline. Diagnostics use compiler source locations and UTF-16 editor
positions. Unsaved GSX buffers are checked without writing them to disk, and
stale or cancelled responses are discarded.

The compiler remains the authority for supported syntax, types, profile limits
and repair codes. Run `gandr check` for the complete project check before
shipping; editor analysis is a bounded worker and does not build native/Wasm
artifacts, execute application code, fetch packages or replace the project
build.

## Language-server transport

The extension starts the configured compiler with its workspace as the process
working directory. It sends an LSP `initialize` request advertising UTF-16
positions, waits for the response, then sends `initialized` and opens GSX
documents with `didOpen`. Changes use versioned `didChange` notifications;
diagnostics arrive as `publishDiagnostics` messages and are ignored when their
document version is stale. On shutdown the client sends `shutdown` followed by
`exit`. This describes the current adapter protocol, not a second public LSP
implementation or a promise of general workspace indexing.

## Limits

Workspace trust is required for formatting and compiler analysis. The extension
does not provide general workspace indexing, rename, semantic tokens, range
formatting, Markdown-fence formatting, or full async project analysis. Native
`.goose` language analysis remains upstream Goose's responsibility. Component
queries require successfully parsed source, and the extension does not claim a
full Solid or VS Code compatibility surface.

The release qualification covers automated grammar, formatter-adapter and LSP
protocol checks plus reproducible VSIX contents. It does not claim a manual
VS Code UI test on every platform. The qualified artifact was produced from
extension version `0.0.12`; consumer support is limited to the VS Code engine
range declared by its package manifest.

See the extension's bundled README and the formatter, compiler and LSP design
documents for the detailed contracts.
