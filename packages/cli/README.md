# CLI package

The Goose CLI implementation, scaffolding helpers and pinned argument parser
source live here. Contributor launchers continue to expose the existing
`gandr`, `gsxc`, and related commands and generated paths.

`gandr new DEST --from EXAMPLE_DIR` copies a prepared Learn project using its
existing format-2 `.learn-project.json` working inventory. It retains the SDK
pin, rejects changed/unsafe/symlink inputs and existing work, and copies only
listed files plus provenance and optional LICENSE/NOTICE. No build entry is
executed. Inputs are bounded to 512 working files, 8 MiB per file, 16 MiB of
working payload and 1 MiB of metadata. This does not authenticate an unknown
source or supply remote catalog/Git fetching.

Project commands default to the current directory. With no `build.goose` or
legacy `gandr.json`, the built-in resumable configuration selects `src/App.gsx`
and writes `build/gandr/`. Existing configuration remains authoritative,
including errors. See [Configuring builds](../../docs/learn/building/development.md#configuring-builds).

Interactive builds use the pinned goose-terminal core through `output/`.
Known-width stderr terminals receive stage progress and styled completion;
redirected output and TERM=dumb retain normal logs. NO_COLOR removes styling
while keeping in-place progress. Failed interactive commands retain their output
in `build/gandr/build-output.log`; JSON checks and plan stdout bypass the UI.
The output module has one CLI-owned POSIX terminal-fact shim, not a full-screen
UI dependency or an extension lifecycle hook.
