# Build-captured public assets

The synchronous external filesystem-site profile accepts an optional top-level
`public/` directory. A regular file such as `public/assets/icon.svg` becomes the
root URL `/assets/icon.svg`. Discovery, byte capture and validation run in Goose;
the existing generic native host serves a fixed table. No runtime directory
mount, registry or extra configuration format is introduced.

The first slice accepts URL-safe ASCII names, at most 128 files, 256 KiB per file
and 4 MiB per captured set. Bounded ranged reads reject oversized source files
without first loading the whole file. Symlink paths, traversal, `index.html`,
route collisions and framework asset roots are rejected. Lowercase supported
extensions select a fixed MIME code; unknown files use the existing octet-stream
code. Native codes 0–7 retain their meanings.

Captures live in immutable content-addressed directories in generated output.
Native startup validates their hashes before retaining the bytes. Requests use
exact table lookup, not request-derived filesystem reads. Failed rebuilds leave
the previously compiled executable's captured paths usable; an already running
process also retains its loaded bytes. A successful explicit build captures new
authored bytes. Old capture directories are build-cache data; garbage collection
is a separate developer-cache follow-up.

Static export copies the same captured bytes. `hosting.json` uses format 2 when
assets exist and adds URL, byte length, actual Content-Type string and SHA-256;
exports without public assets preserve format 1. Route selection and server
fallback keep their existing meanings. Deployment adapters, configurable asset
roots/limits, range requests, compression and production cache policy remain
outside this slice.

The source fixture is `examples/routing/public-assets`. Focused proofs cover
native responses, binary NUL preservation, export hashes/plain hosting, a failed
rebuild followed by restarting the old executable, a subsequent successful
rebuild, and a fresh installed SDK building an external project with Python and
Node absent from its PATH. Reports and attempts remain under `build/`.

[Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://github.com/safdafang/goose-index) were consulted. Reuse the existing
Goose stdlib directory/ranged-file operations and Gandr's hash, path and snapshot
helpers. An HTTP runtime replacement remains explicitly deferred; no new
filesystem or HTTP dependency was introduced for this build-specific contract.
