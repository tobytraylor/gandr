# Embedded compressed HTML: implementation precedents

B114 research, December18. The intended optimization is compile-time serialized
static HTML runs stored compressed inside the executable and delivered alongside
runtime-encoded values, placeholders and later patches. No implementation or
dependency migration is authorized by this research.

December30 continuation: native on-demand goose-compress gzip/zlib and C Brotli
are now adopted separately; the earlier encoder-candidate language below is
historical. B366's Goose-owned complete-response gzip seam is implemented, and
B114 now qualifies cached complete prerendered identity/gzip/Brotli responses with
representation-specific ETags. The fragment-composition research below remains
unimplemented.
Toby's compiler-aware component HTML/encoded cache and partial-shell proposal is
recorded under B034/B114. Existing maximal static literal coalescing is a useful
input, not an implemented compressed-fragment cache. The pinned Brotli public
header's STREAM_OFFSET and RFC7932 self-contained-part rules deserve a bounded
future encoder/browser proof; arbitrary finished `.br` concatenation is not valid.

## Closest delivery precedent: Varnish ESI

[Varnish's ESI documentation](https://www.varnish.org/docs/users-guide/esi/)
describes separately compressed page parts stitched together at delivery. Its
cache stores objects rather than compiler-emitted constants in an executable;
the delivery problem is nevertheless a close match. Resetting history at part
boundaries sacrifices some compression ratio. The
[original explanation](https://info.varnish-software.com/blog/varnish-30-changes-esi-and-gzip)
states that compressed cache hits can be assembled without delivery-time
compression/decompression when the necessary pieces are already compressed.

Actual [delivery source](https://github.com/varnishcache/varnish-cache/blob/master/bin/varnishd/cache/cache_esi_deliver.c)
tracks fragment lengths/checksums and combines them; it emits a valid final
compressed block and trailer. This is framing bookkeeping, not adding spaces to
HTML. Treat the inspected historical/archived source as an architectural
reference, not a drop-in dependency or a current maintenance recommendation.
No Varnish code was copied or installed.

## Rust precedents for compressed constants

[rust-embed-for-web](https://github.com/SeriousBug/rust-embed-for-web/blob/master/README.md)
embeds precompressed files in a release executable and exposes
[data_gzip/data_br accessors](https://docs.rs/rust-embed-for-web/latest/rust_embed_for_web/trait.EmbedableFile.html).
It may retain raw and multiple compressed variants to avoid request-time codec
work. This proves the binary-storage portion, not dynamic template-fragment
composition. Its Actix responder handles compression negotiation separately.

[memory-serve](https://docs.rs/memory-serve/latest/memory_serve/)
also embeds/compresses assets at compile time for Axum, but documents startup
decompression in release mode to reduce binary size. Its storage/runtime tradeoff
is therefore different from forwarding every encoded constant unchanged.

[include_compressed](https://docs.rs/include_compressed/latest/include_compressed/)
offers compile-time compression macros returning static byte slices. Again,
embedding an encoded file does not establish correct assembly of a response
from independently compressed template segments.

## Framework checks

[Leptos RenderHtml](https://docs.rs/leptos/latest/leptos/prelude/trait.RenderHtml.html)
exposes string-buffer and ordered/out-of-order HTML stream rendering. No built-in
compressed-static-template-segment optimization was found in the material
inspected. This is a bounded research result, not proof that no integration or
experimental branch exists. [Maud](https://maud.lambda.xyz/) and
[Askama](https://askama.rs/en/stable/) describe compile-time Rust template code,
which alone does not imply gzip/Brotli constants.

The likely PHP framework in the discussion is Laravel. Its
[Blade documentation](https://laravel.com/docs/13.x/blade)
describes templates compiled to cached PHP. Its
[streamed responses](https://laravel.com/docs/12.x/responses#streamed-responses)
support incremental delivery; neither document establishes compiler-emitted
precompressed static segments. No exact built-in equivalent was found.

## Recommendation for a later proof

Combine the two demonstrated ideas: compiler-known embedded segments, and a
qualified encoded-fragment writer. Start with gzip and large static runs. Use an
existing encoder; earlier Goose ecosystem API research names candidates, but
none is adopted. Do not add Rust or a reverse proxy as a framework dependency.

Measure binary bytes, identity fallback, first-byte/progressive delivery,
compression CPU, compressed size and peak codec memory. Compare whole-response
compression, cached encoded responses, and segmented delivery; small pieces
may lose through framing and lost cross-fragment redundancy. Check exact decoded
bytes and actual Chromium/Firefox/proxy behavior. Preserve HTML escaping,
Content-Encoding negotiation, HTTP/backpressure bounds and async slot/patch
ordering. No novel padding scheme is needed.
