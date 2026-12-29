# Text processing and serialization

Accepted direction, December 15, 2026. Implementation is queued under
B240–B245 in [the burndown](burndown.md); these are build-policy decisions,
not claims that SIMD emission, automatic exclusion or configuration switches
are implemented.

## Implementation and upstream direction

December28 user decision: retain Goose's JSON and shared number parsing.
JSON/number acceleration, replacement libraries and algorithm ports are low
priority. Revisit concrete useful improvements through Goose's stdlib/upstream
work; no JSON replacement or performance experiment is currently scheduled.

Prefer ordinary Goose implementations when reasonably straightforward. Reuse
existing std/json routines before adding equivalents. A maintained native
library through a narrow C ABI is acceptable when complexity, correctness or
measured benefit justifies it. Keep reusable algorithms independent of Gandr
components/tasks so suitable scanning, escaping, builders and JSON improvements
can be proposed for Goose's SDK/standard library. Create separately tracked
upstream contribution tasks after establishing fit and evidence; retain the
Gandr-specific compiler integration here. Upstream acceptance is not assumed.

## Target defaults

The December28 [native server acceleration review](native-server-acceleration.md)
ranks established native library candidates against existing Goose SIMD and
scalar implementations. It is an evaluation under B242–B244/B247, not a selected
dependency set or a new browser build policy.

Native server builds should use supported acceleration for operations that are
actually needed, with a compatible baseline and CPU/OS feature checks for
optional instruction sets. Do not select instructions solely because the build
machine supports them.

Browser Wasm builds should default to compact implementations without explicit
SIMD kernels or SIMD-specific duplicate versions. This is a size-first default
pending measurement, not evidence that SIMD always materially increases size.
Ordinary integer-register word scanning is compatible with this default.
Disabling SIMD must preserve supported JSON/escaping behavior through the
compact implementation; it must not disable the functionality itself.

Unused operations and server-only dependencies should be excluded automatically
through target/dependency selection and dead-code elimination. Application
authors should not need individual parser/escaping exclusion switches. A browser
that uses JSON still needs the relevant codec. Verify actual backend behavior
rather than assuming unused-code elimination is complete.

Browser workloads that benefit from acceleration may eventually opt in through
the shared Goose build configuration. Do not define flag names, add per-routine
switches or implement multiple equivalent policy APIs yet. Prefer one build
policy if the measurements demonstrate a useful tradeoff. Browser and server
Wasm are separate targets; a server Wasm host needs its own verified SIMD
capability contract rather than inheriting the browser default automatically.

## Measurement gate before configuration

B245 must compare equivalent compact and accelerated builds before adding
browser SIMD configuration complexity. Measure raw and delivered/compressed
Wasm size, actual included dependencies/instructions, build cost, startup and
representative throughput. Confirm equivalent outputs and compatible fallback
behavior; report native and browser findings separately. Include small and large
payloads, since setup overhead and usefulness differ. Preserve artifact/source
hashes and record compiler/host capabilities. Precision timing waits for a
user-confirmed quiet machine.

Use the findings to decide whether an opt-in is worthwhile and whether the
provisional default needs review. No material size increase should be asserted
without evidence. The pinned direct-Wasm backend's SIMD emission and linking
support must first be established; native simd fn/extern support does not prove
browser support. If non-SIMD engines are supported, choose compatible artifacts
before instantiation; a scalar branch inside a SIMD-containing module does not
make that module loadable on an engine without SIMD.

## Implemented bulk-span slice — December16

The compiler's static HTML escaping, emitted runtime SSR escaping, Source
highlighter text escaping and output-stream HTML renderer now append unchanged
spans in bulk instead of appending every ordinary byte. Each existing context
keeps its own exact entity/control rules; the emitted helper still replaces NUL
and encodes CR, while stream text preserves those bytes and escapes apostrophes
as `&#39;`. No additional dependency, SIMD, ABI or configuration is introduced.

`python3 tests/html_escape.py` verifies exact native/Wasm output, real renderer
packets and syntax output, plus empty/control/dense/long/Unicode cases. Its
source/artifact hashes and verdict are under `build/html-escape/checks.json`.
The region runtime's native/Wasm conformance is also rerun. Performance,
allocation, size and upstream-API conclusions await B244/B285; correctness
evidence alone is not a measured throughput gain.
