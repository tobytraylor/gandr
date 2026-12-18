# Bounded Loading in compiler-generated streams

The `--async-view --stream-output` profile now accepts a static `Loading`
boundary around one component child. Its fallback must be static intrinsic GSX
and fit the existing 128-byte output-node limit. The compiler records the
fallback on the child's owned output region; it is not reconstructed from
serialized HTML.

The renderer keeps one absolute initial-render deadline for the whole stream.
Before that deadline a pending boundary yields no output and does not start a
second wait. At the deadline it emits the recorded fallback in the boundary's
place and continues visiting sibling output. When the child finishes, the
existing stable-region patch protocol targets that same location. Work remains
owned by the child and is not cancelled by showing the fallback.

This is a bounded integration of the existing Loading and output-region
contracts. Static Reveal groups over direct Loading children are also
recorded, with the existing sequential/together/natural order values gating
their content release while all requests remain eager. Show and Errored,
dynamic membership, reactive boundary replacement, partial activation and
richer fallback values remain rejected by the streaming profile. The ordinary
async-view Loading/Reveal profiles retain their existing readiness and
resumption behavior.

Fallback output is framed by data-region-fallback="OWNER-SLOT" and
data-region="OWNER-SLOT" templates. The browser bridge removes only the
fallback range when the first patch arrives, then appends later output at the
stable region anchor. This additive wire contract requires the updated
streaming bridge.

The source-backed proof is
[`LoadingComponent.gsx`](../../examples/streaming/LoadingComponent.gsx), with
the focused native fixture in
[`loading-conformance.goose`](../../examples/streaming/loading-conformance.goose).
The static Reveal source is
[`RevealComponent.gsx`](../../examples/streaming/RevealComponent.gsx).

The stream-output slice supports static Reveal groups with `order` set to
`natural`, `sequential`, or `together`; all direct Loading requests start
eagerly. Fallbacks use the default `collapsed=false` behavior. The `collapsed`
prop is not accepted by this profile, and nested Loading/Reveal boundaries are
rejected rather than assigned an implicit ownership scope. Generated
out-of-order completion proofs for all three order values are kept under
`build/async-core-batch/reveal-{natural,together}` alongside the sequential
artifact and native/Wasm receipt checks.
