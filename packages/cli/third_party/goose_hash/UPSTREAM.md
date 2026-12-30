# Native build hashing

Vendored from https://github.com/kaitk/goose-hash at v0.0.6, commit
`96c6a6717f0d6cac1f75a7664d05df5895325f5e`. Source files are unchanged.
MIT or Apache-2.0; licenses and upstream credits are included.

Used only by the native CLI/build helper through packages/cli/build_hash.
CPU SHA instructions are selected by the upstream runtime check; other CPUs
and GOOSE_HASH_PORTABLE=1 use upstream Goose rounds. No system crypto library
is linked. Gandr browser/runtime/generated hashes retain their existing implementation.

The package's complete runtime source/sidecar is included to preserve its
module contract; Gandr uses only SHA-256. Upstream tests/research are not vendored.
