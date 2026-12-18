# Static HTML fragment emission

B045 compiler optimization, December17. GSX syntax and runtime APIs stay the
same. The Goose-written compiler accumulates adjacent static HTML fragments
and emits one Goose `out.append(...)` statement for each run.

For example, separate writes of `<p`, `>` and `Hello` become one write of
`<p>Hello`. A dynamic value still has its own formatting/escaping operation,
followed by the next static run. Literal bytes remain embedded in generated
Goose/C/Wasm constants; there is no runtime template interpreter, external
template file or new asset fetch.

## Compiler boundaries

- `packages/compiler/lower.goose` owns the pending static-byte buffer.
  `html_text` appends bytes; `html_flush` quotes the combined bytes and emits
  one statement. Static text/attributes retain their existing escaping before
  accumulation. Do not interpret the quoted generated code to discover runs.
- Every dynamic HTML statement flushes pending bytes first, including value
  formatting, conditional classes/attributes, generation IDs and calls into
  keyed/conditional/loading/error renderers.
- `html_mark` and `html_capture` flush around saved child HTML. A keyed row,
  Show branch, Loading content/fallback and Errored content/fallback cannot
  accidentally consume the enclosing renderer's pending bytes. Capturing
  rewinds only the already-emitted code buffer.
- `packages/compiler/emit.goose` flushes the final pending run before writing
  the main generated `html` function.

Future direct writes to `html_code` must preserve these barriers. This change
does not coalesce arbitrary user-written Goose or contributor generators that
write Goose directly. It does not alter state layout, source/schema hashing,
binding IDs, event ordering, ownership, streaming dispatch or resumption APIs.

## Verification

`python3 tests/static_html.py` compiles the actual fixture, runs four native
state/render transitions and executes the same renderer in Wasm, comparing
HTML and state bytes. It covers static component composition, UTF-8/escaping,
dynamic scalar/bool values, conditional classes and boolean attributes. The
normal test runner includes this proof; `npm test -- --static-html-only` runs
it alone. An optional `--baseline DIRECTORY` compares a preserved pre-change
model, including exact output, client source and manifest bytes; that directory
must have been compiled with the same source path/options.

The December17 baseline fixture fell from 56 literal append statements to 7,
with identical HTML/state bytes, manifest and client code. Existing escaping,
conditional-child, Loading, Reveal and composed error-boundary native/Wasm
checks pass; composed-boundary native sanitizer checks also pass. Six keyed
event sequences produce the same native JSON/HTML/state as the preserved old
renderer. This is focused validation, not a full regression-suite claim.

The isolated cold website build reduced generated C131.3→55.0MB, native build
107.72→34.21s and build/package/healthy startup366.71→284.75s. Browser activation
and counter/memo/reset pass in Chromium and Firefox. All38 executable documentation
examples pass with2 explicitly skipped after source-linked excerpt synchronization.
An initial local documentation proof omitted the pinned SQLite link environment;
its failure log is retained, and the corrected prerequisite environment passes.
These observations do not include the separate optimized-compiler trial.

Evidence and isolated whole-website build measurement are under
`build/static-html-dec17/`; the comparison's earlier cold baseline is
`build/build-latency-dec17/`. See [website build timing](website-build-timing.md).

## Reuse and external data

Awesome Goose and Goose Index were rechecked. The previously inspected Clutch
driver works at the generated C compilation/sharding boundary; it does not
replace GSX-specific static-fragment construction. No dependency was added.
The standard Goose byte builder and existing literal quoting are sufficient
for this transformation.

External storage is a separate future packaging decision. A Cloudflare adapter
could include a binary/text data module with its Worker deployment or use the
asset service; those have different startup/access costs. Neither is supplied
by this optimization. [Deployment discussion](deployment-environments.md#static-rendering-data-on-cloudflare--december17-discussion).
