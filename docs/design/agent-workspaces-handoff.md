# BeyondGit local worktree implementation handoff

December 17, 2026. The user explicitly authorized sending the existing BeyondGit
Codex thread these notes and asking it to start implementing the local native
Git-worktree solution. This supersedes the earlier decision to defer that
handoff. Cloudflare deployment and Gandr repository initialization remain outside
this authorization.

Delivered to the existing BeyondGit Codex thread
`01a22a47-0a75-7210-ad2d-42f33bf839ef` through
`codex_tui.send_message_to_thread`. The thread acknowledged the implementation
request, read this handoff and its linked notes, and began inspecting BeyondGit's
runner and public API. It subsequently reported the initial local backend
implemented; the coordinator also inspected its lifecycle documentation and
confirmed the reported source files exist. See the bounded delivery below.

Read [the accepted direction](agent-workspaces.md), the
[experiment README](../../tools/experiments/agent-workspaces/README.md), and the
[Computer source review](../../tools/experiments/agent-workspaces/cloudflare-computer-review.md).
The local proof code is available for inspection under
`/home/toby/dev/gandr/tools/experiments/agent-workspaces/`; it is contributor
prototype code, not the desired production source authority.

## Requested work

Implement an initial managed local native-Git-worktree backend in BeyondGit,
using that project's existing source/attempt/candidate/verification/acceptance
contracts. First inspect applicable project instructions and APIs; adapt the
execution/materialization boundary rather than duplicate or bypass acceptance.
Keep the implementation in BeyondGit's project. Do not modify Gandr's compiler,
website, historical results or Git metadata as part of the handoff.

Required behavior:

- Create independent worker working directories from a pinned accepted source
  version, with private build output and mutable caches. Keep shared toolchain
  inputs immutable where practical.
- Permit workers to leave edits uncommitted. Do not require per-task commits,
  branch merges, rebases or pushes to collect/integrate their work.
- Seed accepted uncommitted source changes before assignment and record that
  exact starting baseline. Git HEAD alone is not the baseline after seeding.
- Capture worker additions/modifications/deletions mechanically against that
  baseline, excluding generated output, caches and Git administrative files.
  Preserve relevant file modes, before/after hashes and provenance.
- Check expected-before state against the current accepted source. Reject or
  surface conflicts, validate the exact combined candidate, and advance the
  accepted version only through BeyondGit's existing protected acceptance path.
- Refresh reusable workers incrementally between assignments, preserving any
  unfinished edits and keeping active builds on stable inputs. The first
  increment can explicitly limit unsafe/general merge cases rather than silently
  overwrite them.
- Track worker/baseline/candidate identity and lifecycle so recovery and later
  TUI integration have a clear contract. Do not use branches or directory paths
  as substitutes for authority, leases/fences, verification or acceptance.

Preserve the existing native runner's execution restrictions. Broader toolchain
commands need an explicit execution/environment adapter, not a silent weakening
of the existing Node/Bubblewrap or signed-authority boundary. Uncommitted file
changes must not imply accepted source or deployment.

## Useful initial verification

Use a disposable fixture repository and two workers making disjoint changes.
Prove their views/build outputs remain separate, capture only each contribution,
validate the combined candidate, and start a new worker on the accepted result
without worker commits or sync cycles. Include file additions/deletions, seeded
baseline handling, overlap rejection and failed-validation behavior at the
appropriate bounded scope. Verify an incremental refresh between assignments if
implemented; distinguish this from already-tested one-time seeding.

Gandr's proof has one initial disposable commit and zero worker commits. It
successfully checked/built/exported each worker app and their combined native /
browser-Wasm / static artifacts. The source and reports are examples to learn
from, not a complete recovery/security implementation or timing benchmark.

## Cloud follow-up

Retain a backend-independent contract so a later Cloudflare Computer, custom
DO/FUSE or materialized-container backend can provide the same worker semantics.
Do not deploy or replace BeyondGit's authoritative immutable source storage now.
Computer's built-in Git uses `isomorphic-git` and explicitly excludes linked
worktrees. The rationale is unknown; investigate it before assuming native Git
worktrees will work reliably on its FUSE mount. Its container backend is
experimental. See the pinned source review for the facts and remaining tests.

Report the initial scope, implementation progress, focused verification and
remaining limits back to the Gandr conversation. The existing
local-coordinator-tui thread has not been separately instructed to implement or
change anything by this request.

## Initial BeyondGit delivery

The target thread reports `runner/worktrees.mjs`, its type declarations, the
`beyond-git/native-worktrees` entry and `docs/native-worktrees.md` implemented.
The documented lifecycle pins a commit, seeds an exact accepted manifest,
records source-only deltas and expected-before hashes, refreshes idle workers
and stages candidates through existing signed source operations. It does not
make a Git merge or local composition an acceptance decision.

The target reports242 Worker checks and28 native-worktree checks passing,
including real DO/R2/Bubblewrap acceptance of disjoint edits, failed-check
rejection and recovery without replaying imports. These are that project's
reported results; Gandr has not rerun its suite. Current cooperative text
limits are128 KiB per file and200 files; recovery is readback-only. Existing
Node/Bubblewrap limits remain. TUI, FUSE and Cloudflare integration remain
unimplemented, and no external cloud environment was changed.
