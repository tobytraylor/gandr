# Native project watch (B332)

## Update detection discussion — December18

Implemented scheduling: a25ms quiet window after the latest notification, with
no maximum batching deadline. Exactly one build runs at a time; edits during
that build are collected for a subsequent pass. Source fingerprints are checked
before publication; stale/failed candidates retain the last-good served output.

The Goose coordinator uses the pinned Apache-2.0 goose-watch WatchSet on Linux
x86-64/glibc (Linux4.19+). Gandr discovers the explicit recursive directory set
and imported dependency parents, excluding normal build/dist/node_modules and
symlink traversal. Atomic-save rename/create/delete notifications wake it. New
directories are registered on discovery. Notifications are hints: a2second
safety scan and source/tool/output hashes retain correctness. Lost watches or
queue overflow trigger rescan/rearm; unsupported/over-capacity/error setups use
250ms polling plus the same25ms stability check. GANDR_WATCH_BACKEND=poll forces
the fallback for qualification. These are development-only mechanisms.

Reviewed upstream revision db39c02739bc6e5301e1deedad0caba0e2f11188 is vendored
with its license and actual hashes under packages/cli/third_party/goose_watch.
One documented local capacity patch raises256directories to1024 and resizes its
map; the website already spans more than256directories. Larger sets still fall
back to polling. Propose configurable capacity upstream rather than maintaining
a permanent private API fork. Existing process supervision stays unchanged.

The Python contributor website producer reuses this same native capability via
a private --notify-directories helper and an owned stdout pipe. Only that
contributor producer needs a helper process; ordinary installed Gandr watches
run notification handling directly in the existing coordinator. The producer
also uses25ms quiet settling and serialized work, retains pre-export snapshots
to notice edits during export, and keeps rejected broad-input changes pending
until preparation succeeds. Missing helpers retain periodic scan fallback.

`gandr dev --watch PROJECT` is the public normal-app build watcher. Both argument
orders (`dev PROJECT --watch` and `dev --watch PROJECT`) normalize through the
Goose CLI. Non-dev commands reject the option. SDK selection skips it while
finding the project path, so workspace version pins still apply.

The installed shell launcher selects native tools and environment only. The
Goose CLI owns directory notifications/fallback polling, content fingerprints, debounce, serialized builds,
last-good compilation failure behavior and server replacement. Existing C
process helpers own process groups, waits and shutdown. Browser JavaScript is a
small transport polling an immutable live backend revision; application state
and rendering remain Goose/Wasm. General reload resets state. Existing B292
scalar replacement remains opt-in and suppresses the general browser reload.

The routed build helper caches each GSX translation by route/layout/shared input,
compiler executable, discovered imports and Goose package contents. Generated
model/client/manifest bytes are checked too. A source launcher disables GSX reuse
because its bytes do not identify the executable it might rebuild. Existing
per-page Wasm keys stay authoritative. Unchanged forwarding/staged file bytes
are preserved. Production linking combines the route bundle. Development filesystem sites use
checked replaceable page libraries and a stable native host (B333); this is not
C object-level or function-level incremental compilation. One resident GSX
service reuses its checked parsed first include across page jobs/watch cycles
(B328), with private per-job lowering. See [resident-compiler.md](resident-compiler.md).

Project scans exclude hidden paths, symlinks, build/dist/node_modules. Existing
root app.css uses live stylesheet refresh and is excluded from code-change
fingerprints; adding/removing it changes discovery. Generated manifest metadata
is used to find known dependencies, not as a self-triggering source change.
Changes during a build are retried before publication. A failed compilation
keeps the old process, which holds its HTML/Wasm/assets in memory. A successful minimal-profile
replacement restarts on reserved port5590; filesystem page replacement retains
the host. This does not promise
zero-downtime swaps, recovery from a new host's startup failure, preservation of
native resources or arbitrary rich/async browser state.

Runtime endpoints are opt-in, require watch environment plus a live revision,
and are absent in ordinary serving. Export/prerender execution during a watch
build has no live revision, so generated production HTML does not acquire watch
scripts. A watched host bypasses prerender HTML for live documents.

Reuse assessment: consult Awesome Goose and Goose Index, as recorded in
[ecosystem integration review](ecosystem-integration-review.md). Reuse existing
Goose argparse integration and B292 process/coordinator foundations for this
increment. Community goose-watch supplies Linux nonrecursive directory sets; Gandr owns
recursive discovery and scheduling. B301 now records this bounded adoption;
process-package reevaluation remains deferred B302. No additional consumer
Python/Node runtime is introduced.

