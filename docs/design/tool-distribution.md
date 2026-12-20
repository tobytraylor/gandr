# Relocatable Gandr developer-tool bundle

The B223 developer preview bundle is assembled by `scripts/package-tool-dist.py`
under `build/tool-dist` (or a selected private build output). It is a Linux
x86-64 SDK with a Bash installer and Goose-written version manager.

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
## GitHub beta releases

Immutable SDK releases use their exact version as the GitHub release tag, such
as `0.1.0-beta.1`. Each holds `gandr-linux-x86_64.tar.gz` and `SHA256SUMS`.
The separate `beta` channel release holds `install.sh` and a small `latest`
version pointer. The distribution base is
`https://github.com/tobytraylor/gandr/releases/download`; only GitHub latest
metadata resolution adds `/beta/latest`. Ordinary local/file/HTTPS directory
distributions keep their existing layout.

The Bash bootstrap and native manager first try ordinary HTTPS downloads. For
GitHub release assets, a failed request falls back to `gh release download`,
using the user's existing GitHub authentication without embedding a token in
the installer or SDK. Private-repository installation requires GitHub CLI and
repository access; public downloads work without it. Checksums, matched SDK
manifest verification, immutable version receipts and project pins remain in
effect. The `beta` pointer does not rewrite project SDK pins.

`tests/sdk_github.py` checks both transports with controlled local fixtures;
`tests/sdk_install.py` covers real installation, app builds, side-by-side
versions, update, rollback and failed-update retention. Hosted asset/download
verification is separate from those fixture proofs. Binaries belong in release
assets, never Git history. Current consumer instructions are in
[Installation](../learn/installation.md).
