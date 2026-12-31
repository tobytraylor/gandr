# Gandr native adapter for FTLC-Goose

This directory owns Gandr's optional GSX → Goose → C → FTLC integration.
[FTLC-Goose](https://github.com/tobytraylor/ftlc-goose) owns the reusable Goose
frontend, C generator, FTLC backend and embedding API. Gandr's ordinary compiler
and SDK commands continue to use their existing toolchain.

The adapter derives its embedding entry from `packages/compiler/gsxc.goose`.
It imports the canonical compiler modules and bundles the canonical server and
runtime sources; there is no separately maintained compiler-entry copy.
`prepare_frontend.py` checks the small output/entry transformations and fails if
those source anchors change. Native dependency sources, compatibility shims,
licenses and pins live under `native/`.

## Contributor build

From the Gandr project root, select a local FTLC-Goose checkout explicitly:

```sh
python3 scripts/sync-ports.py
scripts/gsguide "$PWD" build/compiler-guides
export FTLC_GOOSE_ROOT="$PWD/../ftlc-goose"
python3 "$FTLC_GOOSE_ROOT/core_manifest.py" --output build/ftlc/gandr/core.json
python3 packages/cli/ftlc/gandr/build.py
```

The generic core must already be built. Its normal bootstrap is
`python3 build_optimized.py` from the FTLC-Goose checkout. The core-export helper
validates retained source/header/tool/library and output identities; it does
not rebuild the compiler or rewrite its bootstrap receipts. The adapter links
those generic core objects with its own frontend and resource objects.
Unchanged adapter builds use Gandr's checked bootstrap cache; publication of a
rebuilt executable is atomic. This is an adapter-level cache, not a new
per-module C compiler cache. There is no network fetch during this build.

Generated Goose/C, headers, resource data/manifests, objects and executables
belong under `build/ftlc/gandr/`. A contributor needs the pinned Goose compiler,
the generic FTLC-Goose sources/core and a compatible system C/C++ bootstrap
compiler. These are contributor requirements, not dependencies of the resulting
native compiler executable.

## Use the native compiler

```sh
build/ftlc/gandr/gandr-native check path/to/App.gsx
build/ftlc/gandr/gandr-native build path/to/App.gsx -o path/to/server
```

The compiler contains the source-built Gandr frontend and generic compiler
core. Generated application Goose and C stay in memory. Its bundled native
sources are materialized into a versioned, validated cache before compilation;
application builds do not need the Gandr checkout or a separate C compiler.
`FTLC_GANDR_RESOURCE_CACHE` selects that cache directory.

`FTLC_GANDR_CLIENT_OUT` explicitly exports generated client/model sources for
the separate pinned Goose-to-Wasm backend. The native compiler does not contain
that browser backend. `FTLC_GOOSE_TRACE=1` reports its compilation stages.

## Focused check and limits

```sh
python3 packages/cli/ftlc/gandr/check.py
```

The focused check relocates the compiler and builds with
`PATH=/no-external-tools`. It verifies a source-located invalid-input rejection
that preserves the previous executable, real native SSR/health, and decoded
gzip/Brotli/HTTP deflate responses. It prepares browser assets separately,
uses reserved port5589, and stops its owned server. It does not run a browser.
Evidence is under `build/ftlc/gandr/proof-packaged/qualification.json`.

This qualifies one synchronous single-root GSX application/core host, not all
compiler profiles, filesystem routing, application workers, optional DB/auth,
the complete website or a released SDK backend. The contributor bootstrap still
links system C/C++ support archives. Historical cache measurements and optional
SQLite compatibility research remain described in
[the FTLC evaluation](../../../../docs/design/ftlc-evaluation.md); they are not
fresh timing results from this relocation.

The `native/*/*recipe.json` compatibility records retain original experiment
commands for provenance. The current source selection and compilation are
owned by `extension.cpp` and `build.py`; those historical commands are not the
contributor build entry.
