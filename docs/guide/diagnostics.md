# Repair compiler diagnostics

Use diagnostics as the first feedback loop, not as a hint to try random
syntax:

```text
gandr check --diagnostics json
```

The compiler's diagnostic schema supplies a code when that diagnostic has one,
along with source information and an excerpt when available, plus a supported
repair. Some diagnostics have a null location or code by design. JSON is the
reliable form for editors and agents; terminal output is optimized for a quick
human scan. A failed check must not replace or partially rewrite existing
generated output.

Project-root JSON checking supports resumable starters and filesystem sites. Success is
quiet. Recognized native Goose errors in project-local helper files retain the
authored file, line and excerpt. These use a line-start caret and a hint that
the native compiler does not supply a token column. Generated or toolchain
failures without trusted authored provenance remain unlocated; CLI usage/path
errors can still use stderr. Site checks preserve published output and forward
authored page/shared-source diagnostics unchanged.

For specialized sources, keep the profile inputs explicit: standalone async
uses `--async SOURCE.gsx --support CAPABILITIES.goose --out build/out`, while
async view adds `--async-view --functions FUNCTIONS.gsx`; server functions add
`--server-functions SERVER.gsx`. The profile matrix is the authority for the
complete command and its bounds.

Value and callback type errors name expected/received types or fn signatures.
Callback arity errors name the callback and counts. Component arguments point
to the supplied value; inherited context errors point to the requested
`from(...)` requirement. Fix that contract rather than editing generated code.

A practical repair loop is:

1. Read the code and location, then inspect the profile named by the error.
2. Apply the smallest supported change; do not silently switch profiles.
3. Re-run the focused check. Build or run the app when the changed behavior
   needs runtime verification; do not repeat unrelated checks.
4. If the code is intentionally unsupported, record the alternative profile
   or design decision instead of weakening the diagnostic.

The compiler guide exposes selected source-backed repair cards directly:

- [GSX001](../diagnostics/GSX001.md)
- [GANDR-R001](../diagnostics/GANDR-R001.md)
- [GANDR-R002](../diagnostics/GANDR-R002.md)
- [GSX002](../diagnostics/GSX002.md)
- [GANDR-R003](../diagnostics/GANDR-R003.md)
- [GANDR-M023](../diagnostics/GANDR-M023.md)
- [GANDR-M024](../diagnostics/GANDR-M024.md)

Current JSON output is fail-fast and reports errors; broader structured warning
guidance and classification remain B084. These cards describe supported manual
repairs, not automatic code changes.

The broader [diagnostics design](../design/diagnostics.md) describes source
locations, output preservation, and the current bounded diagnostic contract.
