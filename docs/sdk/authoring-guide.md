# Gandr 0.1 authoring guide

This guide is the short, version-matched starting point for a person or coding
agent working with the Gandr 0.1 SDK. It describes the supported surface of the
candidate SDK, not the whole repository or every roadmap item. Keep this file
with the SDK that produced the diagnostic: examples and compiler profiles can
change between SDK versions.

The selected compiler also carries short offline cards. Use `gandr guide` for
the starting card, `gandr guide list --json` to discover topics, and
`gandr guide profiles` or `gandr guide GANDR-R002` for a focused answer. These
queries work outside a project and do not execute its build. Their JSON output
identifies the compiler build and guide set, separately from the SDK release.

## Start from the project workflow

Use the commands you need from the project directory:

```sh
gandr doctor
gandr check
gandr plan
gandr build
gandr dev --watch
```

`doctor` reports the selected SDK and required native tools. `check` is the
fastest source feedback. `plan` shows the selected build inputs. `build`
produces the native and browser outputs for the project's profile. `dev` runs
the supported native development host. These project commands use the current
directory when no path is supplied. Without configuration, the resumable build
uses `src/App.gsx`; an optional `build.goose` selects another build. See
[Configuring builds](../learn/building/development.md#configuring-builds). An explicit
path still targets another project. The command does not search parent folders
for a project. Use `gandr export` only for the filesystem-site profile.
A project `.gandr-version` selects the SDK for these
commands; do not repair a compiler error by silently switching versions.

`plan` does not compile the application. When present, it still executes `build.goose`, which
may itself compile on first use; preparation messages stay on stderr while the
input/stage plan stays deterministic on stdout.

While editing, run `gandr check`; for machine-readable resumable-project errors,
use `gandr check --diagnostics json`. Success is quiet in JSON mode. Build/run
when the change needs runtime verification. `dev --watch` already builds the
app; repeating doctor, plan, build and a broad test suite on every edit adds no
useful feedback. Use the normal text check for filesystem-site projects.

To make an independent editable copy of a prepared Learn example:

```sh
gandr new my-example --from /path/to/unpacked-example
cd my-example
```

The source directory must contain its original `.learn-project.json` and the
listed files. The command verifies their bytes, copies no caches and retains
the example's `.gandr-version`; it does not execute a build or install/change
SDK versions. It refuses a nonempty destination. Read the copied README before
running it: native programs and specialized source bundles have different
commands from ordinary apps. This is local directory import, not a Git/URL
scaffold service.

## Use the canonical syntax

Begin with a synchronous component and add one capability at a time:

```gsx
fn App() {
    signal count = 0;
    signal doubled = count * 2;
    return <button onClick={() => count += 1}>{doubled}</button>;
}
```

Use `signal name = expression` for a source or derived value. Ordinary reads
are committed reads. Event writes are queued and publish coherently; use
`flush()` only when the documented event profile requires immediate
publication. Use `untrack(value)` only for an independent seed, not as a way to
freeze a changing value while retaining a live dependency.

Keep values within the documented profile bounds. Prefer declared records and
nominal enums over untyped containers. Use `=` for same-type replacement;
integer record leaves additionally support `+=` and `-=` where the selected
async profile documents it. Do not assume a feature from one profile is
available in another.

## Choose a profile before writing the example

The [profile matrix](profile-matrix.md) is the authoritative quick check. Copy
an existing source-backed example that uses the exact command, functions input,
server input and support module you need. The compiler profile is not a union:
adding `--async-view`, `--actions`, `--collections` or `--server-functions`
does not make unrelated features legal.

For a first application, use the default synchronous profile. Move to
`--async` for a standalone resumable function. Use `--async-view` only when the
component owns the documented static async signals or boundaries. Add
`--server-functions` for the separate typed server-call profile and
`--actions` for explicit server writes. Keep experimental collections and
stream output isolated to their own examples.

## Repair a compiler failure in a short loop

For structured diagnostics from an explicit SDK, use the same profile inputs
as the build and add `--diagnostics json` to the compiler command. For example,
the default synchronous profile is:

```sh
SDK=/absolute/path/to/selected/sdk
"$SDK/bin/gsxc" App.gsx --diagnostics json --out build/generated
```

Replace the SDK path with your selected version's directory. The managed
installation keeps it beneath `$GANDR_HOME/versions/VERSION` (normally
`$HOME/.gandr/versions/VERSION`). Experimental profiles need their own
functions/server/support arguments; `gandr check .` is not a substitute for
those explicit compiler commands. A rejected compile exits nonzero and writes
the diagnostic JSON; a successful compile can have no diagnostic output.

1. Run `gandr check .` and keep the first diagnostic unchanged.
2. Read its stable `code`, `location`, `excerpt`, `hint` and `help.path` when
   structured diagnostics are enabled. In an installed SDK, the help path
   resolves under `framework/docs/diagnostics/<code>.md`.
3. Apply the supported correction from that guide. Do not guess a new syntax or
   suppress the error by changing profile flags.
4. Re-run `gandr check .`, then the smallest affected source-backed example.
5. Run `gandr build .` after the source checks pass. Preserve the failing source,
   diagnostic and corrected source when reporting a compiler issue.

Useful first-party repair codes include `GSX001` (unknown component), `GSX002`
(unknown component property), `GANDR-R001` (calling a signal read),
`GANDR-R002` (tracked value declared with `let`) and `GANDR-R003` (writing a
read-only prop or derived value). Imported helper and profile diagnostics use
the same source-location and offline-guide convention. A null location means
the compiler could not safely attribute the failure; it is not permission to
invent a location.

## Help an agent make a good repair

When asking an agent to change code, include the SDK version, exact command,
profile inputs, first diagnostic JSON/text, and the smallest source file that
reproduces it. Ask it to preserve the source tree and generated-output snapshot
on rejection. A good repair report contains the before/after diagnostic,
changed file and line, the command that passed, and the profile limits that
remain.

The compiler-owned LSP supplies bounded completion, hover, definition and
reference queries for parsed GSX and explicit async/profile inputs. It is not a
general workspace index or rename engine. Formatting is separate: run the
installed `gsxfmt` integration or the trusted workspace formatter, then check
the formatted diff before building.

## What this guide does not promise

The 0.1 SDK does not claim full Solid 2 compatibility, a general reactive graph,
unrestricted dynamic ownership, production authentication/database/transport,
cross-platform support, or a comprehensive safety audit. Native builds still
need Bash, a C compiler/linker, `pkg-config` and libuv development files.
Consumer application commands do not need Python or Node. For exact syntax and
bounds, follow the linked Reference documents and the source-backed examples;
this compact guide is an entry point, not a replacement for them.

The installed pack contains the diagnostic guides at
`framework/docs/diagnostics/`. The detailed compiler, async, installation and
diagnostic contracts remain online repository documentation under
`docs/reference/`, `docs/learn/` and `docs/design/`; they are intentionally not
duplicated into this compact offline pack.
