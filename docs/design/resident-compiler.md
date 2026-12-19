# Resident page compiler (B328)

Implemented and focused-verified December18. Linux x64 contributor/installed tooling;
normal browser output and production deployment do not depend on this service.

The filesystem-site builder sends a sequence of page jobs to one native GSX
service over a private inherited Unix socket. The normal development coordinator
owns that service through the initial build and subsequent watch cycles. Ordinary
one-shot builds keep it only for their own page batch. No TCP listener, Python or
Node is required by an installed application build.

The current compiler has mutable global parser, AST and lowering state. Rather
than sharing that state between threads or attempting an incomplete reset, the
service keeps a single parsed first-include snapshot and forks an isolated
copy-on-write child for each compilation. Lowering, emission and compile failures
cannot change the retained AST. This uses the same native process-isolation
principle as existing compiler LSP checks. It still creates an internal child per
changed page; it avoids executing/loading a fresh compiler and reparsing the
common prefix on each page. It is sequential, not internal parallel compilation.

Only the ordinary page profile retains a prefix. The complete transitive GSX
closure is checked against its exact raw-byte SHA-256 before and after requests.
An include edit drops the old snapshot; syntax failures do not poison a later
repair. The first slice has one snapshot, not an unbounded per-module cache.
Other profiles and prefixes importing ordinary Goose modules compile in isolated
fresh snapshots without retained parsing. Output namespaces, layout chains, root
files, content metadata and additional includes remain per-job inputs. External
Goose/C/Wasm compilers do not inherit this parsed state.

Native capabilities verify there is exactly one process thread before forking.
The service reports the SHA-256 of its running executable, and the builder
requires it to match the selected compiler. The coordinator restarts its service
when that executable changes. Owned process groups, parent-death signals and
explicit shutdown retire service/snapshot children. Requests are bounded to1MiB
and256arguments. The connection is for one sequential coordinator, not a public
or concurrent build API. Existing exact source/tool checks and atomic route
publication remain authoritative. The cache is an optimization, not permission
to compile a mixture of source generations.

`GANDR_COMPILER_MODE=process` selects the previous standalone-per-route path for
focused comparison and diagnosis. Compiler responses in the builder log record
request count, prefix parse count/reuse and compiler identity. These are internal
diagnostics, not new application configuration or artifact schema fields.

## Reuse review

Both Awesome Goose and Goose Index were consulted. The existing reviewed
`goose-process` spawn/exec API and its direct-child supervision do not expose a
parsed compiler snapshot. Keep the qualified native process capabilities here,
reuse the existing compiler/parser and owned coordinator, and retain the broader
community-process migration as B302. No new dependency or migration was added.

## Evidence

The focused `tests/compiler_service.py` proof exercises real requests, byte-identical
standalone output, private lowering state, transitive include invalidation and
failure/repair. Reports belong under `build/b328`, not historical `results/`.

`build/b328/compiler-service/report.json`:12 real requests, standalone byte parity,
failure/repair, transitive GSX invalidation, JSON diagnostics and uncached ordinary
Goose-prefix fallback. `build/b328/installed-watch/report.json`:15 installed app
observations including stable compiler/server PIDs, two browsers, helper edits,
last-good failures and a30KB page; consumer PATH excludes Python/Node.
`tests/route_prerender.py`:9 production mixed SSR/SSG/export checks pass.
Existing diagnostics/context proofs also pass.

`build/b328/timing/report.json`:24 default-profile targets using the actual43KB
website shared include took0.289s resident versus0.383s standalone; cold service
plus first page0.058s, one-page edit0.012s. Exact generated-byte parity passed.
This is one noisy diagnostic sample, with no quiet-machine/CPU-isolation claim,
and excludes native/Wasm compilation and website generation. It is not a25%
claim about complete application builds. Wider cache/parallelism measurements
remain performance follow-ups.
