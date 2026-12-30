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
migration. Its subsequent timings and adaptive revision are recorded below.

Generated-C inspection also confirms one-time set initialization and a call to
the SDK's `gs_find_any`. Its table representation has native SSSE3/NEON paths
and a scalar fallback. That identifies an available implementation path, not
the branch actually executed or an end-to-end speedup. The isolated experiment
retains `codegen-notes.md`; the exact runtime branch was not instrumented.

## SDK scanner optimization continuation

The first timed scanner reduced long-path/query costs but regressed dense
percent escapes and short inputs. A bounded second revision keeps the original
scalar validator for components shorter than 64 bytes, falls back to it when
scanner candidates are less than 16 bytes away, and uses prepared SDK searches
for path/query boundary delimiters. Scheme and authority parsing are unchanged.
It retains the original RFC contract, borrowed/owned APIs and error offsets.

Both revisions pass the same 288 canonical, nine semantic and 13 malformed
cases, plus the existing 256-byte/ten-placement differential sweep. Those are
focused equivalence checks, not complete URL-standard conformance. Reviewed
Awesome Goose and Goose Index again; this pass adapts the already pinned
Apache-2.0 `goose-url` source and SDK searches rather than introducing another
URL library or a Gandr public API.

With fresh user-confirmed idle time, one further run compared the frozen Goose
and Ada binaries with both prototypes. Five samples per corpus/variant targeted
0.18 seconds each; variant order rotated between samples on logical CPU0.
Flags and workload match the native setup above. This is a warm-corpus
microbenchmark without CPU isolation, not HTTP-server throughput. Compare
variants within this run rather than mixing its cells with the first table.

Median **nanoseconds per URL**, lower is faster:

| Corpus | Goose view | Adaptive view | Goose owned | Adaptive owned | Ada C API |
| --- | ---: | ---: | ---: | ---: | ---: |
| Short URLs |43.9|46.4|73.4|77.2|63.3|
| Typical path/query |89.2|78.8|131.9|115.8|76.7|
| Address URLs |68.5|70.9|101.3|106.1|184.9|
| Long paths |1729.3|221.1|1818.3|268.2|210.6|
| Query-heavy |1404.1|206.6|1438.2|258.5|172.3|
| Percent-heavy |1020.5|535.0|1058.9|588.1|828.6|

The adaptive borrowed path is about 7.8x faster on long paths, 6.8x on the
query-heavy corpus and 1.9x on percent-heavy inputs. It is still about 3–6%
slower on the address/short medians, whose sample ranges overlap. These small
costs have not been isolated from layout/order/noise. Ada remains faster on
the long-path/query medians; its ownership and WHATWG work differ as described
above. No universal winner, general language speedup or production gain is
established.

The isolated source, readable revision diff, build/correctness evidence and
raw sample/checksum metadata are retained under `experiments/sdk-scanning/`.
The second timing report is `prototype-v2-results.json`, SHA-256
`d0f86133d60b7268d7e48707e33076654815609a34ac0ef3ab274e27022627a0`.
The frozen original `results.json` remains unchanged. No production parser or
dependency pin changed. The next proposed step is reviewing a minimal upstream
patch and native/Wasm portability before considering adoption; a full Ada port
is not needed to explain these measured improvements.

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

## Wrap-up: retained source, patch and Wasm host contract

The measured v2 parser source is now rebuilt from its retained copy, without
changing that parser or either frozen timing report. The existing differential
driver additionally exercises component lengths 31, 63, 64, 65 and 96, so the
adaptive scanner branch and its short-input fallback are both covered. Native
Goose v2026.6 with checks and executed direct-Wasm v2026.6-10 `-O2` match the
baseline for **310 corpus cases and 7,680 byte/threshold cases**. This is focused
equivalence evidence, not full URL-standard conformance or a new timing run.

The Wasm check needs the SDK's existing `createStdImports` host: `find_any`
imports `env.gs_find_any`, whose pinned web implementation is a scalar JavaScript
fallback. The first run omitted that host and its failure is retained. Wiring
the existing SDK host lets the unchanged module execute with exact native
stdout parity. This does not demonstrate Wasm SIMD, browser performance or
production Gandr bridge compatibility. `solid-bridge.js` does not currently
wire this optional standard import; browser adoption needs that host/asset
wiring and a focused browser check.

A local `goose-url-sdk-scanning.patch` now applies cleanly to pinned upstream
`52cc3c9c810f8c413eaf1fd64661cc0c865fbd0a`. Only prototype namespace names are
normalized back to the original API; the address parser stays byte-identical.
The applied candidate exactly matches the measured scanner source after those
name substitutions. It is ready for review, not submitted or adopted. The
short/address regressions and architecture coverage remain reasons to review
before selecting a production change; a full Ada port remains deferred.

Evidence: `/home/toby/dev/gandr-research/url-parser-comparison/experiments/sdk-scanning/wrapup-qualification.json`
references `wrapup/20261229T084220Z/qualification.json`, SHA-256
`8202253c45ae3c09329c3c99b4821bf294f4ae51dbec4b0ef01c55c9742ee7e9`.
That directory retains the patch, driver, native/Wasm builds, host identities,
stdout parity and the initial missing-host failure. Production dependency pins
and original performance evidence remain unchanged.

## Deferred — December29

Toby deferred further URL/Ada work to the optimization release. Preserve the
research tree at `/home/toby/dev/gandr-research/url-parser-comparison`, including
the measured scanner, upstream patch, original comparison inputs and immutable
results/qualification artifacts. The existing wrap-up receipt above identifies
the frozen source and builds. No code deletion, migration, production adoption
or new benchmark accompanies this deferral.
