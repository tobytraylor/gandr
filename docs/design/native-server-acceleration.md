# Native server acceleration review

December 28, 2026. Requested comparison with Node's native processing libraries.
The initial ranked evaluation extends B242–B244 and B247. Subsequent codec/HTTP
integration is documented below; no performance gain is claimed. B007/B010
development remains separate.

**Current decision, December28:** retain Goose's existing JSON and shared
string-to-number implementations. JSON/number acceleration, replacement parsers
and algorithm ports are low priority. Revisit useful improvements as scoped
Goose stdlib/upstream candidates when a concrete need appears. This supersedes
the original JSON-first evaluation ranking and next-experiment suggestion below;
no JSON benchmark, native adapter or parser rewrite should start now. Other
server-library candidates retain their separate evaluation status.

## Recommendation

**Subsequent implementation decision:** reuse `kaitk/goose-compress` for gzip
and HTTP deflate (the latter needs no extra dependency), use official C Brotli,
and start HTTP parsing with picohttpparser. Zstandard, llhttp comparison and
simdutf evaluation belong to performance items B356–B358. B359 records the
Ada-derived Goose prototype/comparison. See [native host integration](native-server-compression.md)
and [port complexity review](native-library-ports.md). The historical shortlist
below is superseded where these decisions differ; JSON/numbers stay deferred.

Use established native libraries when they materially improve a real server
operation over the pinned Goose implementation. Do not recreate a mature SIMD
parser in Gandr merely to keep its implementation in Goose. Preserve ordinary
Goose APIs through small native adapters where appropriate; generic stdlib
improvements may belong upstream instead.

Several candidates are C++ libraries even when they expose a C interface. A C
ABI makes them callable from Goose; it does not remove C++ compilation, linking,
allocation or distribution costs. The current selected integration and its
bounded evidence are described in the native host contract linked above.

## What Gandr already has

- Pinned v2026.6 `stdlib/json.goose` uses ordinary Goose loops for whitespace,
  strings and escapes. It has no external JSON parser, explicit SIMD functions
  or calls to `find_any`/`find_pair`. Auto-vectorization has not been inspected.
- `stdlib/base64.goose` already marks encode/decode as `simd fn`. Goose documents
  native Clang x86 multiversioning; other backends may ignore the annotation.
  This is not measured SIMD throughput or evidence of browser SIMD emission.
- `std::find_any`/`find_pair` have runtime SIMD implementations: SSE2/SSSE3 on
  x86 and NEON on supported AArch64 builds, with fallback paths.
- Owned UTF-8 validation uses pinned `goose-text` through `owned_text.goose`.
  Its inspected decoder/validator is ordinary Goose code, not simdutf.
- Routing/query support uses pinned `goose-url`. Full browser-style URL
  normalization is a different contract from a bounded request target.
- Native transport is Gandr C over libuv. Core build files link uv, pthread and
  dl, with no simdjson, simdutf, Ada or llhttp dependency declared.
- HTML output already copies unchanged spans in bulk (B240).
- Generated typed RPC has its own strict codecs. It is not generally JSON;
  changing a JSON parser cannot accelerate those paths automatically.

These observations concern the installed pinned SDK and repository sources,
not assumptions about the latest upstream SDK.

## Ranked evaluation

Order is provisional engineering priority, not measured speed. Raise candidates
when an actual application shows their operation dominates server cost.

| Rank | Candidate | Recommendation and adoption gate |
| --- | --- | --- |
| 0 | Existing Goose byte search, Base64 and direct `json::Reader` | Establish these baselines first. Avoid unnecessary document trees, copies and repeat validation; inspect production native code. Reuse existing SIMD before adding a duplicate dependency. |
| Deferred / low | **simdjson**, with **yyjson** as a C-only comparison | Retain Goose JSON under the current decision. These are reference candidates only if a concrete future need reopens B242; no replacement experiment is scheduled. Prior evaluation would need owned typed conversion, padding/lifetimes and C++ build-cost accounting. |
| 2 | **simdutf** | Strong native Unicode validation/transcoding candidate; also covers Base64. Gandr mainly stores UTF-8, so Node's UTF-16 conversion workload is not automatically ours. Compare short bounded strings and large bodies. Its current C header is explicitly experimental: hide it behind a small stable adapter if adopted. |
| 3 | **llhttp**, with **picohttpparser** as a narrower alternative | Review request parsing under B247. llhttp is Node's generated C parser, not principally a SIMD library. picohttpparser is a small C alternative with accelerated scanning paths. Preserve framing, header/body limits, disconnect handling and request policy. More invasive than a codec; measured need decides. |
| 4 | **zlib-ng/optimized zlib, Brotli, Zstandard; libdeflate for suitable whole buffers** | Compression improves delivery independently of JSON. Inspect existing extensions/hosts before duplicating a layer; prefer precompression for immutable content and leave CDN-owned work at the CDN. libdeflate is not a general streaming-zlib substitute. Coordinate B114 and bound decoded output/work. |
| 5 | **Ada URL** | Evaluate when full WHATWG behavior or substantial URL parsing is needed. Its C API has explicit frees and borrowed getters invalidated by mutation; it still needs C++ and its standard library. Preserve request-path, query-order, percent-decoding and origin-check contracts instead of silently normalizing them differently. |
| Deferred / low | **fast_float** | Keep Goose's existing shared fast paths and Eisel–Lemire conversion. Future improvements should first be considered for the Goose stdlib; no replacement or port is scheduled. `ffc.h` remains a reference, not an adoption candidate in active work. |
| 7 | A separate Base64 library | Keep Goose's SIMD-capable codec unless a measured gap exists. If simdutf is adopted, evaluate its Base64 first. `aklomp/base64` is a C99 streaming/SIMD alternative. **Do not adopt `lemire/fastbase64`: its README marks it unmaintained and directs production users to simdutf.** |

