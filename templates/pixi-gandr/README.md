# Gandr inside a Pixi application environment

This optional template is for application developers who already use Pixi or
want a locked native build environment. Pixi manages GCC, `pkg-config`, libuv,
Bash and curl. Gandr remains a matched SDK selected by the project's
`.gandr-version`; the SDK archive identity is recorded by Gandr's installer,
not by `pixi.lock`.

For a new application that should use the Gandr starter, scaffold the empty
directory first with an already-installed Gandr CLI, then add Pixi. `gandr new`
must receive an empty destination:

```sh
mkdir my-gandr-app && cd my-gandr-app
gandr new . --template filesystem-site
pixi init
cp /path/to/gandr/templates/pixi-gandr/pixi.toml .
mkdir -p scripts
cp /path/to/gandr/templates/pixi-gandr/scripts/*.sh scripts/
pixi install
GANDR_VERSION=0.1.0-beta.1 pixi run install
pixi run check
pixi run build
pixi run export
```

If Gandr is not installed yet, or the workspace is intentionally empty, run
`pixi init`, copy the template files, and create the application's `routes/`
and `build.goose` files before `pixi run install`; do not call `gandr new .`
after copying the non-empty template.

For an existing Pixi application, do not replace its `pixi.toml`: copy only the
three scripts without overwriting existing files. Merge the template's native
build dependencies and Gandr tasks into the existing manifest, preserving its
other settings and dependency constraints, then run `pixi install`. Let Pixi
report any constraint conflicts rather than replacing the project configuration. The SDK installer
defaults to the public GitHub release URL. If the beta repository is private,
the bootstrap retries the same GitHub asset through `gh release download`; run
`gh auth login` first. `GANDR_INSTALLER_URL` and `GANDR_DIST_URL` remain
explicit overrides for another release host or a local test mirror.
The installer verifies the archive checksum, stores this project's SDK under
`.pixi/gandr` by default, and writes the selected version to `.gandr-version`.
Add `.pixi/gandr/` to the project's ignore file if the SDK should remain a local
cache. Set `GANDR_PIXI_HOME` when a different project-local SDK directory is
needed; an inherited global `GANDR_HOME` is deliberately ignored by this
template so one workspace cannot silently use another project's SDK.

`pixi run dev` starts the reserved-port development server with watching. The
SDK and project pin remain independent of other Pixi workspaces, so two
applications can use different Gandr versions. Updating the SDK is explicit:

```sh
GANDR_PIXI_HOME="$PWD/.pixi/gandr" pixi run gandr sdk update VERSION
GANDR_PIXI_HOME="$PWD/.pixi/gandr" pixi run gandr sdk use VERSION .
```

After installation, Pixi's activation hook automatically exports the local SDK
home and prepends its `bin` directory. This works in both `pixi shell` and
`pixi run` commands; before installation it safely leaves `PATH` unchanged.
You can also activate the same SDK for a regular shell:

```sh
source .pixi/gandr/env
gandr doctor
gandr lsp
```

With the next extension client (0.0.10 or newer), the VS Code extension looks first for `scripts/gsxc --lsp`, then for `gandr` on
`PATH`; this local activation therefore selects the project SDK. To make it
explicit, set `gsx.languageServer.path` to
`${workspaceFolder}/.pixi/gandr/bin/gandr` in workspace settings.

This is an optional Linux x86_64 preview. It does not publish a Conda package,
replace Gandr's normal installer, or make Python/Node consumer requirements.
