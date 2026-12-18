# Website/application boundary

The repository website is an application of Gandr, not part of the reusable
native server host. Its authored routes, components, assets, configuration and
application composition live under `website/`.

## Ownership

`packages/server/` contains reusable server machinery: the C/libuv transport,
generic request/application support and the filesystem-site host. It must not
import this repository's website routes, demo models, benchmark data, sample
downloads or editor-download handlers.

`website/host/` contains the website composition root and its generated Goose
templates. `website/host/reactor.goose` assembles the website's route and demo
modules into the native application while retaining the generated executable at
`build/reactor`. `website/build.py` owns the website build sequence. Root
commands and `scripts/build-reactor.py` remain compatibility entry points that
delegate to that website build when an integrated repository preview is
requested.

`website/buildtools/` owns site-only generation such as route/benchmark
assembly, sample-download archives and editor-download manifests plus their
native Goose serving modules. The generic VSIX validator still runs in the
root packaging command; URL metadata, asset copying and native serving
assembly are website responsibilities.

## Consumer boundary

An external filesystem-site project uses the generic route host and installed
Gandr tooling. Its `check`, `build`, `export` and `dev` commands do not import
the repository website or inherit its demo handlers. The repository website
may use the same host and framework packages, but it is an explicit
application composition rather than an implicit dependency of the framework.

Documentation and runnable examples remain deliberate external inputs to the
website build. Generated route modules, Wasm, manifests and download assets
remain under `build/`; authored website source stays under `website/`.

This is a narrow application-boundary cleanup. It does not extract a new
server package, add a plugin runtime, or change the native transport contract.