This shortlist does not start installation or a broad benchmark campaign.

## Node comparison

Current Node sources use Ada and simdutf in URL processing, and simdutf in Buffer
Base64/text operations. Node's module/package metadata code uses simdjson.
JavaScript `JSON.parse` has its own V8 parser; inspected V8 code includes Highway
and fast_float. Bundling simdjson does not route every Node JSON parse through it.

llhttp handles HTTP parsing; libuv handles evented I/O. Gandr already uses
libuv. Node also includes Brotli, optimized zlib and Zstandard; their presence
does not imply every response uses compression. These findings concern current
development branches viewed December 28; pin a release for comparisons.

Other applicable components include c-ares for asynchronous DNS, nghttp2 for
HTTP/2 and established TLS implementations for HTTPS. Those are protocol and
platform features, not drop-in SIMD optimizations. Review them through existing
transport/deployment work when needed, including whether a proxy already serves
that function. No cryptographic implementation changes are proposed. ICU's broad
internationalization is separate from simdutf's narrow validation/transcoding.
Highway is a SIMD implementation framework: prefer complete existing codecs
before adding a framework to write our own kernels.

## Goose ecosystem reuse

### V8 extraction versus a Goose algorithm port

December28 follow-up: V8's current `ScanJsonString` actually uses Highway SIMD
loads/comparisons with a scalar tail. Its numeric path calls fast_float with
JSON grammar options. This is not simdjson embedded inside `JSON.parse`, nor
does fast_float's name establish a SIMD floating-point parser. SIMD character
scanning, integer word-at-a-time digit processing and correctly-rounded decimal
conversion are distinct optimizations.

V8 source is available under its BSD-style license, with separate licenses for
third-party components. Practical direct reuse means embedding V8 or extracting
and adapting code coupled to its heap, handles, strings and object construction.
Do not add an engine/GC merely for JSON; a standalone parser offers a cleaner
native boundary. This is an engineering recommendation, not an extraction test.

Port selected algorithms when they fit Goose's current primitives and reduce
total maintenance/build cost. The pinned Goose stdlib **already implements
Clinger fast paths and Eisel–Lemire conversion** in `float_text::quick` and
`float_text::eisel_lemire`, reached from JSON number scanning. Compare actual
implementations before proposing another float parser. The first plausible
Goose change is bounded string/escape scanning using existing native byte-set
search, including reuse of prepared sets and small-input behavior.

A mechanical rewrite of explicit SIMD intrinsics or Highway code into ordinary
Goose loops does not preserve SIMD performance. `simd fn` enables native
multiversioning where supported; it does not supply missing vector operations
or establish Wasm instruction emission. Prefer a native library for complex
CPU-specific kernels unless backend evidence justifies a small reusable Goose
primitive/upstream contribution. Avoid wholesale ports of simdjson/simdutf/Ada.

Evaluate narrow Goose ports alongside library adapters under B242/B243/B244,
with output/rounding parity and end-to-end costs. Recording this option does
not start a parser rewrite or a V8 build.

