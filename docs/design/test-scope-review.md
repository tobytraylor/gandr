# Focused test-cost review — December26

Toby requested useful development with proportionate verification, including a
review of tests that may have grown verbose during release preparation.

## Concrete reductions

- `loading_cli.py` now prepares only its small canonical capability fixture,
  so running the compiler table does not require a prior application build.
  Its positive control prepares the compiler once; later rows reuse it unless
  an explicit compiler override is supplied. The location assertion strengthens
  the existing Loading rejection instead of compiling an identical extra case.

- Parallel worktree lane: `async_mutable_assignment.py` now prepares once before
  its five rejection rows (six launcher preparations become one).
  `async_mutable_record.py` does the same for two rejection rows (three become
  one). Seven preparations are avoided; native/Wasm/JavaScript checks and every
  rejection remain and pass through the standard test commands. The worktree
  uses the same pinned toolchain bytes with independent build/cache outputs.

- `tests/b006_memo_selector.py`: accepted/rejected conditional argument cases
  and the compound-selector compile reuse the initial control's compiler.
  Three existing launcher preparations fall to one while two new source-located
  rejections share the valid generated-output snapshot. Native/O2 selector
  execution remains unchanged. The expanded LSP prop test also shares one
  notification helper instead of repeating receive loops for each edit.

- `tests/component_callbacks.py`: the new counter runtime control prepares the
  compiler once; six existing compile-only rows reuse that native binary with
  explicit project/runtime roots. Launcher preparation calls fall from seven
  to one. Valid forwarding, repeated writes, type/missing callback and profile
  rejection checks remain, alongside native/O2 counter semantics. Neighboring
  callback/assignment/helper diagnostic tables already prepare once, so they
  were left intact. No distinct tests were removed for line-count savings.

- `tests/compound_multiply.py`: the three rejection cases now reuse the prepared
  compiler. Launcher/bootstrap-preparation calls fall from five to two; native
  and O2 Wasm execution, both valid source profiles and all three integer guards
  remain. This avoids repeated freshness/guide preparation, not three actual
  compiler recompilations or a measured speedup.
- `tests/nested_collection_draft.py`: remove a Wasm compile whose output was
  overwritten before any consumer used it. The test now injects its seed and
  compiles once. Native rendering and the executed Wasm event/flush assertions
  remain. Wasm builds fall from two to one.
- `tests/imported_package_identity_locations.py`: four native rejection cases
  now clone one unchanged valid output baseline instead of compiling it four
  times. Three compiler invocations are removed. After the first control, all
  remaining cases also reuse the prepared compiler: launcher calls fall from
  the reduced nine to one. The independent async control,
  exact import locations and full output/source preservation assertions remain.
  Focused M020/M022 check passes (`build/dec26-continuous/package-identity-prepared-final.log`).

The affected tests pass their focused checks. Review evidence is under
`build/dec26-delivery-and-test-review/`.

- `tests/diagnostic_hints.py` now prepares the compiler once for seven text/JSON
  queries. The two added token-provenance cases share that compiler; all original
  component/prop/include/Unicode assertions remain. Launcher calls fall seven to one.
- `tests/imported_helper_body_literals.py`: twelve quoted-marker helper programs
  are combined into one function with twelve distinct literal locals. The same
  twelve markers still reach both frontends, with one Goose check and one GSX
  compilation instead of twelve each: 22 subprocess calls removed. Distinct
  M005/M006, native/Wasm, malformed-comment and output-preservation checks remain.
  The first compile prepares the compiler; subsequent source cases reuse it.
  The affected full feature group passes under continuous `helper-test-cost/`.

## Coverage retained

Multiple literal prop errors add one invalid/repaired source pair to the
existing LSP prop conversation, with an included error and Unicode locations.
The same fixture checks normal CLI fail-fast/output preservation. Its compiler
is prepared before the worker starts, then reused for both CLI calls. The
existing multiple-diagnostic budget conversation covers the shared collector;
no new protocol harness or native/browser application build was added.