Focused evidence: tests/native_watch.mjs exercises the actual installed bundle
with Python/Node excluded from app PATH, minimal+routed applications in Chromium
and Firefox, CSS/state retention, reload, last-good failure/repair, unchanged
route artifacts and route addition/removal. tests/site_gsx_cache.py exercises
real GSX/Wasm caching, helper/shared invalidation and modified-output recovery.
Broader watcher boundary/overflow/native startup recovery tests remain follow-up
hardening under B120/B301 rather than claims of full hot replacement.

Contributor repeat command: `npm test -- --native-watch-only`. It refreshes the
installed bundle and runs CLI/cache/browser proofs sequentially on5590; Node and
Python here are test tooling, not app runtime requirements. Stop another app on
that port first. The focused commands above already passed individually.

## Notification qualification — December18

`python3 tests/event_notifications.py` passes five actual native/helper checks:
300 explicit directories, idle waiting, atomic-save rename, directory-loss
recovery and polling fallback, plus the contributor25ms settle behavior.
`tests/native_watch.mjs` passes18 installed observations in Chromium/Firefox
with consumer Python/Node excluded: notification-driven routed builds, forced
polling minimal builds, unchanged routes, failure/repair, new/deleted directories
and imports, retained resident compiler/server, and a mid-build edit that
withholds the stale candidate before one serialized follow-up publishes.
CLI normalization/pins, API links and actual vendored hashes also pass.

Evidence: build/event-notifications/report.json and installed-watch/report.json.
The first installed attempt used a final edit identical to the published source;
no new revision was correctly emitted, so that test timed out. The fixture now
uses a distinct final value; original failure logs are preserved. No full suite,
precision benchmark, other-framework rerun or results/ writes.

## Frozen website-input timing observation — December18

At the user's request, froze the real signal Reference Markdown page, its four
already-selected shared/generated GSX inputs (131,568 bytes combined), and its
actual documentation layout into a private normal filesystem-site app. Resolved
the8 relative documentation links using the existing content-link map, so the
fixture does not need website discovery at run time. The logo was excluded from
serving: it exceeds the starter's256KiB per-asset cap and is irrelevant to code
compilation. Original source hashes stayed unchanged. No website builder ran.

Three actual native `dev --watch` edits reached updated served HTML in4.32,
4.41 and4.59s. Detection/debounce was0.38–0.40s; build/publication3.91–4.21s.
This normal app path relinks/restarts a complete libuv host. It is a different
pipeline from the contributor website's retained host + one-page render capsule.

Separately replayed the native compiler commands on the same frozen inputs,
changing the Markdown and verifying distinct rendered HTML on every run:
GSX25–31ms, Wasm9–11ms, native one-page renderer194–215ms, renderer execution7–8ms;
total237–263ms. An earlier unchanged-source replay is preserved separately.
A direct full native-host build took0.82s; a whole-app build with unchanged
inputs/artifacts still took1.82s. These are diagnostic observations without
quiet-machine/CPU isolation claims, not published framework benchmark scores.

B045 follow-up: profile native coordinator/build validation, repeated toolchain/
source hashing, config execution, and stage/publication overhead before choosing
optimizations. Compilation alone is not the4-second normal watch path. Current
native watcher intentionally ignores generated build/ edits and takes a source
project, rather than serving as a standalone gsxc/Goose intermediate-file watcher.
Evidence and repeat scripts: build/compiler-watch-timing/summary.json, measure.py,
replay-edits.py and measure-host.py. Temporary5590 listener stopped;5575 untouched.

## Native build process review — proposals, December18

Discussion only; optimization implementation is not authorized by this review.
The measured1.82s unchanged build reports GSX, Wasm and native-host cache hits,
but still executes build.goose, discovers routes twice, prepares public asset
staging, rewrites generated host/build metadata, verifies outputs, and invokes
native --prerender/publication even with no selected static routes.

Confirmed duplication: CLI cache_reason and cache_valid each hash the same
outputs on hits. Return one checked status/reason rather than probing twice.
Keep a fresh final consistency check where publication actually occurs.

Other candidates, to measure separately before assigning time savings:
- Retain stable toolchain/dependency planning across a watch session, invalidating
  changed files/tools/options. Keep compiler failures isolated in builder children.
- Reuse the compiled build.goose executable; preserve configuration execution
  when arbitrary environment/files may affect it, unless tracked explicitly.
- Avoid prerender renderer invocation when no static pages are selected in dev;
  keep required production hosting metadata and stale-output removal semantics.
- Preserve identical host/rules/metadata/assets rather than rewriting/staging
  them. Derive native link keys from actual compiled inputs and necessary asset
  identities, excluding cache-marker/browser-only bookkeeping where unused.
- Reuse discovery plans and validate membership/input stability before publish;
  two route passes presently serve discovery plus post-compile validation.

Keep last-good builds, stale-input checks and atomic successful publication.
Avoid changing runtime/language semantics to fix build housekeeping. Full native
host relinking measured0.82s separately; removing that is a larger reload/module
architecture decision than these immediate build-path simplifications. Do not
assume the static website page-capsule trick supplies request-time app SSR.

