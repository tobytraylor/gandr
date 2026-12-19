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
fatal error. Automatic repair edits are not supplied; editor diagnostics use
the separate [compiler-owned LSP mode](editor.md).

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
Filesystem-site watch builds replace affected native route modules while retaining
the server process; host/SDK changes can still rebuild it. The first development
build compiles route libraries. Production build/export keeps the combined host.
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

## Page compilation

Filesystem-site builds send changed pages to a resident native compiler service.
A one-shot build shares it within the page batch; the development watcher keeps
it across rebuilds. One parsed first-include snapshot is retained for the default
page profile and checked against its complete GSX dependency closure. Each page
lowers and emits in an isolated copy-on-write child, so generated output and
failures cannot mutate the retained AST. Ordinary Goose-import prefixes and
other profiles compile without retained parsing in this first slice.

This Linux tooling path is sequential. It avoids repeated compiler startup and
shared parsing while preserving per-page Wasm and the existing source/tool
freshness checks. External Goose/C/Wasm builds remain separate. It does not
provide general function-level incremental compilation or shared mutable AST
threads. The [development workflow](../learn/building/development.md) uses it
without additional project configuration.

## Installed runtime sources

The tool bundle includes the Goose runtime packages required by generated task,
async-owner, output, stream and collection code, alongside the matching browser
task/clock bridges. Compiler output uses that selected SDK's runtime sources.
A relocated SDK is checked by compiling and running the same generated async
owner natively and as Wasm, without the contributor checkout or consumer
Python/Node tooling. These are the existing bounded compiler profiles; normal
project scaffolding and host integration retain their documented scope.

## Async expression diagnostics

Async-function errors use the actual argument or expression position when the
shared parser can attribute it to the source. In this pair, the invalid file
passes an integer to a boolean parameter; the correction passes a comparison.
These are inputs to the async-function compiler profile, not UI components.

<!-- gandr:example {"ref":"ExampleAsyncDiagnosticLocationsPlayer"} -->

**`Invalid.gsx`**

```gsx
fn enabled(flag: bool) -> i64 {
    return flag ? 1: 0;
}

async fn App(id: i64) -> i64 {
    return enabled(id);
}
```

**`Correct.gsx`**

```gsx
fn enabled(flag: bool) -> i64 {
    return flag ? 1: 0;
}

async fn App(id: i64) -> i64 {
    return enabled(id > 0);
}
```

<!-- /gandr:example -->

From a contributor checkout, request the structured diagnostic:

```sh
scripts/gsxc examples/tooling/async-diagnostics/Invalid.gsx \
  --async --support examples/async_constants/capabilities.goose \
  --support-namespace constant_model_support \
  --out build/type-error-example --diagnostics json
```

The command rejects the invalid file before generating application outputs.
Its `location` and `excerpt` identify the `id` argument. The message names
`enabled`, argument 1 and the mismatch: expected `bool`, received `i64`.
Argument-count errors report the named function and expected/received counts;
return errors include the declared and actual types. Record errors use the declared type names. Columns are one-based
Unicode codepoints, including when non-BMP text precedes the error; LSP positions
use their separate UTF-16 contract. An error inside a separate functions input
names that file and its original line, rather than pointing into the component.

Expression, argument and return errors have these locations. Missing return
paths, graph/capacity checks and other errors without a more precise authored
position retain their existing fallback; this is not a promise of spans or
multiple-error recovery. The [checked example](/learn/examples/async-diagnostic-locations)
reject the bad file, compile the repair and exercise Unicode/multi-file inputs
without building a native or Wasm application executable.
