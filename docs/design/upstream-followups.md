# Upstream issues, adaptations and removal plans

This is the contributor ledger for dependency problems and local adaptations.
Gandr-specific language features and optional packages retain their own design
documents. A framework feature is not an upstream bug merely because another
project could also implement it. B343 tracks follow-up review; B344 is the
separately deferred source-built patched-toolchain option.

Record an entry when a dependency limitation changes our implementation, when
we vendor a patch, or when a reproducible defect is found. Identify the actual
owner: upstream Goose native compiler/stdlib, the separate Goose-to-Wasm
compiler, or a named community library. Do not attribute every issue to Goose.

Each entry needs the pinned version/revision, target/platform, small reproducer,
expected/observed behavior, evidence, Gandr workaround or patch, constraints,
proposed upstream change, and the condition for retiring the adaptation. Distinguish
an observed defect from an intentional API limit or an unconfirmed hypothesis.
Link any shipped patch beside its vendored source and retain license/revision/
hash metadata. Preparing a reproduction does not authorize an external issue/PR.

## U001 — Unreachable stdlib constant tables retained in browser Wasm

December22 contribution status: **Pre PR**. A local Goose-to-Wasm patch and PR
draft are prepared, with regression and downstream evidence retained in the
sibling research workspace. No pull request has been opened. The public roadmap
tracks this contribution separately from framework feature completion. This
updates the earlier reproduced/awaiting-triage state below; it does not claim
that the installed toolchain contains the fix. The affected output is direct
WebAssembly; optimized native output already removes the unused table.

- **Owner:** Goose-to-Wasm direct backend. The pinned native audit emits the
  unused table in C but the complete table is absent from the optimized binary;
  this is not a demonstrated native runtime-size defect. Measured Wasm binary:
  goose-to-wasm v2026.5-2 and now v2026.6-10; executable hashes are
  recorded in build/client-baseline-dec18/report.json and
  build/toolchain-upgrade-dec18/baseline/report.json. wasm32, -O2, maximum256pages.
- **Classification:** likely compiler defect: dead pure-constant data survives
  direct-Wasm emission despite having no runtime consumer in the reproducer.
  The retention is measured; upstream confirmation and a fix remain pending.
  Treat this as a Goose ecosystem compiler issue owned by Goose-to-Wasm, not
  an intentional framework cost or a demonstrated native Goose defect.
- **State:** reproduced, awaiting upstream triage; no issue/PR submitted and no
  production workaround or toolchain patch shipped. B029 owns optimization,
  B343 upstream disposition. December18: explicitly classified as a likely
  defect at the user's direction.
- **Reproducer:** `fn main() {}` versus `import std; fn main() {}`.
  Standalone fixtures now live outside Gandr under
  `/home/toby/dev/gandr-research/wasm-size/fixtures/unused-stdlib/`.
  Compile using the pinned goosew with --stdlib stdlib-web and inspect its data
  section. Research sources and generated evidence are retained in that sibling workspace.
- **Observed:** unused import retains four constant arrays (11704data bytes).
  Largest is float_text::POW10_128,1392u64s/11136bytes. Its serialized bytes match
  the source table hash exactly. This table supports decimal-to-floating-point
  parsing; the reproducer does not call that parser. An empty generated Gandr
  client is16915bytes; diagnostic copies without unused std imports are5017bytes.
  Both expose the same22 source functions and pass actual state resumption.
- **Source review:** available checkout8396dec9f54534fcc9e4c074845b1b1ab797c3ea
  codegen.goose filters functions by F_REACHABLE, while cg_collect records all
  globals and startup emits their declarations. This is consistent with the
  measured behavior; that checkout is not claimed to identify the exact release
  binary's source commit. Keep that provenance distinction in a handoff.
- **Expected/proposed change:** trace runtime reachability of pure global
  constants from live code/initializers before emitting backing data, while
  preserving used tables, address/reference dependencies, compile-time values,
  and observable initialization side effects. Do not remove float support or
  trim arbitrary emitted data after offsets have been assigned.
- **Backend distinction:** upstream Goose documents reachable-function pruning
  and constant folding before C emission; the C compiler adds another removal
  stage. Native v2026.5 also omits our unreachable marker function from emitted
  C. A direct-Wasm backend must supply its own relevant data elimination rather
  than rely on GCC/Clang. See [baseline and native audit](client-wasm-baseline.md).
