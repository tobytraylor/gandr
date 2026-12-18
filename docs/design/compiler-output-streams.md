# Compiler-generated component output streams

The opt-in `--async-view --stream-output` profile compiles actual GSX into
typed producers over the existing component output runtime. It captures
intrinsic structure, text, expression dependencies and component boundaries
during AST lowering. It does not parse rendered HTML or substitute a handwritten
producer graph. The [source](../../examples/streaming/Component.gsx) contains
two independent async requests, a derived total and three static Metric children.

```sh
python3 scripts/build-stream-output.py --verify
python3 scripts/build-streaming-http.py
node tests/streaming_http.mjs --no-build
```

The compiler emits `stream_model_stream.goose` with `Stream`, producer frames,
`begin`, `take_work`, `complete`, `advance`, `next` and `dispose`. Each Stream
owns its async coordinator and output runtime. Concurrent requests share neither
task state nor a mutable singleton. Only monotonic identity allocation is shared.
All output handles exist before consumption, and generated async setup starts
eligible work before the renderer is called.

Intrinsic elements and dynamic scalar bindings have separate typed output
handles. Static structure can therefore continue around a pending value instead
of waiting to discover its siblings. Ready producer steps run directly, park
at dependency/capacity waits, and wake on completion or output drain. Values
carry their compiler-assigned `data-gs-text` identity as a typed binding node;
the HTML interpreter escapes their content and emits the bridge marker.

For initial rendering, producers read readiness-checked fields from the owner's
current construction frame. They can emit an independently completed value while
the coherent final published image still waits for other work. There are no
source updates during this initial streaming profile. Final activation uses only
the valid completed published image, preserving the ordinary async refresh rules
after handoff rather than serializing a partially built frame.

The common renderer retains one absolute initial-render deadline. Zero emits
pending slots immediately; an explicit positive `begin(now,budget)` argument
uses the same shared deadline across the tree. This is a host API, not an agreed
application/page configuration spelling. Operational task deadlines remain
separate. Later patches target stable owner/slot identities; parent anchors are
installed before descendants. The existing bounded queues, progress reservations
and 32KiB patch ceiling continue to apply.

The [native adapter](../../examples/streaming/native-server.goose) supplies real
incremental HTTP through the [bounded transport](native-streaming-transport.md).
It retains at most the next unaccepted packet and resumes on drain, keeping
the native owner alive until completion or disconnect. Generic browser code
only places HTML patches; tasks and rendering remain Goose. The final state
and page Wasm arrive after all owned work completes. Browser activation then
copies ready state without refetching. Pending sockets and native continuations
are never copied into Wasm.

The current profile admits at most 32 output regions, counting the root,
intrinsic elements and dynamic value slots. Supported intrinsic tags are main,
section, h1, p, footer and div without attributes; dynamic displayed values are
i64/bool and literal text nodes are at most128 UTF-8 bytes. Static component
props/composition work within those bounds. Dynamic mounting, keyed lists,
Errored streaming, nested Loading/Reveal groups, dynamic text/records, event attributes,
reactive replacement, async head/status handling and partial-state activation
are not implemented by this profile. After-header failure closes an incomplete
response; this is not production streaming error recovery. Without JavaScript,
the early shell is visible but late out-of-order values cannot be placed.

The standalone native/Wasm conformance fixture verifies shell-before-completion,
a faster sibling patch while other work is pending, all final values and output
EOF. Its returned owner/Stream temporaries require a1024-page maximum for that
standalone test, as with earlier async conformance fixtures. The deployed page
client retains256 pages. File size is not runtime memory evidence. The normal
build does not require Node; `--verify` and browser tests use optional test tools.

This is a bounded B004/B020 increment. General streaming boundaries, dynamic
ownership, inherited render policies and full Solid2 compatibility remain open.

Static Loading fallback ranges and direct Reveal ordering now have a tested initial-output extension: see [streaming boundaries](streaming-loading.md). The three Reveal orders have generated native/Wasm out-of-order completion proofs. Generic browser placement removes the initial fallback once, then appends later packets. Completed-state activation and the other profile limits above still apply.
