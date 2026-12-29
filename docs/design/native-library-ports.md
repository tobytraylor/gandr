# Brotli and Ada ports to Goose

December 28, 2026. Port scope and source review. The later preliminary
[Ada/Goose benchmark](url-parser-comparison.md) is recorded separately; no
complete port is qualified. Numeric conversion remains deferred: Goose's
existing shared conversion is retained.

## Decisions

- Use `goose-compress` for native gzip and HTTP zlib-wrapped DEFLATE.
- Use the official C Brotli encoder. The user chose reuse after reviewing the
  port's complexity; no Brotli port is started.
- Evaluate a bounded Ada-derived scanner/parser prototype against `goose-url`
  before considering a full port or migration. Record this under B359 in the
  performance milestone. The initial [C API versus Goose comparison](url-parser-comparison.md)
  is now measured; an isolated Goose scanner prototype passes differential checks
  but is not timed. No replacement or
  complete Ada-derived Goose parser is qualified.

## Brotli: substantial codec work

The inspected official v1.1.0 source is commit
`ed738e842d2fbdf2d6459e39267a633c4a9b2f5d`. Its common, decoder and encoder
directories contain 86 C/header files and about 37,181 lines, including data
tables. Approximately 23,973 lines are encoder code/headers, 5,156 decoder and
8,052 common. Source volume is a scope indicator, not a labor estimate.

The encoder includes quality-specific hashers and match searches, ring-buffer
and distance state, copy/literal commands, metablock construction, context
modeling, histogram clustering, Huffman emission, static/compound dictionaries
and incremental flush/finish behavior. Generated dictionary tables are sizable;
they should be generated/reused with provenance, not rewritten by hand.

A decoder is smaller but still needs a streaming state machine, bit reader,
Huffman tables, dictionary transforms and bounded output/ring-buffer handling.
A decoder-only port would not supply the response encoder Gandr needs.

Much of Brotli's optimization is algorithm/data layout rather than a single
SIMD kernel. A full translation carries ongoing correctness and performance
maintenance. A low-quality encoder subset would be a separate restricted codec
project, not equivalent to the mature C implementation. Reuse is the practical
choice for the current integration.

Sources: [encoder](https://github.com/google/brotli/tree/v1.1.0/c/enc),
[decoder](https://github.com/google/brotli/tree/v1.1.0/c/dec),
[streaming encoder API](https://github.com/google/brotli/blob/v1.1.0/c/include/brotli/encode.h).
The reviewed release is not a claim about the latest upstream source size.

## Ada: distinguish scanning from URL semantics

Gandr's pinned `goose-url` is about 1,377 lines across its URL/address modules.
It implements bounded RFC 3986 parsing/resolution and byte-oriented query work,
with table-driven character classification and a nonallocating borrowed
`UrlView`. It does not have an explicit SIMD path.

Ada supplies a WHATWG parser with browser-style normalization and recovery.
Its optimized scanners use table-driven 16-byte SSSE3/NEON paths where enabled,
with scalar alternatives and ASCII fast paths. Its parser/Unicode code also
handles special schemes, hosts, ports, IPv4/IPv6, file URLs, backslashes,
percent encoding, punycode and IDNA. Ada offers both separate owned components
and an aggregated serialized representation; optional URLPattern and search
parameter facilities add further scope. Those optional facilities need not be
part of a first core-parser port.

The inspected upstream parser is roughly 2,777 lines and generated IDNA source
roughly 6,745 lines, before the rest of the implementation and test data. These
are development-branch observations, not pinned performance artifacts. Pin a
commit and Unicode data version before implementing a prototype.

The preliminary matched-output benchmark now finds Goose's borrowed parser
faster on short/address corpora and Ada substantially faster on long paths and
queries. These results do not establish a universal ranking: borrowed and owned
representations differ, and Ada performs different normalization work. Preserve
those contract differences in any prototype comparison.

### Scope choices and complexity

| Scope | Work and value | Relative complexity |
| --- | --- | --- |
| Scanner primitive | Port stop-byte classification/ASCII scanning; use Goose's existing search primitives where sufficient. Compare identical offsets and errors. Establish whether native code generation can retain the benefit. | Small, bounded research experiment. |
| Absolute ASCII URL parser subset | Translate the relevant parser states and output model, explicitly restrict inputs, preserve selected normalization rules and validate against the corresponding Ada cases. | Medium; more than replacing a byte loop. |
| Complete WHATWG core URL parser | Add browser recovery, special/file schemes, full host rules and Unicode/IDNA, with maintained generated data and upstream URL conformance cases. | Large library port and long-term maintenance obligation. |
| All Ada facilities | Core plus mutation/search parameters/optional patterns and all applicable integrations. | Larger still; unnecessary to answer the initial performance question. |

Source inspection alone cannot justify precise delivery dates. The main
uncertainty is preserving optimized native/Wasm code generation and Unicode
behavior, not translating ordinary C++ syntax.

### Useful comparison plan

1. Pin Ada, Goose, `goose-url` and the prototype's exact source. Keep independent
   source checkout/builds in the sibling research workspace.
2. Start with a scanner port and then a small parser subset only if needed.
   Do not add another public Gandr URL API just to run the experiment.
3. Reuse Ada's relevant cases and a compact parity table: ordinary/long paths,
   dense queries, percent escapes and malformed input. Label each semantic
   difference; no success on a subset establishes WHATWG compatibility.
4. Compare current `goose-url`, original Ada and the Goose prototype. Report
   borrowed component parsing separately from owned/normalizing output. Keep
   identical output/validation where the implementations share a contract.
5. Record throughput/latency, allocations/copies, native size and build cost.
   Inspect actual SIMD/word-scanning instructions rather than relying on source
   annotations. Browser Wasm is a separate result. Precision timings require a
   confirmed quiet machine; none were run for this review.
6. If a reusable scanner wins, prefer proposing it to Goose or `goose-url`.
   Consider a distinct WHATWG package only when that behavior is actually
   wanted; do not silently change `goose-url`'s RFC contract.

Sources: [Ada parser](https://github.com/ada-url/ada/blob/main/src/parser.cpp),
[Unicode handling](https://github.com/ada-url/ada/blob/main/src/unicode.cpp),
[Ada source/API](https://github.com/ada-url/ada),
[goose-url](https://github.com/carabistouflette/goose-url).
Ada offers Apache-2.0/MIT licensing; retain applicable notices and attribution
for copied code/data and review bundled components at the selected commit.