- **Local option:** consider narrower generated imports only where semantic
  analysis proves them unnecessary. The current no-std probe is experimental,
  not a supported compiler mode or a shipped workaround. Removing a whole std
  import is not a general solution for integer-formatting applications.
- **Evidence/removal gate:** external `wasm-size/scripts/measure-client-baseline.py`
  and `wasm-size/tests/client_baseline.mjs`;13Goose/Gandr modules plus6local Go modules executed.
  Future qualified toolchain must reduce unused-table output, retain float
  parser behavior and pass affected native/Wasm/installed regressions. Retire
  any future Gandr workaround when the adopted upstream release supplies it.
- **Release upgrade verification, December18:** native Goose upgraded to
  [latest native release](https://github.com/aardappel/goose/releases/tag/v2026.6)
  v2026.6 (December8). Goose-to-Wasm upgraded to
  [latest Wasm release](https://github.com/mewhhaha/goose-to-wasm/releases/tag/v2026.6-10)
  v2026.6-10 for Goose v2026.6 (December17), following explicit upgrade
  authorization. Both release archives matched published SHA-256 digests;
  previous installations and measurement evidence remain intact. **U001 still
  reproduces:** unused std emits12123bytes including all11704constant-data
  bytes; the exact float table remains11136bytes with the same recorded hash.
  The native v2026.6 optimized executable still omits the complete table.
  Thirteen generated/probe Wasm modules execute successfully. New native tools,
  relocated SDK async execution, resident compiler, editor formatting and
  installed native watch/route-module reload were also checked. No upstream
  issue/PR or compiler patch was submitted. The async example's larger code
  section is separately recorded in the [new size comparison](client-wasm-baseline.md).

## U002 — Directory notification set capacity

- **Owner:** community carabistouflette/goose-watch,
  db39c02739bc6e5301e1deedad0caba0e2f11188, Apache-2.0, Linux x86-64/glibc.
- **State:** intentional upstream bound; documented local adaptation shipped.
- **Observed need:** our website project/import directories exceed256. The local
  patch raises the set limit to1024 and resizes the matching map, without changing
  event/loss semantics. Larger sets and setup failures retain polling fallback.
- **Patch/evidence:** packages/cli/third_party/goose_watch/PATCHES.md;
  third_party/dependencies.json records shipped hashes. Five notification/helper
  checks and18installed Chromium/Firefox observations pass under
  build/event-notifications, including an actual300directory set.
- **Upstream proposal:** configurable bounded directory-set capacity, preserving
  owner lifetime, transactional setup and explicit loss. No request/PR sent.
- **Removal gate:** qualify a compatible upstream API with sufficient capacity,
  then remove the capacity patch and refresh pins/proofs.

## U003 — Multiple native Goose runtimes and fault-handler lifetime

- **Owner:** native Goose runtime composition; compatibility constraint, not a
  newly demonstrated upstream defect. Current deployment uses pinned v2026.5.
- **State:** Gandr's native route-module loader deliberately retires idle images
  in reverse initialization order and bounds loaded runtimes to16.
- **Reason/evidence:** process-wide fault handlers and self-contained runtime
  copies require that lifetime discipline. See [native module contract](native-route-modules.md)
  and build/b328. Do not describe arbitrary unload or shared runtime ABI as working.
- **Follow-up:** reproduce the desired independent unload/shared-runtime case
  before proposing upstream runtime-context/PIC/handler changes. Preserve the
  LIFO workaround until a qualified replacement proves safe lifecycle behavior.

## Deferred patched-toolchain distribution — B344

If dependency defects become blocking or numerous, evaluate fetching pinned
source and applying a small versioned patch series rather than waiting for an
upstream release. Maintain separate native Goose and Goose-to-Wasm patch queues.
Record source commit, patch order/hash/license/origin, build prerequisites and
flags, output identity, qualification and rollback. Fail on patch drift; do not
silently patch a new revision or substitute an unqualified compiler.

Keep source building in the contributor environment and continue distributing
qualified matched binaries to app developers. Additional bootstrap/C++/CMake or
other source-build tools must not become accidental consumer requirements.
Workspace pins and installed SDK identity must identify the patched toolchain.
Prefer small upstreamable changes and retire patches when accepted releases
arrive. This is a later evaluation, not a change to current downloads or permission
to rebuild upstream compilers, maintain a broad fork, or publish contributions now.
