---
title: "Compiler commands / Gandr"
description: "Repository tools for the current source-based developer prototype."
eyebrow: "TOOLING REFERENCE"
---

# Compiler commands

Repository tools for the current source-based developer prototype.

## gsxc
scripts/gsxc invokes the Goose-written GSX compiler. It accepts authored input, explicit includes/layouts and profile-specific function/capability inputs. Separate default, collections, async, async-view and action profiles have explicit supported subsets; mixing them is not an automatic feature union.

Choose the profile before copying an example:

- Default GSX compiles synchronous components with [`signal`](signal.md), [props](components.md) and the admitted synchronous ownership rules.
- `--async` compiles [async function inputs](async.md) into task frames. Its entry is a function result, not a UI component. Integer locals and record leaves admit `+=`, `-=`, `*=`, `/=` and `%=` with the documented checked division/modulo guards; this does not broaden the synchronous helper profile.
- `--async-view` connects components to defined async functions, with explicit `--functions` and `--support` inputs. [Server calls](../learn/building/server-functions.md) additionally use `--server-functions`. A private job-free conditional slice also accepts `--async-view SOURCE.gsx --out build/out` without those inputs, but only for a scalar, unkeyed [`Show`](show.md) owner; it has no task host or async function calls and is not the default project profile.
- The private job-free slice also accepts static [`Children`](children.md) with caller lexical bindings and receiver-owned event generations. It may receive `--support EFFECTS.goose --support-namespace NAME` for synchronous effect helpers and scalar-handle cleanup; cleanup precedes client branch removal or trigger reapplication, while native SSR remains inert. Async reads, lifecycle hooks, refs, dynamic factories, keyed boundaries and general cleanup captures remain excluded.
- `--actions` uses the separate [server-action](actions.md) owner profile with shared functions, server functions and backend support.
- `--collections` selects the experimental client collection backend with helper support. It does not add collection SSR/resumption to the default backend; see [For](for.md). Adding `--functions` and async capability support selects the separate [stable-key async-row shape](https://github.com/tobytraylor/gandr/blob/main/docs/design/async-collection-rows.md), with Loading, refresh and scoped Errored/retry. It does not combine the async-view publisher with collections.

`--stream-output` is a bounded async-view modifier, not a standalone profile or
a general union of these capabilities. Match the command and all input files
to the selected example. `scripts/gsxc --help` lists the actual accepted flags;
the language-server [profile inputs](editor.md#async-profile-inputs) provide
analysis context rather than switching the application's build profile.

Use `--diagnostics json` for one structured fatal error on stdout, with normal compiler success messages suppressed. Bootstrap logs stay on stderr. Known parser positions include a file, line and Unicode-codepoint column; errors without a trustworthy position use a null location. Supported errors include repair hints. Unknown component and prop names report the original source location and list supported names. Unknown binding reads point to their authored token, including reads inside imported GSX components; lowercase unsupported elements keep their own diagnostic. This remains a fail-fast CLI slice, separate from the compiler-owned [language-server mode](editor.md). See the [actual diagnostic checks](../../tests/diagnostics.py).

## Stable repair codes

JSON diagnostics include a code field. Stable repair identifiers include
GSX001 for an unknown component, GSX002 for an unknown component
property, GANDR-R001 for calling a signal read, GANDR-R002 for a tracked value
declared with let, and GANDR-R003 for writing a read-only prop or derived signal.
Located JSON errors also include an `excerpt` containing the original line and a Unicode-codepoint `caretColumn`. If the line cannot be attributed safely, the excerpt is null. These codes and selected imported-module/async-call codes include a `help.path` resolving to an offline guide under the selected SDK/framework root (`docs/diagnostics/<code>.md`). Use the returned path and hint; the `docs/design/diagnostics.md` contributor diagnostic contract records the broader classified coverage and its checked repairs.

Read the accompanying hint for the supported correction. Unclassified failures emit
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
scripts/gsxfmt launches the Goose structural formatter. scripts/gsdoc launches selected executable-documentation extraction and verification. Formatting preserves tokens and template text; it is not full type validation. The VS Code extension supplies TextMate highlighting, formatting and a thin client for [compiler-owned profile-aware GSX diagnostics](editor.md).

## Browser bindings
scripts/gbind launches the Goose-written browser binding generator using pinned Webref inputs and an explicit selection policy. It supports a checked subset of browser definitions rather than complete WebIDL coverage. Existing site and benchmark bridges are separate.

## Build and check
`gandr plan` uses the built-in defaults or executes an authored build definition,
then reports selected inputs and stages without compiling application models, Wasm or a host. The definition
itself may compile on first use; that build chatter goes to stderr, keeping
cold and warm plan output identical. The source launcher does not prepare
unrelated GSX/router/site/module-check tools for planning.

For structured source feedback in a resumable starter or filesystem site, run
`gandr check --diagnostics json` from its root, or supply an explicit project
path. Fatal GSX errors keep the compiler's format-1 JSON record, code, authored
location/excerpt and repair link. Success is quiet; contributor preparation
logs stay on stderr. Generated Goose validation still runs. When native Goose
identifies an authored `.goose` helper inside the project, the diagnostic keeps
that file, line and source excerpt. Its line-start caret includes a hint when
the native report supplies no token column. Generated wrappers and toolchain
failures retain null source metadata. Site checks validate discovered
pages and shared/layout inputs in temporary output directories, preserving
published artifacts. Route-discovery and native failures report their available
details without inventing GSX locations. CLI usage/path errors may still use stderr.

Application developers use the installed [`gandr check`](compiler.md#build-and-check), [`gandr build`](compiler.md#build-and-check), [`gandr dev`](compiler.md#build-and-check) and supported filesystem-site [`gandr export`](compiler.md#build-and-check) commands. Start with [quick start](../learn/quick-start.md) and the [development guide](../learn/building/development.md). Deployment adapters remain planned. Contributors building Gandr itself use `python3 scripts/build-reactor.py` for the native website and examples, or `python3 scripts/build-site.py` for page generation, and `npm test` for correctness suites.

### Development watch

```sh
cd my-project
gandr dev --watch
```

Commands use the current directory by default. The `--watch` option is
accepted only by [`gandr dev`](compiler.md#build-and-check).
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

### Build output and reuse

Interactive progress goes to stderr. `NO_COLOR=1` disables color, while
`TERM=dumb` and redirected stderr use plain output. Read
`build/gandr/build-output.log` for the underlying command output on failure.

`build/gandr/build-report.json` records built and reused stages. Reasons include
`cache-hit`, `no-cache-marker`, `missing-output`, `inputs-changed` and
`output-changed`. A filesystem-site report also records the native host
decision in `nativeHost`. These describe stage decisions.

The build checks content and saved output hashes. Valid dependency metadata
tracks imported GSX and Goose source, alongside package membership and
toolchain inputs. Missing or stale metadata falls back to the source tree
until a successful build refreshes it.

### Compiler-owned GSX language server

[`gandr lsp`](editor.md) (or [`gsxc --lsp`](compiler.md#compiler-owned-gsx-language-server)) provides the compiler-owned stdio language
server. The current source compiler supplies bounded diagnostics, component
symbols/completion/hover, Go to Definition and Find References for the admitted
component and imported-helper positions. Selected imported record constructors
and fields also support compiler-backed navigation; this is not arbitrary
workspace indexing. Unsupported positions do not receive fabricated targets,
and completion reports truncation. Async function, async-view and action
analysis use their explicit [profile inputs](editor.md#async-profile-inputs).
The [editor reference](editor.md#current-analysis-profile) records exact query,
version and UTF-16 bounds. Rename, semantic tokens and general recovery remain
open. Analysis reuses the parser/import loader/lowerer and does not build or run
the application.

## Build configuration

Without `build.goose` or legacy `gandr.json`, project commands use the built-in
resumable configuration: `src/App.gsx` as the entry and `build/gandr/` for output.
An existing configuration remains authoritative, including errors. See
[Configuring builds](../learn/building/development.md#configuring-builds) for
overrides, filesystem-site export, deployment environment limits and extension
integration. `build.goose` selects supported profiles; it does not yet expose a
generic Cloudflare target or build-plugin task API.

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

## Code comments

GSX/async code accepts `//` line comments and ordinary `/* ... */` block comments,
including nested block comments up to depth 256. Comments preserve source
positions and do not become expressions, template text or runtime state.
Unterminated block comments report the opening delimiter. Raw markup text and
quoted string contents keep their existing literal rules; an otherwise empty
`{/* ... */}` container is not introduced as a markup-comment syntax.

The shared lexer and editor trivia scanners use the same nesting behavior.
Imported Goose function bodies retain their existing M005/M006 diagnostic
contract. The typed-local model-equivalence/native/Wasm check, reactive rejection
table and focused imported-body guards cover the bounded increment.
