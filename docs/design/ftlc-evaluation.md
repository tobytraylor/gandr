# FTLC feasibility for Gandr native builds

December28, 2026. User-requested installation and functional evaluation; no
compiler migration or build-speed result.

The isolated installation and artifacts are in
`/home/toby/dev/gandr-research/ftlc-evaluation/`. FTLC **0.5.3**, repository
commit `48c7655ab593d9dcc4db158b709341d89e688f54`; compiler binary SHA-256
`ac8ff1d2053de2fad012e7190e9028962f039d4baf40acad41d4951e44755af0`.
The project is MIT-licensed; retain its bundled library notices as well.
Normal Goose/Gandr tools and compiler selection are unchanged.

## Functional findings

- Ordinary C hello compiles and runs.
- A 320 KiB Goose-emitted C hello fails unmodified: FTLC advertises
  `__has_builtin(__builtin_stack_address)` but rejects the builtin call.
- A research-only copy selecting the runtime's existing fallback stack check
  compiles and prints the expected result. The stack check remains present;
  this is not qualification of a modified runtime or a supported backend.
- FTLC's documented no-prebuilt-library/static model conflicts with the
  current native server's libuv linkage and runtime-loaded Brotli/gzip modules.
  It is not a drop-in replacement for the server build.

FTLC defaults to `-O3` and a Haswell target; a future comparison must explicitly
match optimization and architecture flags. Its compile cache is separate from
Gandr/Goose cache reuse. No timing was run during concurrent development, and a
passing hello does not establish compatibility with larger generated programs.

## Next useful step

Resolve or report the builtin feature-detection mismatch upstream, then test a
representative standalone generated program without unsupported link features.
Only if that works should a quiet-machine comparison measure C compilation and
linking separately against the existing compiler, with output correctness and
runtime behavior preserved. Do not rewrite the server/dependency model merely
to obtain a compiler timing.

[Starting guide](https://github.com/rysana-os/ftlc/blob/master/docs/start-here.md),
[scope B360](../roadmap/B360.md), B248/B249 native compiler comparisons.
