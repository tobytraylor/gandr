# Contributor workspace direction

December28 update: the December17 worktree preference below is historical.
Toby requested a maintained Slipstream layered-filesystem trial after a Gandr
checkpoint, then an hour of parallel development with measured setup/build/
capture costs and feedback to the producer thread. A separately approved local
issuer adapter supplies real engine attempts/leases; the hour-long bounded-app
trial is complete, with source/cache isolation and combined application checks.
Full-repository size remains a limit. See
[the trial notes](layered-workspace-trial.md) and [B322](../roadmap/B322.md).
No production adoption or comparative speedup is claimed.

Decision: December 17, 2026. Prefer native Git worktrees with uncommitted worker
changes for local multi-agent development. Keep the working OverlayFS prototype
as an alternative backend. This concerns contributor/coordinator tooling, not a
new dependency or language feature for developers using Gandr.

## Accepted local workflow

Each worker gets a separate working directory, private generated outputs and
mutable compiler caches. Share immutable SDK/toolchain inputs where practical.
Workers edit and test normally without per-task commits, branch merges,
rebases, pulls or pushes. The coordinator collects source changes, validates
the combined candidate, and accepts them. Normal project commits can still
record meaningful milestones.

Git creates a new worktree from committed content. Before assignment, seed any
accepted-but-uncommitted changes into it, then record its exact starting source
manifest. That manifest, rather than Git HEAD, identifies the worker's baseline.
The worker must see stable inputs throughout its assignment/build.

The workspace tool computes additions, modifications and deletions against that
recorded baseline. Seeded changes already belong to the baseline and must not
appear as the worker's contribution. Exclude generated files, caches and Git
administrative state. Retain before/after content hashes and relevant file modes.
The coordinator agent should review the resulting narrow change set, not reason
through every difference from the last repository commit.

Before applying a proposal, check its expected-before state against the current
accepted source. Disjoint changes can be applied mechanically; overlapping
changes need merge/review. Run the relevant validation against the exact combined
candidate before acceptance. Keep failed proposals, logs and provenance.

Reusable workers can refresh incrementally between assignments: pause them,
preserve unfinished edits, and update only files that differ from their recorded
baseline to the latest accepted version. Do not refresh source underneath an
active build. Existing files are replaced/deleted normally; no filesystem-layer
stack accumulates. Keep private build caches and let correct dependency checks
invalidate affected artifacts. A brand-new worktree still needs its initial
checkout and the outstanding accepted delta applied; that delta can grow until
the next ordinary project commit.

Separate directories provide cooperative editing/build isolation, not a security
boundary against a worker that can access other directories. Shared Git
administrative operations remain coordinator-owned. Do not initialize Gandr's
own repository until separately authorized; only the disposable proof repository
has been initialized.

## Why prefer this now

Both local proofs passed. Ordinary worktrees let agents use their normal file
and process tools. The OverlayFS experiment currently requires a namespace
command bridge, and full agent/tool-process isolation would require launcher/TUI
integration. Worktrees therefore have less custom execution machinery to maintain
at this stage. No performance advantage has been measured or claimed.

Baseline tracking, change capture, conflict checks and candidate validation are
common coordinator responsibilities under either filesystem backend. Preserve a
backend-independent workspace contract rather than making that logic depend on
OverlayFS or Git branches. The compiler-output investigation does not justify
changing Goose to ignore live dependency edits; pin source inputs and isolate
mutable outputs outside the compiler.

## Cloud and external-project follow-up

December 17 follow-up: the user authorized contacting the existing BeyondGit
Codex thread and asking it to implement the local Git-worktree backend. See the
[implementation handoff](agent-workspaces-handoff.md). This supersedes the
earlier deferred handoff; it does not authorize cloud deployment or changes to
local-coordinator-tui. A later session may coordinate a Cloudflare Computer or
equivalent cloud prototype.

BeyondGit already supplies immutable source/tree storage, workspace generations,
candidate reconciliation and acceptance. Reuse its authoritative source model;
the local-coordinator-tui is the prospective worker/conversation management layer.
Avoid building another production source authority inside Gandr's experiment.

Computer's inspected built-in Git API uses `isomorphic-git` and explicitly
excludes linked worktrees. **Why that implementation and exclusion were chosen
remains unknown.** Do not infer that linked worktrees are impossible, or that the
omission is merely accidental. Before choosing native Git on Computer's FUSE
mount, investigate upstream rationale and test filesystem semantics, shared Git
metadata, sync/flush timing, concurrency, restart recovery and build performance.
Use native Git consistently unless compatibility with Computer's typed Git API
is separately proven.

Computer's native container/FUSE backend is experimental. FUSE is publicly
available to custom Cloudflare Containers, not exclusive to Computer: a DO can
own SQLite state/RPC while a Linux container runs the FUSE daemon. Computer's
MIT-licensed filesystem/RPC/daemon packages are candidates for reuse before a
custom rewrite. Materialized private source directories or remote-exec push/pull
are alternatives if live filesystem behavior is unsuitable. No cloud execution
or Computer FUSE/worktree compatibility was tested here.

## Evidence and remaining scope

