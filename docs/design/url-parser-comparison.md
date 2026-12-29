# Ada C API versus goose-url: preliminary native comparison

December28, 2026. Requested quick harness, not a server-throughput benchmark
or a decision to replace `goose-url`.

The standalone harness and raw results are in
`/home/toby/dev/gandr-research/url-parser-comparison/`. It contains `build.sh`,
`run.py`, driver sources, pinned inputs/licenses, build logs, `README.md` and
`results.json`. Nothing from that research checkout is a normal Gandr build
dependency. Run correctness with `python3 run.py --verify-only`; timing uses
`--quiet-machine` only after user confirmation.

## Setup

- Ada **v4.1.1**, through its C API over the C++ `url_aggregator` implementation.
- Goose **v2026.6**, current pinned `goose-url` source copied read-only into the
  independent harness; exact file hashes are in `provenance.json`.
- Intel Core i9-14900HX; GCC/G++13.3.0; both parser binaries built with
  `-O3 -march=native -DNDEBUG`. These are host-tuned binaries, not portable
  deployment defaults. Goose `-O2` controls its own inlining; a compiler wrapper
  applies the matched flags to generated C/runtime, not just foreign C files.
- User confirmed the machine would be idle. Samples ran sequentially, pinned
  to logical CPU0, without claiming CPU isolation. Five samples per variant
  and corpus, approximately0.2s per sample with adaptive operation counts.
- 288 canonical ASCII HTTP(S) URLs. Full scheme, host, port, path, query and
  fragment outputs match before timing. Timed work includes parsing, component
  access, checksum and object destruction; loading/launch/verification is out
  of the interval. Input is a repeated warm corpus.

## Median results

Lower is faster; units are **nanoseconds per URL**.

| Corpus | Mean input bytes | Ada C API | Goose borrowed view | Goose owned |
| --- | ---: | ---: | ---: | ---: |
| Short URLs |24|65.0|44.7|74.1|
| Typical path/query |68|76.2|85.7|121.3|
| Address URLs: IPv4/IPv6 |35|180.9|65.3|97.4|
| Long paths |2075|216.3|1764.2|1848.5|
| Query-heavy |1862|172.9|1388.6|1379.9|
| Percent-heavy |1333|824.2|1029.1|1046.3|

Goose's borrowed API wins on the short/address corpora. Ada is roughly8x faster
on these long-path/query corpora; dense percent escapes narrow the difference.
Goose owned and Ada allocate different owned representations; Goose view
borrows input. Even with matching outputs, the implementations still perform
different validation/normalization work. Do not read this as general language,
HTTP performance or full semantic equivalence.

## Semantic differences excluded from timing

The harness separately records nine edge cases. For example, Ada removes a
default HTTPS port and resolves `a/../b`, supplies `/` for an absent HTTP path,
normalizes short IPv4 forms and international hostnames, and percent-encodes
spaces. Goose follows its RFC/byte-oriented contract instead; it rejects some
inputs Ada accepts, such as malformed percent escapes in a path. Relative
references without a base are another contract difference.

Those cases were reported, not mixed into a supposedly equivalent benchmark.
No Ada-derived Goose parser was measured in this result. A later isolated
SDK-scanner prototype replaces only `goose-url`'s `component_error` loop with
four prepared invalid-byte sets and `find_any`; percent validation remains
scalar at each escape. It matches the 288 canonical URLs, nine semantic cases,
13 malformed inputs, and a 256-byte sweep across ten short/long component
placements, including component presence, views, error kinds and offsets.
Evidence is under `experiments/sdk-scanning/` in the same research workspace.
This is a Goose RFC validator experiment, not a WHATWG port or production
migration. It has not been timed and makes no speedup claim.

## Evidence and interpretation

Raw per-sample values, ranges, operation counts, verified-checksum harness,
source/binary hashes and compiler/CPU metadata are retained in `results.json`
and the harness. Result SHA-256:
`994f6cfc24ff9614b544d2914c1045eefd2e29a603f114d685803e5b7a0f4fd6`.

The observed long-input gap justifies inspecting classification/scanning and
repeat passes. It does not establish that SIMD alone caused the difference or
that a full Ada port is worthwhile. Preserve this frozen baseline; keep later
prototype sources/results separate. [Port scope](native-library-ports.md),
[B359](../roadmap/B359.md).
