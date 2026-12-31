# Native HTTP parsing and response compression

December28 integration. The native host keeps libuv and its bounded request/
task lifecycle. It uses picohttpparser for HTTP syntax while retaining Gandr's
strict framing and admission policy. Request transfer encoding and folded
headers remain rejected; HTTP/1.0 and HTTP/1.1 are the supported versions.
Header bytes are capped at 8192, parsed fields at 128 and request paths at 2047.

## Codecs

- **gzip and HTTP deflate:** vendored `kaitk/goose-compress` v0.1.6, commit
  `2721776a3d717b4901a7a671889af63e96ec7479`. Its Goose encoder and small native
  CRC/matcher/Huffman helpers are reused unchanged. HTTP `deflate` uses the
  package's zlib-wrapped format, not raw DEFLATE. No second library is needed.
- **Brotli:** official C encoder through its public ABI, with vendored 1.1.0
  public headers and local relative-include adaptation. Linux host runtime
  `libbrotlienc.so.1`/`libbrotlicommon.so.1` is loaded through existing libdl.
  Header pins do not pin the host's installed implementation. No headers or
  packages are installed automatically. Missing Brotli remains unavailable for
  selection, with acceptable gzip/identity delivery retained.

Awesome Goose and Goose Index were checked. The encoding-capable
`kaitk/goose-compress` must not be confused with the separate decoder-only
`carabistouflette/goose-compress`. No suitable Goose Brotli encoder was found.
[Port assessments](native-library-ports.md) record why Brotli remains C and how
an Ada port could be compared later.

The gzip adapter is compiled explicitly as `gandr-gzip.so` beside the native
executable. It has its own Goose runtime: calling an exported function in the
application image from inside a transport FFI call would violate Goose's
reentry guard. The host loads only this fixed executable sibling, verifies ABI
2/eight slots, and copies borrowed output before another call. It does not load
code from a request path or the working directory. Source builds cache this
module separately from application/native and browser-Wasm compilation.

## Delivery behavior and bounds

Accept-Encoding selection honors supported tokens, weights, wildcard and
identity exclusions. With no field the host preserves identity. Equal weights
prefer br, then gzip, then deflate, then identity. Unknown encodings are ignored;
unacceptable representations return 406. Malformed weights return 400.

Eligible text/HTML/JS/CSS/JSON/XML/SVG/Wasm responses negotiate encoding and set
`Vary: Accept-Encoding`, including identity variants. Auth/RPC/cookie responses
are excluded. Short complete bodies (below 256 bytes) stay identity if allowed;
complete bodies also retain identity when compression would expand them.
Complete responses carry the encoded Content-Length.

Admitted complete HTTP/1.1 responses can reuse their connection after the write
finishes, with a fresh request identity and reset encoding state. Explicit close,
HTTP/1.0, rejected requests and streaming remain close-only; see
[B369](../roadmap/B369.md). Compression state is never shared between requests.

Streaming compresses accepted chunks and flushes each one, then finishes the
same stream before the terminal HTTP chunk. Chunked framing describes encoded
bytes; there is no Content-Length. The existing one-write-at-a-time drain rule
remains in force. Disconnect/cancellation releases codec state. Codec failure
after headers closes the connection instead of switching encodings mid-body.

Gzip has eight slots, 16KiB input per call and 64KiB output deltas. Brotli uses
quality4/window18 with 64 maximum instances, 2MiB per-codec and 16MiB aggregate
allocator budgets. The current adapters execute bounded compression calls on
the owner loop; off-thread compression and performance tuning are separate
work. These bounds are not production concurrency or throughput claims.

`packages/server/native-files.txt` declares the source closure staged into
consumer builds. SDK source packaging includes it, the adapter and dependency
notices. Native source changes invalidate the native stage, not GSX/Wasm;
unchanged gzip source/toolchain reuses the shared-module artifact. Package
installation stays data-only; module compilation happens on explicit build.

The canonical filesystem-site host now writes/validates cached identity/gzip
representations for explicitly prerendered complete HTML. Its cache delivery
does not require a live encoder and supplies representation ETags/304 and Vary;
see [B114](../roadmap/B114.md) for bounds and the focused socket proof. General
component caching, Brotli variants and compressed-fragment composition remain
pending. Zstandard (B356), llhttp
comparison (B357), simdutf (B358) and Ada port comparison (B359) are performance
milestone work. JSON/number optimization remains low-priority B242.

Focused evidence: `python3 tests/stream_transport.py` checks real sockets,
gzip/br/deflate complete and streamed round trips, weights/identity exclusions,
Content-Length/Vary, and the existing early-output/drain/disconnect/admission
checks. The codec probes separately validate multi-write flush/finish behavior.
The Brotli round-trip check requires the encoder/common runtime and
`libbrotlidec.so.1` for independent decoding; the server itself does not need
the decoder. No dependency installation is performed by the check.
