---
title: "Compiler commands / Gandr"
description: "Repository tools for the current source-based developer prototype."
eyebrow: "TOOLING REFERENCE"
---

# Compiler commands

Repository tools for the current source-based developer prototype.

## gsxc
scripts/gsxc invokes the Goose-written GSX compiler. It accepts authored input, explicit includes/layouts and profile-specific function/capability inputs. Separate default, collections, async and async-view profiles have explicit supported subsets; mixing them is not an automatic feature union.

Use `--diagnostics json` for one structured fatal error on stdout, with normal compiler success messages suppressed. Bootstrap logs stay on stderr. Known parser positions include a file, line and Unicode-codepoint column; errors without a trustworthy position use a null location. Supported errors include repair hints. Unknown component and prop names report the original source location and list supported names. Unknown binding reads point to their authored token, including reads inside imported GSX components; lowercase unsupported elements keep their own diagnostic. This remains a fail-fast CLI slice, separate from the compiler-owned [language-server mode](editor.md). See the [actual diagnostic checks](../../tests/diagnostics.py).

## Stable repair codes

JSON diagnostics include a code field. Five supported repair cases have stable
identifiers: GSX001 for an unknown component, GSX002 for an unknown component
property, GANDR-R001 for calling a signal read, GANDR-R002 for a tracked value
declared with let, and GANDR-R003 for writing a read-only prop or derived signal.
Located JSON errors also include an `excerpt` containing the original line and a Unicode-codepoint `caretColumn`. If the line cannot be attributed safely, the excerpt is null. These five codes include a `help.path` resolving to an offline guide under the installed framework root (`docs/diagnostics/<code>.md`); the guide contains checked bad and corrected GSX examples.

Read the accompanying hint for the supported correction. Other failures emit
a null code. Text output includes available source locations; the compiler still stops at the first
fatal error and does not provide automatic edits or an LSP.

## Named async cycle errors

Async function compilation reports a named direct, mutual or helper call-cycle
path, with source attribution through shared/server input files. Capacity and
depth failures remain separate. This is static call-graph validation rather than
runtime dependency-cycle or deadlock detection. The
[cycle diagnostic example](../../tests/async_cycles.py) shows the actual Python CLI
checks against the Goose-written compiler.

## Formatting and documentation
scripts/gsxfmt launches the Goose structural formatter. scripts/gsdoc launches selected executable-documentation extraction and verification. Formatting preserves tokens and template text; it is not full type validation. The VS Code extension supplies TextMate highlighting, formatting and a thin client for [compiler-owned synchronous GSX diagnostics](editor.md).

## Browser bindings
scripts/gbind launches the Goose-written browser binding generator using pinned Webref inputs and an explicit selection policy. It supports a checked subset of browser definitions rather than complete WebIDL coverage. Existing site and benchmark bridges are separate.

## Build and check
Application developers use the installed [`gandr check`](compiler.md#build-and-check), [`gandr build`](compiler.md#build-and-check), [`gandr dev`](compiler.md#build-and-check) and supported filesystem-site [`gandr export`](compiler.md#build-and-check) commands. Start with [quick start](../learn/quick-start.md) and the [development guide](../learn/building/development.md). Deployment adapters remain planned. Contributors building Gandr itself use `python3 scripts/build-reactor.py` for the native website and examples, or `python3 scripts/build-site.py` for page generation, and `npm test` for correctness suites.

### Development watch

```sh
gandr dev --watch PROJECT
```

The `--watch` option is accepted only by [`gandr dev`](compiler.md#build-and-check).
It enables the native Goose coordinator for minimal and filesystem-site projects:
debounced serialized rebuilds, content-verified per-route GSX/Wasm reuse, browser
reload after successful builds and the last good backend on compilation failure.
An existing root `app.css` updates without resetting browser values. Ordinary
code reloads reset values; opt-in scalar state replacement has a narrower
contract. See the [development guide](../learn/building/development.md#watch-a-normal-application).
Installed app builds and watching do not require Python or Node. This does not
add a standalone `gsxc --watch` command or general Wasm hot replacement.

### Compiler-owned GSX language server

[`gandr lsp`](editor.md) (or [`gsxc --lsp`](compiler.md#compiler-owned-gsx-language-server)) provides the compiler-owned stdio language
server. The bounded profile now supports `textDocument/completion` (triggered by
`<`) for declared GSX component names and `textDocument/hover` when the cursor
is inside an exact declared component identifier in a `fn Name(...)` declaration
or `<Name ...>` tag, including compiler-recorded prop types. Comments, strings,
substrings and unsupported positions return `null` hover; completion is bounded
to 64 names and marks truncation incomplete. Results use the same
parser, import loader and lowerer as compilation; definitions, rename,
references, semantic tokens and async-profile project analysis remain outside
this profile.

## Imported Goose library errors

The checked helper bridge reports unsupported library declarations at their
original Goose file and type token, with a stable diagnostic code and a supported
repair hint. This includes record field/signature limits, native/transitive
dependencies and a namespace that differs from the import alias. The same
location and hint are available through `--diagnostics json`; human output keeps
the ordinary message and adds the file/line/column context. These checks cover
the portable helper subset, not general verification that an arbitrary helper
is free of side effects.

## Imported record results

The portable helper bridge supports declared record results with up to eight
fields. In addition to existing integer and boolean fields, a result may use a
bounded literal text field `u8[..N]` for `N` from 1 through 256. Returned bytes
are UTF-8-checked and copied into existing owned GSX text storage, preserving
the live length without a terminator or padding convention. Record nominal
identity remains module-qualified. Text-bearing record parameters, raw fixed
arrays, slices/growable fields and nested record fields remain rejected; this
does not add a second record syntax or a general serialization ABI.