The draft and async-type feedback tables already prepare one valid control,
then exercise distinct authority, missing-field, type, index and compiler-crash
cases. Their output-preservation checks matter for failed agent edits; they
were not removed to shorten files. `store_updates.py` and
`selected_record_projection.py` consume their native/client artifacts, so their
builds were retained.

Runner dispatch already removes identical command/argument tuples before
execution. Python-owned MJS checks are not redundantly registered; explicit
companions supply separate browser/runtime steps. The existing executor-spy
check passed. The review made no speculative runner change.

## Working rule

Prefer a small existing feature table and one meaningful trace over another
standalone harness. Reuse a prepared compiler for rejection cases. Preserve
separate native/Wasm, ownership, codec and source-provenance checks where they
exercise different behavior; run only affected checks after a relevant change.
Bootstrap/launcher tests must still exercise their actual launcher. Avoid
unused intermediate builds and repeated publication/installation campaigns.

The later B312 prop work adds queries to existing completion, field-navigation
and outline conversations. Parameter outline/type hover share one session;
record annotation navigation reuses the loaded helper/GSX declarations. B084
condition/class rows share the existing prepared compiler and generated-output
snapshot. No extra editor harness, SDK packaging or broad suite is needed.

The record field selector now prepares its compiler once and runs both existing
navigation and completion conversations. The completion file was previously
absent from normal runner registration. The executor-spy check verifies this
dispatch without launching the test suite; aggregate command deduplication stays
in place. This adds meaningful existing coverage, not another release gate.

The imported record-completion selector now also runs the existing helper/enum
member conversation, which was previously unregistered. One preparation serves
all three native LSP fixtures; no additional protocol harness is introduced.

`async_diagnostic_locations.py` now prepares once, then reuses the native
compiler with explicit root paths. Two component-side call failures share one
actual valid output baseline; the original functions-file provenance case is
retained. No native/Wasm application or additional harness is built.

This review covered the recent focused tests, two neighboring record/update
proofs and runner dispatch. It does not claim a complete audit of every test or
justify deleting tests solely because they are long.

The existing signature-help positive now has six parameters and places the
cursor in the fifth record argument. A mistaken inner-record comma count can
therefore no longer be hidden by clamping to the final parameter. The same
conversation includes nested-comment delimiters/commas, adding no process or
new harness. The block-comment change reuses existing parser/model/editor
fixtures and a compact check of canonical M005/M006 fixtures, rather than
rerunning the complete imported-helper runtime campaign.

- `tests/async_compiler.py`: one launcher prepares the compiler, then all accepted/
  rejection rows and the capacity fixture reuse `build/gsxc` with explicit runtime
  root environment. The affected group passes all 34 CLI checks and its native/
  executed-Wasm capacity trace; cases and output-preservation assertions remain.
- Checked async division reuses `wasm_stdout_parity.mjs`, rather than adding
  another Wasm host. A single native/O2 trace covers the new arithmetic behavior;
  three compile rejections share one prepared compiler and output snapshot.

- `tests/async_import_privacy.py` now prepares the compiler once for its seven
  source cases, reusing it for the added unknown-call and inline-enum boundary checks. The original
  native/privacy cases remain; the new case also verifies prior output bytes.

- `tests/server_private_record_constructors.py`: six source compiles now use one
  preparation, retaining native generated-client checking and every public/
  private enum/record rejection. The focused group passes. The new inline enum
  boundary uses one control/rejection pair in the existing privacy fixture.

- `tests/diagnostic_context.py`: ten source cases now share one explicit
  compiler preparation rather than invoking the launcher ten times. Every
  code/help/excerpt, CRLF/non-BMP, invalid-UTF-8 and imported/included-source
  case remains. Preparation runs before diagnostic capture, so clean-build
  chatter cannot be confused with a compiler error stream. The focused table
  passes; log: `build/dec26-continuous/test-cost/diagnostic-context-final.log`.
- New default-build selection rows in `consumer_plan.py` reuse the already
  prepared native CLI. The existing cold-launcher trace is retained for its
  distinct preparation behavior.
