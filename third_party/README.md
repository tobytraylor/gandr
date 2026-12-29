# Pinned dependencies

The manifest records exact upstream commits, licenses and byte hashes. Sources
are vendored beside the packages importing them, so Goose relative imports
and offline installed builds work without a separate package fetch. The core
Goose libraries mostly use Apache-2.0; native dependencies and the website-only
Markdown renderer have their own licenses. See each source directory and the
manifest for exact notices and adaptations.

- [goose-text](https://github.com/carabistouflette/goose-text) supplies strict
  UTF-8 validation. Gandr retains bounded storage, tail-byte and display rules.
- [goose-argparse](https://github.com/carabistouflette/goose-argparse) supplies
  CLI flag parsing. Gandr owns command dispatch and required arguments.

- [goose-url](https://github.com/carabistouflette/goose-url) supplies form-query
  parsing, serialization and duplicate-key replacement. Gandr wraps it with
  typed read states and bounds; browser history/signal synchronization remains
  separate. The unchanged url/address sources live beside the query package.

- [goose-watch](https://github.com/carabistouflette/goose-watch) supplies Linux
  notification hints to the development coordinator. Gandr retains source
  discovery, content verification, recovery scans and process supervision. Its
  [local patch](../packages/cli/third_party/goose_watch/PATCHES.md) increases
  bounded directory-set capacity.
- [goose-terminal](https://github.com/carabistouflette/goose-terminal) supplies
  styled status lines and bounded progress/spinner frames for interactive CLI
  builds. The unchanged pure-Goose core is pinned at v0.1.0-alpha.1; Gandr owns
  the small terminal-fact adapter, stage tracking and command lifetime. Its
  Apache-2.0 LICENSE and upstream NOTICE are retained.
- The matching Goose-to-Wasm browser runtime is pinned in the same manifest and
  stored in `packages/browser/vendor/`; it supplies runtime/memory/math imports,
  separately from Gandr's browser capability bridges.
- [kaitk/goose-compress](https://github.com/kaitk/goose-compress) supplies the
  native gzip/zlib encoder, including its C hot loops, under Apache-2.0/MIT.
  The unchanged source is vendored under `packages/server/third_party`; explicit
  builds compile a cached standalone Goose codec image, not an install hook.
- [picohttpparser](https://github.com/h2o/picohttpparser) supplies native HTTP
  syntax parsing under its MIT/Perl license choice. Gandr retains stricter
  framing/method/admission rules around the parser.
- [Google Brotli](https://github.com/google/brotli) public API headers and MIT
  license are pinned under `packages/server/native/third_party`. Quoted sibling
  includes are the documented header adaptation. The actual encoder is the
  host's version-checked shared library, not a vendored implementation.

The website additionally uses [goose-markdown](https://github.com/rekanalar/goose-markdown)
v1.1.1 to render the project README. Its separate
[pin and MIT license inventory](../website/host/third_party/goose-markdown/UPSTREAM.md)
live with that website-only source. It is not a consumer SDK dependency or a
replacement for the compiler's Markdown/layout pipeline.

The scalar model generator embeds goose-text function bodies from this exact
source with a local namespace alias, alongside its owned-text runtime. The
installed tool bundle includes these sources and licenses. Update pins/hashes
and run the affected dependency/consumer checks when changing a pin or patch.