Sources: [V8 parser implementation](https://github.com/nodejs/node/blob/main/deps/v8/src/json/json-parser.cc),
[parser dependencies](https://github.com/v8/v8/blob/main/src/json/json-parser.h),
[V8 embedding](https://v8.dev/docs/embed), [V8 license](https://github.com/v8/v8/blob/main/LICENSE).

### Existing packages

Both Awesome Goose and Goose Index were consulted. Their listings establish
discovery, not compatibility with Gandr's pinned compiler.

- [goose-json](https://github.com/carabistouflette/goose-json): Apache-2.0,
  narrow owned JSON-to-struct mapping with native C++ support. Inspect its actual
  codec before writing a new adapter; current Gandr compatibility is unqualified.
- [goose-text](https://github.com/carabistouflette/goose-text) and
  [goose-url](https://github.com/carabistouflette/goose-url): Apache-2.0,
  already pinned/adopted; neither supplies the proposed SIMD replacement.
- [goose-base64](https://github.com/carabistouflette/goose-base64): Apache-2.0,
  experimental strict Base64/Base64url; no established SIMD advantage over the
  pinned stdlib. Do not add another equivalent codec without a distinct need.
- [goose-compress](https://github.com/carabistouflette/goose-compress):
  Apache-2.0, experimental system-zlib incremental decoding, not a complete
  response-compression solution. Current Gandr compatibility is unqualified.
- [kaitk/goose-compress](https://github.com/kaitk/goose-compress) is a different,
  encoding-capable package. Its v0.1.6 Goose gzip/zlib encoder and C hot loops
  are now reused through the native shared-module adapter. It supplies no Brotli
  encoder. The earlier decoder-only finding does not apply to this package.
- Goose HTTP packages overlap transport hosting/client work, not the whole
  generated task/RPC/stream lifecycle. Retain existing host pending a scoped
  integration review rather than replace it for an assumed SIMD benefit.

No ready-to-adopt matching Goose SIMD JSON/UTF/URL adapter was established in
this review. Catalog evidence is not a compiler/runtime qualification.

## Integration and measurement

Keep the author API stable; select implementation at the operation/target layer.
Exclude server-only dependencies from browser Wasm and tools that do not use
them. Server Wasm needs its own FFI/SIMD qualification; native ABI support is not
a Wasm adapter. Preserve CPU/OS dispatch and baseline paths instead of requiring
the build machine's instruction set.

Adapters accept bounded pointer/length inputs and caller-owned outputs or
explicit owned handles, translate errors and contain C++ exceptions. Preserve
cancellation and nonblocking host behavior. Package installation stays data-only;
native compilation is an explicit build step with reusable cached objects.

simdjson On-Demand does not validate every value merely by opening a document.
Account for padding and fully validate the API's promised input, including
unused fields where required, before publishing results. Preserve numeric
ranges/rounding, duplicate-field policy, trailing input, UTF-8/escapes, depth and
size bounds, and unchanged outputs on decode failure. Strict padded Base64,
Base64url and WHATWG forgiving decoding are different contracts.

Preliminary licenses: simdjson/simdutf/Ada offer MIT/Apache-2.0 choices;
fast_float offers MIT/Apache-2.0/Boost; yyjson/llhttp use MIT and aklomp/base64
BSD-2-Clause. Check the chosen release's bundled files/notices before adoption;
compression candidates need their own exact artifact review. No release is pinned.

Deferred experiment, only if the low-priority JSON work is later reopened under
B242/B244: choose a real JSON-based HTTP/API
workload and compare Goose Reader with simdjson, adding yyjson if C++ build cost
is material. Include copying, padding and owned typed conversion. Existing JSON
configuration/build paths can establish compatibility, but not request-throughput
improvement. Reuse one focused correctness table and representative driver.

Measure latency/throughput, allocations, peak memory, artifact size and clean/
incremental build cost, with short and larger payloads. Precision timings require
a confirmed quiet machine under B244. A parser loop alone does not establish a
server gain. Keep independent research checkouts and bulky artifacts in the
sibling research workspace. No benchmark or broad test run occurred here.

## Sources

- [Node dependencies](https://github.com/nodejs/node/blob/main/doc/contributing/maintaining/maintaining-dependencies.md)
- [Node URL](https://github.com/nodejs/node/blob/main/src/node_url.cc), [Buffer](https://github.com/nodejs/node/blob/main/src/node_buffer.cc), [modules](https://github.com/nodejs/node/blob/main/src/node_modules.cc)
- [V8 JSON parser in Node](https://github.com/nodejs/node/blob/main/deps/v8/src/json/json-parser.cc)
- [simdjson](https://github.com/simdjson/simdjson), [On-Demand contract](https://github.com/simdjson/simdjson/blob/master/include/simdjson/generic/ondemand/parser.h)
- [simdutf](https://github.com/simdutf/simdutf), [experimental C API](https://github.com/simdutf/simdutf/blob/master/include/simdutf_c.h)
- [Ada](https://github.com/ada-url/ada), [C API lifetimes](https://github.com/ada-url/ada/blob/main/include/ada_c.h)
- [fast_float](https://github.com/fastfloat/fast_float), [ffc.h](https://github.com/kolemannix/ffc.h)
- [yyjson](https://github.com/ibireme/yyjson), [llhttp](https://github.com/nodejs/llhttp), [picohttpparser](https://github.com/h2o/picohttpparser)
- [fastbase64 warning](https://github.com/lemire/fastbase64), [aklomp/base64](https://github.com/aklomp/base64)
- [zlib-ng](https://github.com/zlib-ng/zlib-ng), [Brotli](https://github.com/google/brotli), [Zstandard](https://github.com/facebook/zstd), [libdeflate](https://github.com/ebiggers/libdeflate)
- [Awesome Goose](https://carabistouflette.github.io/awesome-goose/), [source evidence](https://carabistouflette.github.io/awesome-goose/SOURCES.html), [Goose Index](https://safdafang.github.io/goose-index/)
- [Ecosystem inventory](ecosystem-integration-review.md), [text-processing policy](text-processing.md)
