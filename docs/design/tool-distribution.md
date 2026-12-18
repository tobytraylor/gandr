# Relocatable Gandr developer-tool bundle

The B223 developer preview bundle is assembled by `scripts/package-tool-dist.py`
under `build/tool-dist`. It is a Linux x86-64 contributor-built artifact, not a
release installer or a remote package registry.

The bundle contains the Goose-built `gandr`, `gsxc`, `gsxfmt`, and `gbind`
commands, the pinned Goose native/Wasm toolchains, `tcclib`, and the minimal
Goose/GSX/compiler/runtime/browser-bridge sources needed by the consumer build.
The top-level `gandr` launcher resolves all paths relative to itself, so the
bundle may be copied to a directory containing spaces. Consumer `new`, `check`,
`plan`, `build`, and `dev` commands invoke Goose binaries directly; Python and
Node are not runtime dependencies of the bundle. Python remains only the
contributor-side packaging/check orchestration.

Run `python3 scripts/check-tool-dist.py build/tool-dist` to validate the
manifest hashes, allowlist, and absence of symlinks. Browser publication and
interaction evidence is generated separately under `build/tool-dist-proof`.
The first release still needs a platform-aware installer and distribution
policy; this proof intentionally does not upload, install globally, or update
dependencies.
