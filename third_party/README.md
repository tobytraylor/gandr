# Pinned Goose dependencies

The manifest records exact upstream commits, licenses and byte hashes. Sources
are vendored unchanged beside the packages importing them, so Goose relative
imports and offline installed builds work without a separate package fetch.
The reviewed packages use Apache-2.0; see each source directory for licenses and provenance.

- [goose-text](https://github.com/carabistouflette/goose-text) supplies strict
  UTF-8 validation. Gandr retains bounded storage, tail-byte and display rules.
- [goose-argparse](https://github.com/carabistouflette/goose-argparse) supplies
  CLI flag parsing. Gandr owns command dispatch and required arguments.

- [goose-url](https://github.com/carabistouflette/goose-url) supplies form-query
  parsing, serialization and duplicate-key replacement. Gandr wraps it with
  typed read states and bounds; browser history/signal synchronization remains
  separate. The unchanged url/address sources live beside the query package.

The scalar model generator embeds goose-text function bodies from this exact
source with a local namespace alias, alongside its owned-text runtime. The
installed tool bundle includes these sources and licenses. Update pins/hashes
and run community dependency, text, formatter and CLI checks together.
