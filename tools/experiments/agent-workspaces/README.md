# Agent workspace experiment

Accepted direction: use Git worktrees with uncommitted worker changes as the
preferred local backend; retain OverlayFS for later evaluation. The durable
[workspace decision](../../../docs/design/agent-workspaces.md) records baseline
and delta handling, incremental refresh, proof limits and deferred BeyondGit /
Cloudflare follow-up.

This is a contributor experiment in isolating parallel coding workers without
creating Git branches or commits. It is separate from the Gandr compiler,
consumer toolchain and running documentation server. Python is used for the
prototype's process/filesystem orchestration; it is not a new Gandr dependency.

The experiment now includes both the original OverlayFS proof and a disposable
Git-worktree comparison. The worktree proof creates one baseline commit inside
its own generated fixture, with zero worker commits. It does not initialize or
change Gandr's own Git repository.

In the OverlayFS backend, each worker pins an immutable baseline, uses its own upper/work
directories and has private generated outputs and caches. Approved source
changes are integrated into a new candidate, tested, then published as a new
baseline version. Existing workers keep their original baseline. The lower
directory of a mounted overlay is never changed.

The first proof uses two real coding agents changing different pages in a copy
of `templates/filesystem-site`. Each checks/builds/exports the application with
the installed Gandr bundle. The coordinator reviews their logical changes and
tests the combined application before promotion. It does not change the
canonical templates, framework source, Git metadata or the live website.

## Execution boundary

The existing agent tools do not launch each entire agent in its own mount
namespace. Workers therefore use `workspace.py exec ... -- COMMAND` for their
filesystem reads, edits and builds. The bridge opens a private Linux user/mount
namespace for each invocation, mounts the worker's persistent upper over its
pinned lower, executes the command and tears the mount down. Commands for the
same worker are serialized; different workers can execute concurrently.

This is cooperative workspace isolation, not a hardened sandbox for hostile
commands. The coordinator still owns scheduling, source review and integration.
Ports and external services also require separate allocation. A future
local-coordinator-tui integration could launch the whole agent/tool process
inside the namespace instead of relying on this command bridge.

Generated state belongs under `build/agent-workspaces/`. Source snapshots exclude
generated output, caches and Git internals. Deletions are derived from the
logical merged source tree, not copied blindly from OverlayFS whiteout files.
The initial engine deliberately has a bounded source-file contract; its CLI
and focused tests document unsupported filesystem objects.

## Validation workload

`gandr_validation.py` runs inside a worker's workspace. It uses the installed
tool bundle to check, build and statically export the sample. It verifies the
actual exported content, native executable and browser Wasm, then writes a
report into that worker's private `build/` directory. It starts no server.

The December 17 local proof passed with two coding agents:

- Worker A changed only `routes/about.gsx`; its build saw the original counter.
- Worker B changed only `routes/counter.gsx`; its build saw the original about
  page. Both used the same read-only installed SDK with private build outputs.
- The coordinator checked the exact two proposals, built/exported the combined
  candidate and promoted it only after validation passed.
- Existing workers retained their separate views; a newly created worker saw
  both changes. Worker artifacts still matched their recorded hashes.
- The canonical sample, all 628 previously formatted Goose/GSX sources, all 149
  historical result files and all 194 installed SDK files retained their hashes.
  The existing website still returned HTTP 200 on port 5575.

Evidence is under `build/agent-workspaces/gandr-proof/`: `report.json`,
`preservation-audit.json`, the two worker logs, `combined-integration.log`,
`combined-artifacts/`, and the source versions/proposals/events under `state/`.
The proof compiles browser Wasm; it does not run browser interactions, measure
performance, or test a cloud deployment.

The separate focused engine test is:

```sh
python3 tools/experiments/agent-workspaces/tests/test_workspace.py
```

It exercises actual OverlayFS copy-up, logical deletion, disjoint promotion,
stale conflict rejection, failed validation, no-op integration and retained
worker baselines. Linux user/mount namespace permission is required. The real
Gandr builds additionally use read-only SDK bindings, and integration rejects
changes to authored source during validation. This remains a cooperative
prototype.

Keep toolchain/dependency bytes shared read-only, mutable compiler caches private
and output directories private. An ordinary compiler cache is not an immutable
input snapshot: changing dependencies must never silently mix source versions.

## Compiler output investigation

`compiler_output_probe.py` exercises the installed native Goose v2026.5 and
goose-to-wasm v2026.5-2, writing only under
`build/agent-workspaces/compiler-output-probe/`. It refuses to overwrite an old
run. The observed report is `report.json` in that directory.

The native compiler puts generated C and logs under
`GOOSE_HOME/build/prog/<root-name>-<absolute-root-path-hash>/`. Changing only
`-o` gives distinct executables but still shares those intermediate paths when
the root path and Goose home are the same. Distinct Goose homes separate them.
The existing contributor `scripts/goose` wrapper sets its own Goose home, so an
environment override outside that wrapper is not sufficient. The installed
Gandr launcher instead selects the application's `build/gandr/goose-home`,
which is private when `build/` is private to the worker.

Reading the native compiler (`.tools/goose/src/main.cpp`, `build.h`) shows a
fresh parse of imports, whole-program checking/optimization and generated C.
The Wasm compiler (`.tools/goose-to-wasm/selfhost/cache.goose`) verifies recorded
dependency bytes before accepting its whole-build cache entry. These inspected
checkouts are local source references; the probe separately verifies the
behavior of the actual installed release binaries.

