# SDK project-root workflow and numbered examples

December25 manual-review follow-up under B082/B085. Toby asked for the usual
project-root workflow and topic-grouped, numbered examples directly under the
existing `examples/` tree. This is a usability/packaging correction, not a new
language profile or a browser playground implementation.

## Installed launcher correction

Manual verification reproduced a real installed-SDK failure: from the minimal
project root, `gandr check .` passed but `gandr build .` emitted a helper import
with one extra parent segment. The generated SDK launcher kept `/project/.`
as its root while the contributor launcher already used a canonical directory.
Prior SDK qualification primarily passed absolute project paths and missed
this ordinary authoring path.

The packager now applies the existing contributor-launcher behavior: reject a
missing project directory, then use quoted `cd`/`pwd -P` before exporting the
project root. No compiler, task, Wasm or state ABI changed. The new candidate is
`0.1.0-dev.fe676fa1dd61`; `0.1.0-dev.678d9aecaa02` and its original artifacts are
retained with this known launcher limitation. Do not patch either immutable
archive in place.

`tests/sdk_project_root.py` passes actual installed `new`, `check/plan/build .`
and `./../project` commands using a helper-bearing starter outside the checkout,
including spaces, dollar/parenthesis and backtick bytes in paths. Native and
O2 client outputs build, helpers resolve to the correct directory, and a missing
project rejects without changing existing project files. Consumer PATH excludes
Python/Node. The check is registered as `--sdk-project-root-only`.

Actual managed `gandr dev --watch .` also passes from a temporary application's
own working directory: Chromium observes a changed initializer after rebuild/
reload, then a click updates its counter/memo. User-edited examples were not
modified by this watch check. Compact evidence is under
`build/dec25-release/project-root-fix/`, including source-path attempts,
watch-report.json and the new candidate/archive identities.

## Editable example organization

The initial six trial copies have been superseded by the full Learn hierarchy.
On December26 Toby authorized discarding his edits, and those redundant copies
and their topic-only indexes were removed. The current editable projects follow
the complete Learn sidebar:

```text
examples/
  01-getting-started/
  02-concepts/
  03-building-apps/
  04-contributing/
  05-first-party-extensions/
  06-further-reading/
```

Each numbered leaf is one project or explicitly labeled source bundle. Topic
folders are indexes, not projects. The qualified collection has58 default-profile
apps,6 executable native Goose programs and98 specialized source bundles.
Generated output belongs in each project's ignored `build/` tree.
[The index](../../examples/README.md) explains the commands and distinguishes
the remaining shared canonical website/test source directories.

The earlier project-root check evidence remains under
`build/dec25-release/project-root-fix/`; removing trial copies does not rewrite
that history. There is no `examples/playground-0.1` layer or umbrella application
runner. Canonical website/fixture source paths remain unchanged.

For this local candidate, `source examples/env.sh` from the repository root
activates the private managed installation. Enter a numbered leaf; commands are
ordinary
`gandr check .`, `gandr build .` and `gandr dev --watch .` from that leaf root.
Only the private example SDK home/pins changed; the user's ordinary SDK default,
shell startup files, original website listener and remote releases are untouched.

Reuse recommendation: retain the current Goose CLI, SDK manager, supported
starter and existing watch host. The earlier Awesome Goose/Goose Index review
does not identify a need for a new project runner or library here. No language,
dependency, release milestone or website-source migration is introduced.

## December26: current-directory command default

Toby requested omitting the redundant project path from ordinary root commands.
The shared native argument parser now normalizes an omitted path to `.` for
`check`, `plan`, `build`, `dev` and `export`, before the existing quoted launcher
path resolution. Explicit paths retain their target-project and SDK selection.
There is no parent-directory project search or new package manifest:
`build.goose` remains the ordinary build entry and `.gandr-version` selects the
SDK. The existing legacy configuration fallback is unchanged. Noninteractive
`new` still requires its destination.

Reuse review: Awesome Goose and Goose Index were revisited. Gandr already uses
the pinned Apache-2.0 `goose_argparse` implementation; its positional list and
flag API cover this default without another parser or package dependency.
SDK-manager source already resolves a missing target from the current directory.
Evidence and the newly qualified immutable SDK candidate belong under
`build/dec26-release/project-defaults/`; prior SDK artifacts remain unchanged.

## December26: configuration-free starter builds

Toby requested Vite-style defaults when a project has no build definition.
Without `build.goose` or the retained legacy `gandr.json`, the Goose CLI selects
`src/App.gsx`, the resumable profile and existing `build/gandr/` outputs.
`check`, `plan` and `dev` use the same resolver. No source/config file is created,
no parent search is added, and invalid authored configuration still fails.
The built-in plan identifies `config=builtin` and hashes a versioned default
selection rather than claiming a missing build file exists.

The [configuration guide](../learn/building/development.md#configuring-builds)
also explains deployment/extension status: static export and the UI scaffold
work today; general consumer Worker targets and plugin tasks stay B027/B110.
Reuse recommendation: keep the existing Goose selection/consumer pipeline.
Awesome Goose and Goose Index were revisited; no new parser, plugin loader or
dependency is needed to choose these defaults. Existing pinned argparse source
already supports current-directory project selection. SDK packaging and website
publication are separate checkpoints.