Reconsulted Awesome Goose and Goose Index for this review; prior API/license/
platform evidence for goose-watch and goose-process remains in ecosystem-
integration-review.md. Recommendation: reuse current primitives and simplify
Gandr's target planning/cache orchestration; adding a notification/process
library does not remove the confirmed duplicated checks/stages. B301/B302
migration reviews remain deferred, and no community migration is authorized.


## Shared website handoff and optimized build housekeeping — December18

The contributor website now exports an ordinary filesystem source project and
uses this same native build/watch path; see [website-watch.md](website-watch.md).
The build coordinator accepts a custom native host, selected CSS and a generated
source plan containing mounts, includes and declared native input files. This
plan is compiler input metadata, not an alternative authored project config.
Completed source generations are checked before and after a build. Known
prepared native inputs under build/ are watched explicitly; compiler outputs
remain excluded. GANDR_DEV_PORT selects a reserved local development port,
default5590, with5575 used by the contributor website supervisor.

Implemented build housekeeping: a single checked cache-status lookup; reuse of
identical staged files; native keys based on actual models rather than cache
bookkeeping; one captured toolchain fingerprint per helper invocation with fresh
final validation; cached executable configuration for conservative self-contained
programs (still executed each build); no unused static rendering during watch.
The contributor source launcher also avoids a redundant full `check` before the
same build. Explicit `gandr check` remains available. Native tools default to
checked-O2, respecting explicit compiler/sanitizer overrides. This does not
change application build modes or disable runtime checks.

Observed warm unchanged builds:0.413s normal build and0.351–0.367s watch build,
compared with the prior1.82s baseline. These measure coordinator/build overhead,
not changed-page latency, CPU-isolated benchmarks or guarantees. Baseline and
new logs remain separately preserved under build/compiler-watch-timing and
build/native-build-optimization. Broader B045, B328 resident parsing, B333 native
relink avoidance and B334 release optimization measurements remain pending.

## B333 route-module prototype — December18

The user approved an isolated two-route proof, now verified; full watch/website
integration remains pending. The direction is a development host that stays
compiled while each route's native code
is built as a separate Goose shared library. The route unit contains its complete
required component/helper closure. Rebuild its affected dependents, validate the
new module and matching browser/state schema, then direct new requests to the new
version. In-flight work keeps its original module until output, I/O and callbacks
finish or drain; failed build/load/validation retains the previous module.

The pinned compiler's build help exposes --shared/--header. The inspected Goose
reference describes export fn, goose_init/goose_exit and self-contained shared
libraries; exports must stay on their initialization thread, forbid same-program
reentry, and cannot be torn down while workers remain. Reuse this foundation,
with a small platform loader and versioned scalar/byte/handle interface. Do not
pass arbitrary Goose references, task stores or output handles directly between
independent library runtimes, or assume startup-bound extern libraries implement
dynamic replacement. Host-to-module capability/event dispatch needs a proof.

First proof: two routes and a running native host; edit one route and verify that
only its GSX/Wasm/native module changes. Check request-time input-dependent SSR,
one real async streamed response, failed replacement and old-request completion
across an update. Measure latency and per-module memory/runtime duplication before
migrating the full website. First delivery can reload the browser normally;
general state-preserving HMR remains B120. SDK/host/interface changes may still
require a complete rebuild. Production may keep the existing single executable.
Keep the same GSX authoring, build.goose and installed commands; this is a shared
builder/host capability, not a website prerender capsule workaround. Initial
edit-latency target is a few seconds, subject to the prototype's actual evidence.

Reconsulted Awesome Goose and Goose Index. No framework reload package was
qualified from those listings; recommendation is to adapt the upstream export/
shared-library facilities and existing Gandr transport/lifecycle foundations,
without selecting a new dependency or migrating community watcher/process code.
Source reference: https://github.com/aardappel/goose/blob/master/docs/reference.md#export-fn


The initial isolated prototype (historical ABI1; superseded for normal watch)
had eleven
passing focused checks: real request-dependent GSX SSR, exact state/Wasm reuse,
old async stream/new request overlap, failure retention, retained-schema rejection,
rollback, disconnect cancellation and unchanged host/other-route artifacts. The
final edit→new response diagnostic was1.124s for a tiny two-route fixture. This is
not the prior full-website workload. Successful runtimes are retained until
reverse-order shutdown because of Goose's process-wide fault-handler chain;
sixteen total successful generations are admitted. Normal filesystem-site watch integration is now implemented under B333, including
full dependency closures and safe newest-idle retirement through sixteen loaded
images. Production keeps its combined executable. See the current
[implementation and limits](native-route-modules.md).
