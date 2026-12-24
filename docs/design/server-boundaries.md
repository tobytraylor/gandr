# Server-function boundary integration — B133–B136

Loading, static Errored scopes and static Reveal now use the same
compiler-generated task/owner machinery with typed server functions. Existing
native SSR invokes server bodies in process; the browser's generated functions
invoke same-origin POST references. Shared async composition still fans out
independent reads; no manual Promise/resource/RPC wrapper is introduced.

The compiler removes the old Errored/Reveal profile rejections and includes
server-boundary-composition-v1 in the schema whenever server functions meet a
boundary. Existing v4 wire codecs and boundary manifest formats are retained;
no incompatible error wire payload is added. Native and browser modules match
the same serialized model shape. Coarse transport/task failures project existing
safe FailureInfo values. Internal backend messages remain off the RPC failure
response and UI projection. Rich/domain error transport is still pending.

Existing nearest readiness, retained refresh, handled output readiness,
visibility/generation-checked reset, error range materialization and Reveal order
remain canonical. Browser abort closes the RPC and native disconnect disposes
its exclusively owned HTTP work. This demonstrates HTTP cancellation, not
database rollback or arbitrary driver preemption. Completed success/safe-error
SSR images resume without refetch; pending images reject. No streaming SSR,
nested error escalation, Show/For error page or production origin/auth policy.

Canonical teaching sources are examples/server_boundaries/{LoadingServer,
ErroredServer,RevealServer}.gsx. They share the actual Functions.gsx, Server.gsx
and capability adapter under examples/apps/dashboard. Their /examples routes
have actual previews at /server-loading, /server-errored and /server-reveal.
Learn is /docs/building/full-stack-boundaries; Reference is
/docs/reference/server-boundaries. Solid's 2.0 migration guide and current
Loading/Errored references were rechecked for this integration; no removed
createResource/Suspense API is adopted.

The dashboard is a complete checkout sample, not an independently installable
framework distribution. App.gsx owns UI/interaction; Main.goose hosts native SSR,
RPC and browser capability assets. Backend.goose supplies deterministic
100/180 ms HTTP data. The normal site imports the same generated app modules and
backend. Build: python3 examples/apps/dashboard/build.py. Standalone run from
checkout root: build/apps/dashboard/dashboard 5590. The site hosts the same app
at /apps/dashboard/ and all authored files/tabs/download at /samples/dashboard.
Configuration explicitly validates the bounded source/profile/output contract
rather than silently accepting unsupported fields. No database, auth, business
persistence, mutation framework or production deployment is claimed.

B001 v2 plans now cover the four canonical profiles. Builders consume the Goose
plan, capture inputs before compilation and publish only an unchanged after-build
marker. Plans additionally include server input, native backend/host, stylesheet,
configuration, compiler/runtime/bridge and build/test orchestration. Required
artifacts include native and browser model/task/owner files and RPC registry,
not merely client Wasm. Dashboard adds the actual standalone executable. Test
receipts additionally hash probes and source archives; trusted harness observations
are not malicious-harness attestation or complete B001 documentation coverage.

Focused lifecycle tests compile canonical native and browser implementations,
execute both natively and in Wasm, compare completed state bytes, check native
images against the browser client and run ASan/UBSan. Policy variants cover each
Reveal mode and either error-slot position. Real HTTP/browser checks exercise
same-input refresh, safe failure/failed retry, retained sibling DOM, cancellation,
no-refetch SSR and source/preview fidelity; dashboard also runs on reserved 5590.
Full suite, broad-site sweeps and all performance tests remain deferred.


Focused commands:

- `npm test -- --server-boundaries-only` builds canonical owner probes, policy
  variants and the standalone app, then runs native/Wasm parity and RPC CLI checks.
- `node tests/server_boundaries_browser.mjs` targets the already built/running
  5575 site and temporarily owns 5590 for each standalone app check. It records
  canonical receipts only after source tabs/download and actual HTTP checks pass.
- `node tests/server_boundary_receipts.mjs` checks missing/failed/stale evidence
  rejection without mutating canonical sources, artifacts or historical results.

The browser harness also checks strict argument/method/origin rejection and
requires native backend work to be active before testing RPC disposal/abort.

Additional focused memory verification: eight real HTTP/Chromium/Firefox checks
pass against the standalone sample host and generated RPC with the shared C
transport and Goose code instrumented by ASan/UBSan. LeakSanitizer is disabled;
this supplies no leak-free or production-readiness claim. See
build/server-boundary-asan/checks.json and the current immutable review packet.

## Two independent server error scopes — December24

Two sibling Loading/Errored panels now have focused native and actual
Chromium/Firefox O2 Wasm evidence. Each can progress, fail, reset and recover
without clearing the sibling's completed view or independent failure. Native
completed success, both-failed and partially recovered snapshots resume without
refetch or DOM writes. Disposal aborts both held requests and suppresses late
responses. The source is `examples/server_boundaries/TwoErroredServer.gsx`;
`tests/server_two_errored.py` runs the native checkpoints and browser oracle.

This new two-scope proof uses controlled typed fetch responses, not an additional
live HTTP qualification. Existing single-scope HTTP evidence remains separate.
Nested server error trees, richer error policy and production transport are
not established by the two-sibling fixture.