The probe observed that changing an imported helper changes a newly built
native executable, and invalidates the Wasm cache. Rebuilding unchanged Wasm
source hits the cache. Previously built native executables retain their old
behavior. Thus output isolation is available now, but neither compiler's
ordinary cache supplies a selectable frozen dependency implementation/interface
for later source compilation. Use pinned source views with private mutable
outputs; do not disable dependency invalidation to simulate a snapshot.

Separate compilation could eventually retain module code plus the corresponding
type/interface and specialization information, reusing content-addressed
artifacts for unchanged dependency versions. Object files alone do not provide
all the information needed to check new Goose callers. That is a compiler
architecture/incremental-build project, not a prerequisite for worker isolation.
Pinned inputs and correct invalidation remain necessary even with that cache.
Source snapshots can share unchanged bytes through CoW or immutable blob/tree
storage; neither a workspace fork nor an incremental cache must duplicate every
file for every worker.

## Git-worktree comparison

`worktree_proof.py prepare` copies the canonical filesystem-site template into
`build/agent-workspaces/worktree-proof/repository`, creates its one baseline
commit, and creates detached worktrees for two agents and integration. Agents
use normal file tools and private `build/` directories; they do not stage or
commit their changes. The SDK is shared and verified unchanged afterward,
without the OverlayFS proof's enforced read-only mount.

The December 17 proof passed:

- Agent A changed only the About page heading and explanatory paragraph.
- Agent B added a derived `doubled` signal, its display, and Reset to the counter.
- Each checked, built, and exported its own application and saw no sibling edit.
- `worktree_proof.py finalize` compared source manifests, checked each changed
  path against its starting hash, copied both deltas to integration, and
  checked/built/exported the combined app. It does not blindly copy directories.
- The original repository and template remained unchanged. Existing workers
  kept their own edits; a fresh worktree was explicitly seeded with the accepted
  uncommitted changes. All worktrees still pointed at the baseline commit.
- No agent commits, merges, rebases, pushes, or listeners were needed. The
  integration worktree retained exactly two modified, unstaged source files.

The validator is `worktree_validation.py`. Evidence is under
`build/agent-workspaces/worktree-proof/`: `report.json`, `baseline.json`,
`proposals.json`, `worker-a.log`, `worker-b.log`, `combined.log`, and the
worktrees' private build outputs. As with the OverlayFS proof, this checks native
compilation, browser Wasm artifacts and static HTML, not browser interactions or
cloud execution. Existing evidence directories are deliberately not overwritten.

Worktrees provide separate working directories, not protection from hostile
worker processes. Source-only capture excludes build output; SDK/toolchain
sharing and generated-file paths still need explicit configuration. If the
coordinator keeps accepted work uncommitted, newly created worktrees need that
delta applied before they start. Ordinary Git checkout alone cannot select an
uncommitted coordinator snapshot.

This prototype uses expected-before hashes to reject overlapping file changes.
It is not an automated general merge engine, crash-recovery service or complete
worker lifecycle manager. It establishes that a coordinator can collect and
validate uncommitted worker edits without commit/sync cycles.

The related cloud source audit is in [cloudflare-computer-review.md](cloudflare-computer-review.md).

## Extraction direction

BeyondGit already owns the durable source model: immutable file/tree objects in
R2, workspace roots and generations in a project Durable Object's SQLite, and
candidate reconciliation, protected verification and acceptance. Its current
native runner materializes a private filesystem copy. This experiment proves a
possible replacement for that filesystem execution backend; its small local
proposal/promotion implementation is demonstration scaffolding, not a second
production source authority.

The local-coordinator-tui README describes implemented conversation/inbox
bookkeeping, with isolated worker delegation still planned. That is the natural
place to launch workers and display proposed changes. BeyondGit would retain
source acceptance; the execution backend would provide the worker's actual
files and private outputs. Neither external project is changed by this proof.

The portable contract is a pinned source root plus worker edits, a source-only
capture, separate generated artifacts, and validation of the exact candidate.
Local Linux can implement this with OverlayFS. Cloud execution can materialize
the selected tree in a private sandbox without a custom mounted filesystem.
Cloudflare also supplies sandbox filesystem snapshots/restoration, but these do
not replace source-level reconciliation or acceptance. Nested OverlayFS mounts
inside a Cloudflare sandbox have not been tested or assumed available.

An eventual BeyondGit adapter must preserve its execution policy. Its current
native runner is bounded to Node commands through Bubblewrap, and source capture
has text/file limits. A native compiler environment needs an explicit supported
execution adapter, while generated binaries and caches must remain outside
source capture. The prototype does not relax those existing boundaries.

Goose library inventories were checked before the experiment: Awesome Goose
lists filesystem/process libraries, and Goose Index lists package/workspace
tools, but no reviewed entry supplies this OverlayFS coordination model.
This prototype reuses Python's standard library and Linux namespace/mount tools;
it does not adopt a new Goose runtime or migrate Gandr's existing libraries.

References:

- [OverlayFS kernel documentation](https://docs.kernel.org/filesystems/overlayfs.html)
- [Awesome Goose](https://github.com/carabistouflette/awesome-goose)
- [Goose Index](https://github.com/safdafang/goose-index)
- [Cloudflare sandbox files and persistence](https://developers.cloudflare.com/sandbox/files/)

Local project references read for the design:
`/home/toby/dev/beyond-git/README.md`, its `runner/files.mjs` and
`runner/sandbox.mjs`, and `/home/toby/ideas/local-coordinator-tui/README.md`.