- [Experiment and commands](../../tools/experiments/agent-workspaces/README.md).
- [Pinned Computer source review](../../tools/experiments/agent-workspaces/cloudflare-computer-review.md).
- OverlayFS proof: `build/agent-workspaces/gandr-proof/report.json`.
- Worktree proof: `build/agent-workspaces/worktree-proof/report.json`.
- Compiler behavior: `build/agent-workspaces/compiler-output-probe/report.json`.

The worktree proof used two real agents and a copied filesystem-site sample. One
changed its About page; the other added a derived counter and Reset button. Each
checked/built/exported independently, and the combined app also passed. One
initial fixture commit was created, with zero worker commits or merge/rebase/push
cycles. A new worktree was seeded with the accepted uncommitted changes; existing
workers remained unchanged. Native/Wasm/static artifacts were checked, but browser
interactions and timing comparisons were not run. All 628 original authored
Goose/GSX source hashes, 149 historical result hashes and 194 SDK file hashes
remained unchanged.

Persistent worker reuse, incremental refresh, generalized merge/recovery and
automatic TUI/BeyondGit integration remain follow-up implementation. The current
proof is not the complete managed-workspace service.

## Observed use during the December 17 long run

The retained run records contain 28 worker/candidate directory entries, 20
assignment-specific source baselines and **22 captured source proposals**.
These are cumulative assignments/candidates, not 28 concurrently running agents.
The coordinator used local manifest capture scripts, including
`build/overnight-dec17/collect.py`, rather than an integrated BeyondGit adapter.
Workers did not need task commits or branch synchronization. Root Git metadata
was left alone.

The captured deltas exclude the seeded accepted changes and generated outputs.
Expected-before hashes catch changes in the integration candidate before a
source packet is applied. One explicit parser merge review is recorded in
`integration-merges.json`, with zero merge conflicts. The package relocation
was a large proposal (767 changed path entries, including additions/deletions),
so it still required a deliberate integration phase. Isolation prevented its
in-progress moves from changing other workers' source trees.

The practical tradeoffs remain:

- Combined compiler changes still require review and actual combined validation.
- Generated imports and documentation can contain absolute private workspace
  paths. Generated artifacts were excluded from source promotion and rebuilt
  for the accepted root; the async-dispatch generated Markdown also needed
  explicit exclusion/resynchronization.
- File executable modes need a consistent baseline contract to avoid noise.
- Private generated outputs and mutable compiler caches consume storage and
  duplicate compilation. The native website rebuild/publication cycle remained
  substantial even after source interference was reduced.

The approach was useful enough to retain locally. There is no controlled
throughput comparison against the old shared-tree workflow, and these records
do not prove generalized crash recovery, automatic merge correctness or cloud
filesystem compatibility. The separate BeyondGit implementation report remains
separate evidence. Read-only review: `build/build-latency-dec17/deep/worktree-review.json`.

## December27 proposal: explicit build source views

Toby proposes letting a build consume a frozen accepted source snapshot plus
only a subagent's changed/new files and deletions. This is a development/build
capability, not new language syntax or authorization to implement an overlay.

Define the source view independently of its storage backend: immutable base
identity, override contents, deletion markers, and private mutable outputs.
Import lookup, directory enumeration, route discovery, assets and compiler
dependency fingerprints must all resolve through that same view. Pin the view
for the lifetime of a build rather than falling back to the coordinator's live
files. Directory membership, removals and relative imports matter as much as
individual file reads.

Cache identity should include the resolved logical input contents, toolchain
and options. Keep logical project paths stable across workers so worker-specific
temporary paths do not invalidate otherwise matching builds. Diagnostics need
to map those logical paths to the editor's actual override/base files. Share
verified immutable artifacts; retain private writable caches/output staging and
publish completed cache entries atomically.

Start the design at the build-driver/source-provider boundary. A GSX-parser
overlay alone would leave generated Goose, the native/Wasm Goose compilers,
native C/header builds, embedded assets and child tools reading a different
filesystem. Those tools need explicit source-view support or a physical merged
view supplied by a mount, namespace or materialization of declared inputs.
The OS-layered and explicit-build approaches can therefore complement each
other. Source overrides alone do not make a mutable compiler cache portable or
provide process/port/security isolation.

There is a compiler precedent: Clang's
[`-ivfsoverlay`](https://clang.llvm.org/docs/ClangCommandLineReference.html#cmdoption-clang-ivfsoverlay)
accepts a virtual-filesystem overlay description. Linux
[OverlayFS](https://docs.kernel.org/filesystems/overlayfs.html) instead presents
a merged filesystem to ordinary file-reading tools. Neither establishes that
Gandr or either Goose backend currently supports the proposed explicit view.

Reuse the existing source-snapshot authority, dependency checks and cache
contracts; do not create another production source authority in Gandr. Consulted
the existing ecosystem integration review and both Goose directories; this is
a workspace/build contract evaluation, not a new library adoption.

A later bounded comparison should exercise one changed GSX file, one imported
Goose helper and an added/deleted input, measuring setup and warm build reuse
separately. Compare with a normal materialized tree and check resolved inputs,
diagnostic locations and output equivalence. Recording this proposal does not
start that experiment or an upstream compiler change.
