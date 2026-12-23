# Profile-aware language-server analysis

`gsxc --lsp` accepts the same bounded async profile inputs used by the normal
compiler when an editor needs analysis of an async GSX application:

```text
scripts/gsxc --lsp --async-view \
  --functions Functions.gsx --support capabilities.goose
```

The language server reads those inputs through the compiler's normal module
loader and async parser. Open, unsaved GSX documents and function inputs are
overlays, so an editor can diagnose a changed function declaration without
writing it to disk. Support modules remain ordinary Goose files read from their
declared path; they are not accepted as GSX document overlays. The
analysis path performs parsing, type checks and the existing component
lowering checks, but never emits Goose, Wasm, manifests, or runs application
code. `--actions`, `--server-functions`, `--stream-output`, `--native-host`,
`--support-namespace`, `--root`, `--include`, `--diagnostics`, and
`--async-timeout-ms` are accepted with their normal bounded validation. An
async-view profile still requires both `--functions` and `--support`.

This is profile context, not a second compiler configuration. The normal CLI
remains responsible for generated outputs and deployment validation; the LSP
only reuses the same source parser and semantic checks to report diagnostics
and answer editor queries. Standalone `--async` is supported when the opened
document is the async function source; it remains analysis-only and does not
replace the normal CLI's generated-function workflow.

Profile file paths are normalized relative to the LSP process working directory
using the normal module path joiner. Absolute paths also normalize lexical dot
segments before URI comparison, so unsaved overlays are matched by the same
identity as disk-backed inputs. The VS Code adapter exposes one bounded profile
argument vector per editor window; it passes literal arguments through the
installed Gandr launcher and requires reloading after configuration changes.
See [editor configuration](../reference/editor.md#async-profile-inputs).
