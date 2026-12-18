# Direct and error boundary composition: B129–B132

Canonical sources: BoundaryChildren.gsx, LoadingErrored.gsx, RevealErrored.gsx
under examples/async. Preview endpoints /boundary-children, /loading-errored and
/reveal-errored; corresponding /examples paths display those exact files.

B129 normalizes direct Loading/Loading and Loading/Reveal without manufacturing
wrapper components. Zero-field wrappers expose nested fallbacks immediately.
Scope restoration, nearest readiness and static task admission remain canonical.

B130 adds Loading/Errored: distinguish a boundary's lexical error owner from
an error inside its content. Required readiness excludes failed guarded fields
only while the safe error is selected; unguarded fields remain required. Publish
safe error metadata before computing enclosing Loading readiness. Error range
materialization follows its Loading ancestors. Newly materialized parent HTML
already contains the current error range; never insert it twice. Reset events
remain guarded by actual visibility and the live error generation.

B131 composes Reveal and the single Errored scope. Reveal eligibility uses the
same effective data requirements without marking failed data ready. Handled
error output obeys ordinary sequential/together/natural and collapsed policies;
hidden fallback reset events reject. Released output stays released through
retry. Loading and Errored sever Reveal membership; direct group slots are
Loading/Reveal. An outer Errored can replace/cancel the whole guarded group.
No general nested-error escalation, Show/For error pages, streaming, shared-task
cache or server-function integration is supplied.

Error-composition ABI: format 13 / async-view-error-composition-v1 / ownership 9,
error-composition-v1 schema marker and static error loadingParent metadata. State
uses existing safe failure fields; failed data remains unready. Completed error
and success images resume without work; pending images reject. Older profile
formats retain their layouts. Non-Reveal async limits remain four/eight;
Reveal retains sixteen async signals/Loading boundaries and eight groups.

B132 extends the canonical Goose source-plan/receipt validator to the three
examples. Builders consume the plan, capture before compiling and only publish
an identical after-build marker. The trusted footprint includes the entry,
shared functions/support/server template, compiler/runtime/bridge, native
transport/reactor source, build/test orchestration and fixtures. The native/Wasm
and actual browser harness require five named observations and rehash generated,
served and additional executable artifacts. Missing/failed/stale evidence must
reject publication; missing receipts stay explicitly unverified until checked.
Source plans are conservative coverage, not cryptographic attestation of an
untrusted harness or complete B001 documentation coverage.

Focused owner regression command: `npm test -- --boundary-composition-only`.
Browser/publication: `node tests/boundaries_browser.mjs`, then
`node tests/boundary_receipts.mjs` for receipt mutation checks.

Individual commands: tests/boundaries.py --profile children|loading-error|reveal-error,
node tests/boundaries.mjs, node tests/boundaries_browser.mjs, boundary_variants.py
and boundary_edges.py. Full suite/performance remain deferred.
